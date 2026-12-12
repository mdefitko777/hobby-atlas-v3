// 메자스타 배틀 기록 (lib/logic/mezastar_play.dart) · 기본 금액. payload 에 넣지 않음.
// 기록은 계정 기기 기록으로 맞춘다 (device_state 'mz_plays' — 내 기기들끼리만, 다른 사용자와 섞이지 않음).
// 기본 금액은 이 기기에만 (가게마다 달라 기기를 따라간다).
part of '../user_store.dart';

mixin _MezastarLocal on ChangeNotifier {
  void _changed();
  String _now();

  /// 배틀 기록 — 새 판부터
  final List<MzPlay> mzPlays = [];

  /// 한 번 금액 기본값 (원) — 기록 칸에 미리 채운다
  int mzStartPrice = mzDefaultPrice;
  int mzCapturePrice = mzDefaultPrice;

  /// 친구와 같이 쓰는 도감(lib/sync/books_service.dart)과 마지막으로 맞춘 내용 — 책 id + 태그 id → 'owned' · 'liked'.
  /// 기기에만 (계정 기기 기록에 넣지 않는다). 이것과 지금 표시가 다른 칸 = 아직 안 보낸 내 변경
  String bookSyncedId = '';
  final Map<String, String> bookSynced = {};

  void setBookSynced(String bookId, Map<String, String> items) {
    if (bookId == bookSyncedId && mapEquals(items, bookSynced)) return;
    bookSyncedId = bookId;
    bookSynced
      ..clear()
      ..addAll(items);
    _changed();
  }

  /// 배틀 추천 화면 상태 (상대 · 순서 · 서포트 · 설정 · 이어 쓰는 한 판 id) — 뒤로 가도 그대로. 기기에만
  Map<String, Object?> mzBattle = {};

  void setMzBattle(Map<String, Object?> v) {
    mzBattle = v;
    _changed();
  }

  /// 순위 화면 상태 (탭 · 탄 · 룰렛 · 기믹 · 내 태그만) — 뒤로 가도 그대로. 기기에만
  Map<String, Object?> mzRank = {};

  void setMzRank(Map<String, Object?> v) {
    mzRank = v;
    _changed();
  }

  MzPlay? mzPlay(String id) => mzPlays.where((p) => p.id == id).firstOrNull;

  /// 같은 id 면 고치고, 없으면 시각 순서 자리에 넣는다 (새 판이 앞)
  void saveMzPlay(MzPlay p) {
    final stamped = MzPlay(
      id: p.id,
      at: p.at,
      store: p.store.trim(),
      startPrice: p.startPrice,
      foes: p.foes,
      foeGrades: p.foeGrades,
      captures: p.captures,
      updatedAt: _now(),
    );
    mzPlays.removeWhere((x) => x.id == p.id);
    final i = mzPlays.indexWhere((x) => x.at.isBefore(stamped.at));
    i < 0 ? mzPlays.add(stamped) : mzPlays.insert(i, stamped);
    _changed();
  }

  /// 지우기 → 지운 기록 (되돌리기용). 없으면 null
  MzPlay? deleteMzPlay(String id) {
    final p = mzPlay(id);
    if (p == null) return null;
    mzPlays.remove(p);
    _changed();
    return p;
  }

  void setMzPrices({int? start, int? capture}) {
    final s = start ?? mzStartPrice, c = capture ?? mzCapturePrice;
    if (s == mzStartPrice && c == mzCapturePrice) return;
    mzStartPrice = s;
    mzCapturePrice = c;
    _changed();
  }

  void _loadMezastar(Map<String, Object?> local) {
    mzPlays
      ..clear()
      ..addAll(jList(local['mz_plays']).map(MzPlay.fromJson).nonNulls)
      ..sort((a, b) => b.at.compareTo(a.at));
    mzBattle = Map.of(jMap(local['mz_battle']));
    mzRank = Map.of(jMap(local['mz_rank']));
    final book = jMap(local['book_synced']);
    bookSyncedId = jStr(book['id']);
    bookSynced
      ..clear()
      ..addAll({for (final e in jMap(book['items']).entries) e.key: '${e.value}'});
    final prices = jMap(local['mz_prices']);
    mzStartPrice = prices['start'] is num ? jInt(prices['start']) : mzDefaultPrice;
    mzCapturePrice = prices['capture'] is num ? jInt(prices['capture']) : mzDefaultPrice;
  }

  /// 비어 있거나 처음 값이면 적지 않는다 — 저장 파일 모양(골든)을 그대로 두려고
  Map<String, Object?> _mezastarJson() => {
    if (mzPlays.isNotEmpty) 'mz_plays': [for (final p in mzPlays) p.toJson()],
    if (mzBattle.isNotEmpty) 'mz_battle': mzBattle,
    if (mzRank.isNotEmpty) 'mz_rank': mzRank,
    if (bookSyncedId.isNotEmpty) 'book_synced': {'id': bookSyncedId, 'items': bookSynced},
    if (mzStartPrice != mzDefaultPrice || mzCapturePrice != mzDefaultPrice)
      'mz_prices': {'start': mzStartPrice, 'capture': mzCapturePrice},
  };
}
