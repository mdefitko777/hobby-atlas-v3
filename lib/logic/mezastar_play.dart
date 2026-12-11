// 메자스타 한 판 기록 · 통계 (순수 Dart). 저장은 UserStore local_state 'mz_plays' (계정 기기 기록으로 맞춤),
// 화면은 lib/screens/r_play_log_screen.dart · r_play_stats_screen.dart.
//
// 한 판 = 시작 1번(시작 금액) + 포획 0번 이상(포획 금액 · 노린 포켓몬 · 나온 볼 · 잡았나 · 실제로 받은 태그).
// 포획은 돈을 내면 태그가 꼭 하나 나온다 — 노린 포켓몬을 못 잡아도 다른 태그가 나온다 → '잡았나'와 '받은 태그'를 따로 적는다.
library;

import '../json_util.dart';

/// 기본 금액 (한국 태그스타 한 번 1,500원 — 시작 · 포획 따로)
const mzDefaultPrice = 1500;

/// 볼 (겟 타임 볼 룰렛) — 몬스터볼 ★2–3 · 슈퍼볼 ★4 · 하이퍼볼 ★5 · 마스터볼 ★6 까지 잡힌다는 이야기
enum MzBall { monster, great, ultra, master }

extension MzBallInfo on MzBall {
  /// 공식 한국어 이름
  String get label => switch (this) {
    MzBall.monster => '몬스터볼',
    MzBall.great => '슈퍼볼',
    MzBall.ultra => '하이퍼볼',
    MzBall.master => '마스터볼',
  };

  /// 공식 게임 아이콘 (PokeAPI sprites 의 도구 그림)
  String get icon => 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/${switch (this) {
    MzBall.monster => 'poke-ball',
    MzBall.great => 'great-ball',
    MzBall.ultra => 'ultra-ball',
    MzBall.master => 'master-ball',
  }}.png';
}

MzBall? _ball(Object? v) => MzBall.values.where((b) => b.name == v).firstOrNull;

/// 포획 한 번
class MzCapture {
  const MzCapture({
    required this.price,
    required this.target,
    this.targetGrade = 0,
    this.ball,
    this.caught = false,
    this.got = '',
    this.gotGrade = 0,
  });

  /// 낸 돈 (원)
  final int price;

  /// 노린 포켓몬의 태그 id (mz-intl:1-3-005) — '' = 안 적음
  final String target;
  final int targetGrade;
  final MzBall? ball;
  final bool caught;

  /// 실제로 받은 태그 (인쇄 id mz-intl:1-3-005@KR) — '' = 안 적음
  final String got;
  final int gotGrade;

  Map<String, Object?> toJson() => {
    'price': price,
    if (target.isNotEmpty) 'target': target,
    if (targetGrade > 0) 'target_grade': targetGrade,
    if (ball != null) 'ball': ball!.name,
    'caught': caught,
    if (got.isNotEmpty) 'got': got,
    if (gotGrade > 0) 'got_grade': gotGrade,
  };

  static MzCapture fromJson(Object? raw) {
    final m = jMap(raw);
    return MzCapture(
      price: jInt(m['price']),
      target: jStr(m['target']),
      targetGrade: jInt(m['target_grade']),
      ball: _ball(m['ball']),
      caught: m['caught'] == true,
      got: jStr(m['got']),
      gotGrade: jInt(m['got_grade']),
    );
  }
}

/// 한 판
class MzPlay {
  const MzPlay({
    required this.id,
    required this.at,
    required this.store,
    required this.startPrice,
    this.foes = const [],
    this.foeGrades = const [],
    this.captures = const [],
    this.updatedAt = '',
  });
  final String id;

  /// 한 날짜 · 시각 (기기 시각)
  final DateTime at;

  /// 가게 이름 (직접 적음)
  final String store;
  final int startPrice;

  /// 만난 상대 태그 id (최대 3) · 그 등급
  final List<String> foes;
  final List<int> foeGrades;
  final List<MzCapture> captures;

