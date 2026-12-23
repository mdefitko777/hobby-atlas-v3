// 앱 업데이트 — GitHub 릴리스 apk-latest 의 version.json(.github/workflows/android-apk.yml 이 만든다)을 보고
//   · 내 빌드보다 새것이면 위 줄에 ⬇ 아이콘 (빨간 점)
//   · 큰 업데이트(major)면 앱을 열 때 한 번만 묻는다 (같은 빌드는 다시 묻지 않음)
//   · 업데이트 → 앱 안에서 받기(진행률) → 안드로이드 설치 창 (ota_update). 처음 한 번 「출처를 알 수 없는 앱 설치」 허용
//   · 「이 버전 건너뛰기」 를 누른 빌드는 ⬇ · 열 때 묻기에서 뺀다 (설정 › 앱 › 버전에서 손으로 확인하면 그래도 나온다)
// 내 빌드 번호는 APK 를 만들 때 --dart-define=APP_BUILD 로 넣는다. 0 = 손으로 만든 개발 빌드 → 확인하지 않는다.
// 다트 코드만 바뀐 업데이트는 새 APK 가 아니라 패치로 온다 (app_patch.dart) — version.json 의 build 는 그대로라
// 이 파일의 ⬇ · 묻기는 뜨지 않고, patch 칸(번호 · 바뀐 점)만 달라진다.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';

import '../data/class_demo_seed.dart' show classDemo;
import '../data/blob_store.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';

/// 이 APK 의 빌드 번호 (GitHub Actions 실행 번호)
const appBuild = int.fromEnvironment('APP_BUILD');

/// 릴리스 apk-latest 의 파일들
const updateBase = 'https://github.com/mdefitko777/hobby-atlas-v3/releases/download/apk-latest/';

/// 설정 › 버전 에 보이는 글자
String get appVersionLabel =>
    appBuild <= 0 ? tr('개발 버전') : (appVersion.isEmpty ? trf('버전 {n}', {'n': appBuild}) : appVersion);

/// 이 APK 의 버전 이름 (1.1.6 = pubspec 앞 두 자리 + 빌드 번호, --dart-define=APP_VERSION)
const appVersion = String.fromEnvironment('APP_VERSION');

/// version.json 한 벌
class UpdateInfo {
  const UpdateInfo({
    required this.build,
    this.version = '',
    required this.builtAt,
    required this.major,
    required this.apk,
    required this.sha256,
    required this.size,
    required this.notes,
    this.notesZh = const [],
  });

  final int build;

  /// 1.1.6 (옛 version.json 에는 없다 → 빌드 번호로)
  final String version;
  String get versionLabel => version.isEmpty ? trf('버전 {n}', {'n': build}) : version;
  final String builtAt;

  /// true = 앱을 열 때 한 번 묻는다, false(커밋에 [minor]) = ⬇ 아이콘만
  final bool major;
  final String apk;
  final String sha256;
  final int size;

  /// 바뀐 점 (커밋 제목, 8개까지 — 한국어)
  final List<String> notes;

  /// 바뀐 점 중국어 (커밋 본문의 `zh: …` 줄, .github/workflows/android-apk.yml). 옛 version.json · 그런 줄이 없으면 빈 목록
  final List<String> notesZh;

  /// 화면 언어의 바뀐 점 — 중국어 화면은 [notesZh] 만 (없으면 빈 목록 = 칸을 숨긴다, 한국어 커밋 제목을 보이지 않게)
  List<String> get shownNotes => L10n.isZh ? notesZh : notes;

  String get sizeLabel => size <= 0 ? '' : '${(size / 1048576).toStringAsFixed(0)} MB';

  static UpdateInfo? fromJson(Object? json) {
    final j = jMap(json);
    final build = jInt(j['build']);
    if (build <= 0) return null;
    return UpdateInfo(
      build: build,
      version: jStr(j['version']),
      builtAt: jStr(j['built_at']),
      major: j['major'] != false,
      apk: jStr(j['apk']).isEmpty ? 'hobby-atlas.apk' : jStr(j['apk']),
      sha256: jStr(j['sha256']),
      size: jInt(j['size']),
      notes: jList(j['notes']).whereType<String>().toList(),
      notesZh: jList(j['notes_zh']).whereType<String>().toList(),
    );
  }
}

