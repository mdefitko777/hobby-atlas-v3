// 새 소식 확인 — 3시간마다 WorkManager(인터넷 연결 시) + 앱을 열 때 · 돌아올 때 같은 함수.
//   1) data/split/manifest.json (5 KB) 의 updated_at|total(+ content_hash) 이 지난번과 같으면 피드는 받지 않는다
//   2) 다르면 data/atlas/notify-feed.json (날짜마다 알릴 만한 변화 전부) 을 받는다. 아직 없거나 manifest 보다 옛 판이면
//      data/update-feed-lite.json (날짜마다 20개까지) 으로 채운다 — 지난번 본 날짜 이후만 거른다 (lib/notifications/feed_rules.dart)
//   3) 같은 판의 피드를 못 받았으면(Pages · Gunpula Atlas 작업이 늦음) manifest 를 "다 봤다"고 적지 않는다 → 다음 확인에서 다시
//   3b) data/announcements.json 은 manifest 의 예고 파일 지문이 지난번에 읽은 판과 다를 때만 받는다 ([shouldFetchAnnouncements]):
//       알림 받는 예고의 단계가 넘어간 것 · 처음 보인 라이브는 알림함에, 라이브 · 예약 시작 30분 전 알림은 안드로이드에
//       미리 걸어 둔다 (lib/notifications/live_reminders.dart · preorder_reminders.dart). 안 받은 확인도 지난번 것으로 다시 건다
//   4) notify_state.json 에 합쳐 쓰고(잠금 · 다시 읽어 합치기), 알림이 켜져 있으면 휴대폰 알림
//   5) 새 알림 · 새 상품이 있으면 그 작은 사진을 받을 한 번짜리 일을 건다 (image_prefetch.dart — 같은 입구로 들어온다)
//   6) 앱이 꺼져 있을 때만: 친구 요청 · 같이 쓰는 도감 소식 (lib/notifications/friend_alerts.dart)
// 백그라운드에서는 notify_config.json(앱 화면이 써 둔 설정 · 내 채널 · 좋아요)만 읽는다. user.json · 카탈로그는 열지 않는다
// (사진 미리 받기 일만 카탈로그 파일에서 표지 주소를 찾는다 — 피드 상품의 thumb 이 있으면 카탈로그에 없는 새 상품도).
import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:workmanager/workmanager.dart';

import '../data/blob_store.dart';
import '../data/catalog.dart' show Catalog;
import '../data/gunpula.dart' show gunpulaBase, gunpulaRawBase, gunpulaUserAgent, manifestSignature, useGradeNames;
import '../l10n/l10n.dart';
import '../json_util.dart';
import '../notifications/feed_rules.dart';
import '../notifications/friend_alerts.dart';
import '../notifications/live_reminders.dart';
import '../notifications/preorder_reminders.dart';
import '../notifications/local_notifier.dart';
import '../notifications/notify_models.dart';
import 'image_prefetch.dart';

const catalogCheckUniqueName = 'hobbyatlas-catalog-check';
const catalogCheckTask = 'catalogCheck';

/// Gunpula 새 소식 파일 (scripts/atlas/build_notify_feed.mjs — 날짜마다 알릴 만한 변화 전부, 개수 제한 없음)
const notifyFeedPath = 'data/atlas/notify-feed.json';

/// 공식 예고 (알림 받기를 누른 예고의 단계를 본다)
const announcementsPath = 'data/announcements.json';

/// 예전 피드 (날짜마다 추가 20 · 변경 20개까지) — 위 파일이 아직 없거나 늦을 때만
const liteFeedPath = 'data/update-feed-lite.json';

/// 새 lite 피드는 왔는데 새 소식 파일이 아직 옛 판이면, 피드를 만든 뒤 이만큼은 다시 받아 본다
/// (Gunpula 의 Atlas 작업은 카탈로그 갱신이 끝난 뒤 몇 분 늦게 올린다)
const atlasGrace = Duration(hours: 2);

/// manifest 와 같은 판의 피드를 이만큼 못 받으면 그만 기다린다 (사진만 다시 받은 날처럼 피드가 안 바뀌는 갱신)
const pendingLimit = Duration(hours: 6);