  /// 마지막으로 고친 시각 (ISO) — 두 기기 맞출 때 늦은 쪽
  final String updatedAt;

  int get captureSpend => captures.fold(0, (a, c) => a + c.price);
  int get spend => startPrice + captureSpend;

  /// 날짜 키 2026-12-11
  String get day =>
      '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'store': store,
    'start_price': startPrice,
    if (foes.isNotEmpty) 'foes': foes,
    if (foeGrades.isNotEmpty) 'foe_grades': foeGrades,
    if (captures.isNotEmpty) 'captures': [for (final c in captures) c.toJson()],
    if (updatedAt.isNotEmpty) 'updated_at': updatedAt,
  };

  static MzPlay? fromJson(Object? raw) {
    final m = jMap(raw);
    final id = jStr(m['id']);
    final at = DateTime.tryParse(jStr(m['at']));
    if (id.isEmpty || at == null) return null;
    return MzPlay(
      id: id,
      at: at,
      store: jStr(m['store']),
      startPrice: jInt(m['start_price']),
      foes: jList(m['foes']).whereType<String>().toList(),
      foeGrades: [for (final g in jList(m['foe_grades'])) jInt(g)],
      captures: [for (final c in jList(m['captures'])) MzCapture.fromJson(c)],
      updatedAt: jStr(m['updated_at']),
    );
  }
}

/// 태그 id → 같은 포켓몬끼리 묶는 키 (인쇄 id 의 @ 앞)
String mzTagOf(String id) {
  final at = id.indexOf('@');
  return at < 0 ? id : id.substring(0, at);
}

// ── 입력 검사 (Form validator 가 부른다) ─────────────────────────────────────────

enum MzPriceProblem { empty, notNumber, tooBig }

/// 한 번 금액: 0–100,000 원 (무료 판 = 0)
MzPriceProblem? mzPriceProblem(String raw) {
  final s = raw.replaceAll(RegExp(r'[,\s원]'), '');
  if (s.isEmpty) return MzPriceProblem.empty;
  final n = int.tryParse(s);
  if (n == null || n < 0) return MzPriceProblem.notNumber;
  if (n > 100000) return MzPriceProblem.tooBig;
  return null;
}

int mzParsePrice(String raw) => int.tryParse(raw.replaceAll(RegExp(r'[,\s원]'), '')) ?? 0;

enum MzStoreProblem { empty, tooLong }

/// 가게 이름: 1–30 글자
MzStoreProblem? mzStoreProblem(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return MzStoreProblem.empty;
  if (s.length > 30) return MzStoreProblem.tooLong;
  return null;
}

// ── 통계 ───────────────────────────────────────────────────────────────────────

/// 고른 기간 · 가게의 판들
List<MzPlay> mzFilter(List<MzPlay> plays, {DateTime? from, DateTime? to, String? store}) => [
  for (final p in plays)
    if ((from == null || !p.at.isBefore(from)) &&
        (to == null || p.at.isBefore(to)) &&
        (store == null || p.store == store))
      p,
];

/// 합계 한 줄
class MzTotals {
  const MzTotals({
    required this.games,
    required this.startSpend,
    required this.captureSpend,
    required this.captures,
    required this.caught,
  });
  final int games, startSpend, captureSpend, captures, caught;
  int get spend => startSpend + captureSpend;

  static MzTotals of(Iterable<MzPlay> plays) {
    var games = 0, start = 0, cap = 0, n = 0, ok = 0;
    for (final p in plays) {
      games++;
      start += p.startPrice;
      cap += p.captureSpend;
      n += p.captures.length;
      ok += p.captures.where((c) => c.caught).length;
    }
    return MzTotals(games: games, startSpend: start, captureSpend: cap, captures: n, caught: ok);
  }
}