/// version.json 의 patch 칸 — 지난 APK([build]) 위에 얹은 패치와 그 바뀐 점. 새 APK 가 나오면 칸이 비워진다
class PatchInfo {
  const PatchInfo({required this.build, required this.number, this.notes = const [], this.notesZh = const []});

  /// 패치가 얹힌 APK 의 빌드 번호 — 내 빌드와 같을 때만 내 것
  final int build;
  final int number;
  final List<String> notes;
  final List<String> notesZh;

  /// 화면 언어의 바뀐 점 ([UpdateInfo.shownNotes] 와 같은 규칙)
  List<String> get shownNotes => L10n.isZh ? notesZh : notes;

  static PatchInfo? fromJson(Object? json) {
    final j = jMap(json);
    final number = jInt(j['number']);
    if (number <= 0) return null;
    return PatchInfo(
      build: jInt(j['build']),
      number: number,
      notes: jList(j['notes']).whereType<String>().toList(),
      notesZh: jList(j['notes_zh']).whereType<String>().toList(),
    );
  }
}

/// 앱 전체가 함께 보는 한 벌: ⬇ 아이콘 · 설정의 "업데이트 확인" · 업데이트 시트
class AppUpdate extends ChangeNotifier {
  AppUpdate._();
  static final instance = AppUpdate._();

  /// 이 기기에서 업데이트를 할 수 있나 (안드로이드 + CI 가 만든 APK)
  /// 기말 시연판(CLASS_DEMO)은 다른 앱이라 진짜 앱의 새 판을 받지 않는다
  static bool get supported => !classDemo && !kIsWeb && defaultTargetPlatform == TargetPlatform.android && appBuild > 0;

  /// 받을 수 있는 새 빌드 (없으면 null)
  UpdateInfo? available;

  /// 마지막으로 읽은 version.json 의 patch 칸 (없으면 null)
  PatchInfo? patch;

  /// 패치 [number] 의 바뀐 점 — version.json 이 말하는 패치가 내 빌드의 그 번호일 때만 (아니면 빈 목록)
  List<String> patchNotes(int? number, {int build = appBuild}) {
    final p = patch;
    return p != null && p.build == build && p.number == number ? p.shownNotes : const [];
  }

  /// 받는 중 0–100 (null = 받지 않는 중)
  int? progress;

  /// 마지막 오류 (화면 토스트)
  String error = '';

  /// 마지막 확인이 version.json 을 받지 못했다 (오프라인 · 시간 초과 · HTTP 오류) — 「최신 버전이에요」와 구별
  bool checkFailed = false;

  DateTime? _lastCheck;
  StreamSubscription<OtaEvent>? _download;

  /// version.json 확인. [force] 가 아니면 한 시간에 한 번 (받은 때만 센다 — 못 받았으면 다음에 바로 다시).
  /// 새 빌드면 [available] 을 채우고 돌려준다. 못 받으면 [checkFailed] = true, 지난 결과를 그대로 돌려준다.
  /// 건너뛴 빌드는 [available] 에 넣지 않는다 (⬇ · 열 때 묻기를 쉬게) — [force] 로 손수 확인하면 다시 채운다.
  /// 건너뛰기는 "조르지 마라" 이지 "못 받게 하라" 가 아니다 (2026-11-22 주인).
  Future<UpdateInfo?> check({bool force = false, Future<String?> Function(Uri)? fetch}) async {
    if (!supported && fetch == null) return null;
    final now = DateTime.now();
    if (!force && _lastCheck != null && now.difference(_lastCheck!) < const Duration(hours: 1)) return available;
    final before = _lastCheck;
    _lastCheck = now; // 확인하는 동안 겹쳐 부르지 않게
    final uri = Uri.parse('${updateBase}version.json');
    final text = await (fetch ?? _get)(uri);
    if (text == null) {
      _lastCheck = before;
      checkFailed = true;
      notifyListeners();
      return available;
    }
    checkFailed = false;
    final json = _decode(text);
    final info = UpdateInfo.fromJson(json);
    final next = info != null && info.build > appBuild ? info : null;
    // 손으로 확인한(force) 건너뛴 빌드도 [available] 에 넣는다 — 안 넣으면 그 자리에서 「업데이트」를 눌러 받는 동안
    // 위 줄 ⬇(진행률)과 설정 줄의 「새 버전」이 없어 받는 중인 것을 따라갈 길이 사라진다
    available = next != null && !force && next.build <= await _skippedBuild() ? null : next;
    patch = PatchInfo.fromJson(jMap(json)['patch']);
    notifyListeners();
    return available;
  }