/// WorkManager 가 앱이 꺼져 있어도 부르는 입구 (반드시 최상위 함수 + entry-point 표시)
@pragma('vm:entry-point')
void catalogCheckDispatcher() {
  Workmanager().executeTask((task, input) async {
    DartPluginRegistrant.ensureInitialized();
    try {
      if (task == imagePrefetchTask) {
        await runImagePrefetch();
        return true;
      }
      final r = await runCatalogCheck(background: true);
      debugPrint('[notify] 백그라운드 확인: 새 알림 ${r.liveCount} ${r.error}');
    } on Object catch (e) {
      debugPrint('[notify] 백그라운드 확인 실패: $e');
    }
    try {
      await checkFriendsInBackground(); // 친구 요청 · 같이 쓰기 (상품 소식이 실패해도 따로)
    } on Object catch (e) {
      debugPrint('[friends] 백그라운드 확인 실패: $e');
    }
    // 실패해도 true — 다시 시도는 다음 주기에 (Pages 가 잠깐 안 될 때 몰아서 다시 받지 않게)
    return true;
  });
}

/// 뒤 확인 간격. Gunpula 가 공식 예고를 낮 동안 여러 번 새로 만들어(공식 글은 일본 시각 10–13시 · 17–20시에 몰린다),
/// 저녁에 올라온 「내일 11時 예약」 · 낮에 올라온 「오늘 16時 · 18時 예약」을 30분 전 알림에 걸 수 있게 3시간.
/// 한 번에 manifest 5 KB, 예고 파일은 바뀐 때만(gzip 51 KB) — 하루 0.5 MB 안쪽. 대기 모드면 안드로이드가 더 늦춘다
const catalogCheckEvery = Duration(hours: 3);

/// 앱을 켤 때마다 부른다. 켜져 있으면 [catalogCheckEvery] 주기 등록, 꺼져 있으면 지운다.
Future<void> scheduleCatalogCheck({required bool enabled}) async {
  if (!LocalNotifier.supported) return; // 웹 미리보기 · 테스트
  try {
    await Workmanager().initialize(catalogCheckDispatcher);
    if (enabled) {
      await Workmanager().registerPeriodicTask(
        catalogCheckUniqueName,
        catalogCheckTask,
        frequency: catalogCheckEvery,
        initialDelay: const Duration(minutes: 30),
        constraints: Constraints(networkType: NetworkType.connected),
        // update = 이미 있으면 주기만 바꾸고 처음 등록한 때는 그대로 (앱을 열 때마다 주기를 처음부터 다시 세지 않는다).
        // keep 이던 때 12시간으로 등록한 폰은 keep 으로는 간격이 영영 안 바뀐다 (WorkManager 2.8+, 플러그인이 이미 지원 — 패치로 된다)
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(minutes: 30),
      );
    } else {
      await Workmanager().cancelByUniqueName(catalogCheckUniqueName);
    }
  } on Object catch (e) {
    debugPrint('[notify] WorkManager 등록 실패: $e');
  }
}

/// Gunpula Pages 에서 글자 파일 하나 (안 되면 raw.githubusercontent). 실패하면 null.
typedef FetchText = Future<String?> Function(String path);

Future<String?> fetchGunpula(String path) async {
  for (final base in [gunpulaBase, gunpulaRawBase]) {
    try {
      final res = await http
          .get(Uri.parse('$base$path'), headers: kIsWeb ? null : const {'User-Agent': gunpulaUserAgent})
          .timeout(const Duration(seconds: 40));
      if (res.statusCode == 200) return utf8.decode(res.bodyBytes);
      debugPrint('[notify] $base$path → HTTP ${res.statusCode}');
      if (res.statusCode == 404 && path == notifyFeedPath) return null; // 아직 Gunpula 에 없는 파일 — raw 도 같다
    } on Exception catch (e) {
      debugPrint('[notify] $base$path → $e');
    }
  }
  return null;
}

/// 확인 한 번의 결과 (화면에 "새 알림 n" · 오류 문구)
class CheckOutcome {
  const CheckOutcome({required this.liveCount, required this.posted, this.error = '', this.source = ''});
  final int liveCount;
  final int posted;
  final String error;

  /// 읽은 피드 (atlas · lite · atlas+lite, 받지 않았으면 빈 글자)
  final String source;
}

/// 피드 받기의 결과
class FeedLoad {
  const FeedLoad({required this.entries, required this.source, required this.settled});

  /// 날짜 새것부터 (못 받았으면 빈 목록)
  final List<FeedEntry> entries;

  /// atlas · lite · atlas+lite · 빈 글자(둘 다 못 받음)
  final String source;

  /// true = 이 manifest 와 같은 판을 다 봤다 → lastManifest 를 적는다. false = 다음 확인에서 다시 받는다.
  final bool settled;
}