/// 날짜마다 (새 날짜부터)
List<(String, MzTotals)> mzByDay(List<MzPlay> plays) {
  final days = <String, List<MzPlay>>{};
  for (final p in plays) {
    days.putIfAbsent(p.day, () => []).add(p);
  }
  final keys = days.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final k in keys) (k, MzTotals.of(days[k]!))];
}

/// 가게마다 (판 수 많은 쪽부터)
List<(String, MzTotals)> mzByStore(List<MzPlay> plays) {
  final m = <String, List<MzPlay>>{};
  for (final p in plays) {
    m.putIfAbsent(p.store, () => []).add(p);
  }
  final out = [for (final e in m.entries) (e.key, MzTotals.of(e.value))];
  out.sort((a, b) => b.$2.games != a.$2.games ? b.$2.games.compareTo(a.$2.games) : a.$1.compareTo(b.$1));
  return out;
}

/// 볼마다: 나온 수 · 잡은 수
Map<MzBall, ({int count, int caught})> mzBalls(List<MzPlay> plays) {
  final out = {for (final b in MzBall.values) b: (count: 0, caught: 0)};
  for (final p in plays) {
    for (final c in p.captures) {
      final b = c.ball;
      if (b == null) continue;
      final o = out[b]!;
      out[b] = (count: o.count + 1, caught: o.caught + (c.caught ? 1 : 0));
    }
  }
  return out;
}

/// 등급 하나의 확률: 상대를 적은 판 중 그 등급이 나온 판 · 그 등급을 노린 포획 중 잡은 것
class MzGradeRate {
  const MzGradeRate({
    required this.grade,
    required this.gamesSeen,
    required this.gamesWithFoes,
    required this.tries,
    required this.caught,
  });
  final int grade, gamesSeen, gamesWithFoes, tries, caught;
  double? get appearRate => gamesWithFoes == 0 ? null : gamesSeen / gamesWithFoes;
  double? get catchRate => tries == 0 ? null : caught / tries;
}

MzGradeRate mzGradeRate(List<MzPlay> plays, int grade) {
  var seen = 0, withFoes = 0, tries = 0, caught = 0;
  for (final p in plays) {
    if (p.foeGrades.isNotEmpty) {
      withFoes++;
      if (p.foeGrades.contains(grade)) seen++;
    }
    for (final c in p.captures) {
      if (c.targetGrade != grade) continue;
      tries++;
      if (c.caught) caught++;
    }
  }
  return MzGradeRate(grade: grade, gamesSeen: seen, gamesWithFoes: withFoes, tries: tries, caught: caught);
}

/// 노린 포켓몬마다: 시도 · 실패 · 쓴 돈 (실패 많은 쪽부터)
class MzTargetRow {
  const MzTargetRow({required this.tag, required this.tries, required this.fails, required this.spend});
  final String tag;
  final int tries, fails, spend;
}

List<MzTargetRow> mzByTarget(List<MzPlay> plays) {
  final m = <String, ({int tries, int fails, int spend})>{};
  for (final p in plays) {
    for (final c in p.captures) {
      if (c.target.isEmpty) continue;
      final k = mzTagOf(c.target);
      final o = m[k] ?? (tries: 0, fails: 0, spend: 0);
      m[k] = (tries: o.tries + 1, fails: o.fails + (c.caught ? 0 : 1), spend: o.spend + c.price);
    }
  }
  final out = [
    for (final e in m.entries) MzTargetRow(tag: e.key, tries: e.value.tries, fails: e.value.fails, spend: e.value.spend),
  ];
  out.sort((a, b) => b.fails != a.fails ? b.fails.compareTo(a.fails) : b.tries.compareTo(a.tries));
  return out;
}

/// 지금까지 적은 가게 이름 (최근에 간 곳부터, 중복 없이)
List<String> mzStores(List<MzPlay> plays) {
  final sorted = [...plays]..sort((a, b) => b.at.compareTo(a.at));
  final out = <String>[];
  for (final p in sorted) {
    if (p.store.isNotEmpty && !out.contains(p.store)) out.add(p.store);
  }
  return out;
}