  static Future<String?> _get(Uri uri) async {
    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      return res.statusCode == 200 ? utf8.decode(res.bodyBytes) : null;
    } on Object catch (e) {
      debugPrint('[update] $uri → $e');
      return null;
    }
  }

  static const _askedKey = 'update_asked';
  static const _skippedKey = 'update_skipped';

  int? _skipped;

  /// 건너뛴 빌드 번호 (없으면 0) — 확인할 때마다 파일을 읽지 않게 한 번만 읽어 둔다
  Future<int> _skippedBuild() async => _skipped ??= int.tryParse(await BlobStore.read(_skippedKey) ?? '') ?? 0;

  /// 이 빌드를 앱을 열 때 물어볼까 (큰 업데이트 · 건너뛰지 않은 · 아직 안 물어본 빌드)
  Future<bool> shouldAsk(UpdateInfo info) async =>
      info.major &&
      info.build > await _skippedBuild() &&
      (int.tryParse(await BlobStore.read(_askedKey) ?? '') ?? 0) < info.build;

  Future<void> markAsked(UpdateInfo info) => BlobStore.write(_askedKey, '${info.build}');

  /// 「이 버전 건너뛰기」 — 이 빌드까지는 ⬇ 도 열 때 묻기도 하지 않는다 (더 새 빌드가 나오면 다시 뜬다).
  /// [available] 은 기기에 적기 전에 바로 비운다 — 시트를 닫는 순간 ⬇ 가 사라지게 (2026-11-22 주인)
  Future<void> skip(UpdateInfo info) async {
    _skipped = info.build;
    available = null;
    notifyListeners();
    await BlobStore.write(_skippedKey, '${info.build}');
  }

  /// 받기 → 설치 창. 진행률은 [progress], 끝나면(설치 창이 뜨면) null.
  void start(UpdateInfo info) {
    if (progress != null) return;
    progress = 0;
    error = '';
    notifyListeners();
    _download = OtaUpdate()
        .execute(
          '$updateBase${info.apk}',
          destinationFilename: 'hobby-atlas.apk',
          sha256checksum: info.sha256.isEmpty ? null : info.sha256,
        )
        .listen(
          (e) {
            switch (e.status) {
              case OtaStatus.DOWNLOADING:
                progress = int.tryParse(e.value ?? '') ?? progress;
              case OtaStatus.INSTALLING || OtaStatus.INSTALLATION_DONE:
                progress = null; // 안드로이드 설치 창으로
              case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                _fail(tr('「출처를 알 수 없는 앱 설치」를 허용해야 업데이트할 수 있어요'));
              case OtaStatus.CHECKSUM_ERROR:
                _fail(tr('받은 파일이 깨졌어요 · 다시 시도해 주세요'));
              case OtaStatus.ALREADY_RUNNING_ERROR:
                break;
              default:
                _fail(trf('업데이트를 받지 못했어요 ({status})', {'status': e.status.name}));
            }
            notifyListeners();
          },
          onError: (Object e) {
            _fail(tr('업데이트를 받지 못했어요'));
            notifyListeners();
          },
        );
  }

  void _fail(String message) {
    progress = null;
    error = message;
    _download?.cancel();
  }

  @visibleForTesting
  void debugReset() {
    available = null;
    patch = null;
    progress = null;
    error = '';
    checkFailed = false;
    _lastCheck = null;
    _skipped = null;
  }
}

Object? _decode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}