/// 새 소식 파일 먼저, 같은 판이 아니면 lite 피드로 채운다.
///  - 새 소식 파일이 manifest 와 같은 판 → 그것만 (lite 는 받지 않는다)
///  - 새 소식 파일이 없음(404: Gunpula 에 아직 안 들어감) → lite 만, lite 가 같은 판이면 다 본 것으로
///  - 새 소식 파일이 옛 판 → 날짜별로 합쳐 지금 알릴 것은 알리고, lite 를 만든 지 [atlasGrace] 안이면 다시 받아 본다
///    (그 사이 늘어난 상품은 같은 날짜의 seenFeed 에 없으니 다음 확인에서 알림이 된다)
Future<FeedLoad> loadFeed(FetchText get, Map<String, Object?> manifest, DateTime now) async {
  final atlasJson = _decode(await get(notifyFeedPath));
  final atlas = atlasJson is Map<String, Object?> && atlasJson['schema'] == 1 ? parseFeed(atlasJson) : null;
  if (atlas != null && feedMatches(atlas, manifest)) return FeedLoad(entries: atlas, source: 'atlas', settled: true);
  final liteJson = _decode(await get(liteFeedPath));
  final lite = liteJson is Map<String, Object?> ? parseFeed(liteJson) : null;
  if (lite == null) {
    return FeedLoad(entries: atlas ?? const [], source: atlas == null ? '' : 'atlas', settled: false);
  }
  final entries = atlas == null ? lite : combineFeeds(atlas, lite);
  final source = atlas == null ? 'lite' : 'atlas+lite';
  if (!feedMatches(lite, manifest)) return FeedLoad(entries: entries, source: source, settled: false);
  final made = lite.first.generatedAt;
  final waitedEnough = made == null || now.toUtc().difference(made) > atlasGrace;
  return FeedLoad(entries: entries, source: source, settled: atlas == null || waitedEnough);
}

