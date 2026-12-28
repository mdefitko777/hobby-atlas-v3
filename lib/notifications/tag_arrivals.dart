// 좋아요(♡)한 포켓몬의 메자스타 태그가 한국에 새로 나오면 휴대폰 알림 — 도감 › 포켓몬 › 수집의 🔔(「기다리는 중」).
// 3시간마다 도는 뒤 확인은 카탈로그 · 태그 파일을 열지 않아서, 앱이 켜져 있을 때(처음 · 돌아올 때) 앱 안에서 본다.
// 같은 태그의 다른 지역 인쇄는 tagId 로 묶이므로, 한국 도감에 처음 보이는 tagId = 한국에 나온 것.
import 'dart:convert';

import '../data/blob_store.dart';
import '../data/tag_atlas.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';
import 'feed_rules.dart' show SystemAlert;
import 'notify_models.dart' show stableId;

/// 알림을 누르면 → 그 포켓몬 도감 (s_app_shell)
String tagArrivalPayload(int dex) => 'dex:$dex';

const tagArrivalSeenKey = 'tag_arrivals_seen.json';

/// 좋아요한 포켓몬마다 한국 도감에서 처음 보는 태그만 돌려주고 "봤음"을 지금 목록으로 바꾼다.
/// 막 ♡ 한 포켓몬은 지금 있는 태그를 알리지 않는다 (기준만 적는다).
Future<List<TagCard>> takeTagArrivals(Set<int> liked, TagBook kr) => BlobStore.locked(tagArrivalSeenKey, () async {
  Map<String, Object?> seen;
  try {
    seen = jMap(jsonDecode(await BlobStore.read(tagArrivalSeenKey) ?? '{}'));
  } on FormatException {
    seen = {};
  }
  final next = <String, List<String>>{};
  final fresh = <TagCard>[];
  for (final dex in liked) {
    final cards = [
      for (final c in kr.cards)
        if (c.dex == dex) c,
    ];
    next['$dex'] = {for (final c in cards) c.tagId}.toList()..sort();
    final old = seen['$dex'];
    if (old == null) continue;
    final known = jList(old).whereType<String>().toSet();
    for (final c in cards) {
      if (known.add(c.tagId)) fresh.add(c);
    }
  }
  final changed = jsonEncode(next) != jsonEncode(seen);
  if (changed) await BlobStore.write(tagArrivalSeenKey, jsonEncode(next));
  return fresh;
});

SystemAlert tagArrivalAlert(TagCard c) => SystemAlert(
  id: stableId('tag:${c.tagId}'),
  channel: 'tags',
  title: trf('메자스타 한국 · {name}', {'name': c.name}),
  body: tr('기다리던 태그가 한국에 나왔어요.'),
  payload: tagArrivalPayload(c.dex),
);

/// 앱 안 확인 — 한국 도감을 읽어(받아 둔 파일) 새로 나온 것을 알림으로
Future<List<SystemAlert>> checkTagArrivals(Set<int> liked) async {
  if (liked.isEmpty) return const [];
  final kr = await TagAtlas.book(TagGame.mezastar, mezastarRegions.first);
  return [for (final c in await takeTagArrivals(liked, kr)) tagArrivalAlert(c)];
}