Object? _decode(String? text) {
  if (text == null) return null;
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

/// 이번 확인에서 예고 파일(445 KB · gzip 51 KB)을 받을까 — 쓸 곳이 있고, manifest 의 지문이 지난번에 읽은 판([NotifyState.liveKey])과
/// 다를 때만. 예전에는 알림 받는 예고가 하나라도 있으면 확인마다 받았다 (뒤 확인을 3시간마다로 줄이며 바꿈, 2026-11-14).
///  - 쓸 곳: 알림 받는 예고(단계) · 라이브 규칙 · 예약 시작 전(알림 받는 예고 · 좋아요한 상품의 예약 시각)
///  - 예약 시각을 아직 한 번도 안 읽은 기기(이 기능 전에 지문을 적음)는 파일이 그대로여도 한 번
///  - 지문이 없는 manifest(raw · 옛 판)는 판을 알 수 없다 → 알림 받는 예고가 있을 때만 예전처럼 받는다
/// 알림 받기를 누를 때의 단계는 앱 화면이 받아 둔 예고에서 온다. 그 판이 여기서 읽은 판보다 옛것이어도 단계가 넘어간 것은
/// 다음 판을 받을 때 알림이 된다 (예고 파일은 하루에도 여러 번 바뀐다)
bool shouldFetchAnnouncements(NotifyConfig config, NotifyState state, String annHash) {
  final follow = config.followed.isNotEmpty;
  final preorder = config.rule(preorderRule) && (follow || config.wanted.isNotEmpty);
  if (annHash.isEmpty) return follow;
  if (preorder && !state.preorderRead) return true;
  return (follow || preorder || config.rule(liveRule)) && annHash != state.liveKey;
}

/// 라이브 시작 전 알림을 걸고 거두는 함수 (기본: 휴대폰 — LocalNotifier.applyLive). 걸지 못한 예고 id 를 돌려준다
typedef ApplyLive = Future<Set<String>> Function(LiveReminderPlan plan);

/// 파일 → 계산 → 파일 (+ 휴대폰 알림). 앱 화면 · 백그라운드 공통.
Future<CheckOutcome> runCatalogCheck({
  bool background = false,
  DateTime? now,
  FetchText? fetch,
  ApplyLive? applyLive,
  SchedulePrefetch? schedulePrefetch,
}) async {
  final at = now ?? DateTime.now();
  final get = fetch ?? fetchGunpula;
  // 백그라운드(새 isolate)는 앱이 고른 화면 언어를 모른다 — 알림 글을 그 언어로 쓰려고 기기 파일에서 읽는다
  if (background) await L10n.load();
  // 새 등급의 라인 이름(grades.json)도 — 내 조건의 종류(MODEROID 이펙트 …)와 피드의 FeedItem.line 이 같은 이름이 되게.
  // 앱 화면은 Catalog 가 이미 채웠다
  if (background) useGradeNames(_decode(await BlobStore.read(Catalog.auxKey('grades.json'))));
  final config = NotifyConfig.fromJson(_decode(await BlobStore.read(notifyConfigKey)));
  final before = NotifyState.fromJson(_decode(await BlobStore.read(notifyStateKey)));

  // 오류 글은 한국어로 파일에 적는다 — 보일 때 번역 (NotifyStore.shortStatus, lib/l10n/zh/notify.dart)
  var error = '';
  var sig = '';
  var source = '';
  var pending = before.pending;
  var entries = const <FeedEntry>[];
  final manifest = _decode(await get('data/split/manifest.json'));
  if (manifest is! Map<String, Object?>) {
    error = '인터넷에 연결하지 못했어요';
  } else {
    sig = manifestSignature(manifest); // updated_at|total (+ |content_hash)
    if (sig != before.lastManifest || before.lastSeen.isEmpty) {
      final f = await loadFeed(get, manifest, at);
      entries = f.entries;
      source = f.source;
      if (f.source.isEmpty) {
        error = '새 소식 파일을 받지 못했어요';
        sig = ''; // 다음에 다시 받기
      } else if (!f.settled) {
        // 같은 판을 아직 못 받았다 → 다음 확인에서 다시. 처음 본 뒤 [pendingLimit] 이 지나면 그만 기다린다.
        final since = pending.startsWith('$sig|') ? DateTime.tryParse(pending.substring(sig.length + 1)) : null;
        if (since == null) {
          pending = '$sig|${at.toUtc().toIso8601String()}';
          sig = '';
        } else if (at.difference(since) < pendingLimit) {
          sig = '';
        } else {
          pending = '';
        }
      } else {
        pending = '';
      }
    }
  }

  // 예고 파일은 바뀐 때만 받는다 — 안 받으면 지난번에 읽은 라이브 · 예약으로 시작 전 알림 계획만 다시 한다
  final annHash = jStr(jMap(jMap(manifest)['files'])['announcements.json']);
  final annText = shouldFetchAnnouncements(config, before, annHash) ? await get(announcementsPath) : null;
  final announcements = _decode(annText);
  final gotLive = annText != null && jMap(announcements)['announcements'] is List;
  // 발행 직후 CDN 이 옛 파일을 주면(지문이 다름) 읽은 것은 쓰되 지문은 적지 않는다 → 다음 확인에서 다시 받는다
  final verified = gotLive && annHash.isNotEmpty && Catalog.auxMatches(annText, annHash);
  final plan = planCheck(
    streams: gotLive ? parseLiveStreams(announcements, at) : null,
    opens: gotLive ? parsePreorderOpens(announcements, at) : null,
    liveKey: verified ? annHash : (gotLive && before.liveKey.isEmpty ? '-' : null), // '-' = 읽기는 했다 (처음이 아님)
    announcements: announcements,
    config: config,
    state: before,
    entries: entries,
    manifestSig: sig,
    now: at,
    error: error,
    source: source,
    pending: pending,
  );
  // 시작 전 알림(라이브 · 예약)을 먼저 걸고 거둔다 — 걸지 못한 것은 "걸려 있음"에 적지 않아 다음 확인에서 다시 건다
  final failed = await (applyLive ?? (p) => LocalNotifier.applyLive(p, foreground: !background))(plan.allReminders);
  plan.liveScheduled.removeWhere((id, _) => failed.contains(id));
  plan.preorderScheduled.removeWhere((id, _) => failed.contains(id));
  // 쓰기 직전에 잠그고 파일을 다시 읽어 합친다 (그 사이 앱 화면 · 다른 확인이 썼을 수 있다)
  final fresh = await BlobStore.locked(notifyStateKey, () async {
    final disk = NotifyState.fromJson(_decode(await BlobStore.read(notifyStateKey)));
    final onDisk = {for (final r in disk.inbox) r.id};
    final next = NotifyState.merge(disk, plan.applyTo(before))..prune(at);
    await BlobStore.write(notifyStateKey, jsonEncode(next.toJson()));
    return [
      for (final r in plan.records)
        if (!onDisk.contains(r.id)) r,
    ];
  });

  // 사진 미리 받기는 덤 — 무엇이 잘못돼도 확인 결과는 그대로
  try {
    final kits = newPrefetchKits(fresh: fresh, entries: entries, before: before, config: config);
    await queueImagePrefetch(
      kits.keys.toList(),
      thumbs: kits,
      wifiOnly: config.prefetchWifiOnly,
      now: at,
      schedule: schedulePrefetch,
    );
  } on Object catch (e) {
    debugPrint('[prefetch] 줄 세우기 실패: $e');
  }

  var posted = 0;
  if (config.enabled && LocalNotifier.supported) {
    final alerts = buildAlerts(fresh);
    await LocalNotifier.post(alerts, foreground: !background);
    posted = alerts.length;
  }
  return CheckOutcome(liveCount: fresh.where((r) => !r.seen).length, posted: posted, error: error, source: source);
}
