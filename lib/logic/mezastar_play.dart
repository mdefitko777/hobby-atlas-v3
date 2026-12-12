// 메자스타 한 판 기록 · 통계 (순수 Dart). 저장은 UserStore local_state 'mz_plays' (계정 기기 기록으로 맞춤),
// 화면은 lib/screens/r_play_log_screen.dart · r_play_stats_screen.dart.
//
// 한 판 = 시작 1번(시작 금액) + 볼 던지기. 순서는 게임 그대로 (공식 플레이 방법 · 2026-12-12 주인):
//   볼이 정해진다 → 만난 상대 1~3마리가 잡힌다 → 잡은 것마다 돈을 내고 태그로 만들지 고른다 → 가끔 교환 찬스.
// 잡은 비율은 산 것 · 안 산 것을 똑같이 한 번씩 센다 ([mzOutcomes]).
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
  String get icon =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/${switch (this) {
        MzBall.monster => 'poke-ball',
        MzBall.great => 'great-ball',
        MzBall.ultra => 'ultra-ball',
        MzBall.master => 'master-ball',
      }}.png';
}

MzBall? _ball(Object? v) => MzBall.values.where((b) => b.name == v).firstOrNull;

/// 잡은 포켓몬 하나 — [bought] = 돈을 내고 태그로 만들었나
class MzCatch {
  const MzCatch({required this.tag, this.grade = 0, this.bought = false});

  /// 인쇄 id (mz-intl:1-3-005@KR)
  final String tag;
  final int grade;
  final bool bought;

  Map<String, Object?> toJson() => {'tag': tag, if (grade > 0) 'grade': grade, if (bought) 'bought': true};

  static MzCatch fromJson(Object? raw) {
    final m = jMap(raw);
    return MzCatch(tag: jStr(m['tag']), grade: jInt(m['grade']), bought: m['bought'] == true);
  }
}

/// 교환 찬스 — 떴으면 적는다. [got] 이 비면 떴지만 바꾸지 않은 것
class MzTrade {
  const MzTrade({this.gave = '', this.gaveGrade = 0, this.got = '', this.gotGrade = 0});

  /// 내준 태그 · 받은 태그 (인쇄 id) · 그 등급
  final String gave, got;
  final int gaveGrade, gotGrade;
  bool get done => gave.isNotEmpty && got.isNotEmpty;

  Map<String, Object?> toJson() => {
    if (gave.isNotEmpty) 'gave': gave,
    if (gaveGrade > 0) 'gave_grade': gaveGrade,
    if (got.isNotEmpty) 'got': got,
    if (gotGrade > 0) 'got_grade': gotGrade,
  };

  static MzTrade fromJson(Object? raw) {
    final m = jMap(raw);
    return MzTrade(
      gave: jStr(m['gave']),
      gaveGrade: jInt(m['gave_grade']),
      got: jStr(m['got']),
      gotGrade: jInt(m['got_grade']),
    );
  }
}

/// 볼 던지기 한 번
class MzCapture {
  const MzCapture({
    required this.price,
    required this.target,
    this.targetGrade = 0,
    this.ball,
    this.caught = false,
    this.got = '',
    this.gotGrade = 0,
    this.catches,
    this.trade,
  });

  /// 이 던지기로 낸 돈 모두 (원) — 산 마리 수 × 한 마리 금액
  final int price;

  /// 노린 포켓몬의 태그 id (mz-intl:1-3-005) — '' = 안 적음
  final String target;
  final int targetGrade;
  final MzBall? ball;

  /// 옛 기록(2026-12-12 앞): 노린 것을 잡았나 · 받은 태그 하나. 새 기록은 [catches] 에서 만든다
  final bool caught;
  final String got;
  final int gotGrade;

  /// 잡은 포켓몬 전부 (빈 목록 = 다 놓침). null = 옛 기록
  final List<MzCatch>? catches;
  final MzTrade? trade;

  /// 노린 포켓몬을 잡았나
  bool get hitTarget => switch (catches) {
    null => caught,
    final c => target.isNotEmpty && c.any((x) => mzTagOf(x.tag) == mzTagOf(target)),
  };

  /// 산 마리 수
  int get bought => catches?.where((c) => c.bought).length ?? (got.isNotEmpty ? 1 : 0);

  Map<String, Object?> toJson() {
    final first = catches?.where((c) => c.bought).firstOrNull;
    final g = first?.tag ?? got, gg = first?.grade ?? gotGrade;
    return {
      'price': price,
      if (target.isNotEmpty) 'target': target,
      if (targetGrade > 0) 'target_grade': targetGrade,
      if (ball != null) 'ball': ball!.name,
      'caught': hitTarget,
      if (g.isNotEmpty) 'got': g,
      if (gg > 0) 'got_grade': gg,
      if (catches != null) 'catches': [for (final c in catches!) c.toJson()],
      if (trade != null) 'trade': trade!.toJson(),
    };
  }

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
      catches: m['catches'] is List ? [for (final c in jList(m['catches'])) MzCatch.fromJson(c)] : null,
      trade: m['trade'] is Map ? MzTrade.fromJson(m['trade']) : null,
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

  /// 가게 이름 — 공식 목록(lib/data/mz_stores.dart)에서 고르거나 직접 적음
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

/// 볼을 던졌을 때 앞에 있던 포켓몬마다: 잡았나 (산 것 · 안 산 것 똑같이 한 번).
/// 옛 기록은 노린 포켓몬 하나만 안다
List<({String tag, int grade, bool caught})> mzOutcomes(MzPlay p, MzCapture c) {
  final got = c.catches;
  if (got == null) {
    return [if (c.target.isNotEmpty) (tag: mzTagOf(c.target), grade: c.targetGrade, caught: c.caught)];
  }
  final left = [...got];
  final out = <({String tag, int grade, bool caught})>[];
  for (final (i, f) in p.foes.indexed) {
    final k = left.indexWhere((x) => mzTagOf(x.tag) == mzTagOf(f));
    if (k >= 0) left.removeAt(k);
    out.add((tag: mzTagOf(f), grade: i < p.foeGrades.length ? p.foeGrades[i] : 0, caught: k >= 0));
  }
  // 상대를 안 적은 판 — 잡은 것만 안다
  for (final x in left) {
    out.add((tag: mzTagOf(x.tag), grade: x.grade, caught: true));
  }
  return out;
}

/// 합계 한 줄
class MzTotals {
  const MzTotals({
    required this.games,
    required this.startSpend,
    required this.captureSpend,
    required this.captures,
    required this.tries,
    required this.caught,
    required this.bought,
  });

  /// [captures] = 볼 던진 수 · [tries] = 그때 앞에 있던 상대 수 · [caught] = 잡은 수(안 산 것도) · [bought] = 산 수
  final int games, startSpend, captureSpend, captures, tries, caught, bought;
  int get spend => startSpend + captureSpend;

  static MzTotals of(Iterable<MzPlay> plays) {
    var games = 0, start = 0, cap = 0, n = 0, tries = 0, ok = 0, paid = 0;
    for (final p in plays) {
      games++;
      start += p.startPrice;
      cap += p.captureSpend;
      n += p.captures.length;
      for (final c in p.captures) {
        final o = mzOutcomes(p, c);
        tries += o.length;
        ok += o.where((x) => x.caught).length;
        paid += c.bought;
      }
    }
    return MzTotals(
      games: games,
      startSpend: start,
      captureSpend: cap,
      captures: n,
      tries: tries,
      caught: ok,
      bought: paid,
    );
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

/// 볼마다: 나온 수 · 그때 앞에 있던 상대 수 · 잡은 수
Map<MzBall, ({int count, int tries, int caught})> mzBalls(List<MzPlay> plays) {
  final out = {for (final b in MzBall.values) b: (count: 0, tries: 0, caught: 0)};
  for (final p in plays) {
    for (final c in p.captures) {
      final b = c.ball;
      if (b == null) continue;
      final o = out[b]!, r = mzOutcomes(p, c);
      out[b] = (count: o.count + 1, tries: o.tries + r.length, caught: o.caught + r.where((x) => x.caught).length);
    }
  }
  return out;
}

/// 교환 찬스: 하나라도 잡은 던지기 [chances] 번 중 [seen] 번 떴고, 바꾼 것 [done] 번 (같은 등급 [same] · 더 높은 등급 [up])
({int chances, int seen, int done, int same, int up}) mzTrades(List<MzPlay> plays) {
  var chances = 0, seen = 0, done = 0, same = 0, up = 0;
  for (final p in plays) {
    for (final c in p.captures) {
      if (c.catches == null || c.catches!.isEmpty) continue; // 옛 기록은 떴는지 모른다
      chances++;
      final t = c.trade;
      if (t == null) continue;
      seen++;
      if (!t.done) continue;
      done++;
      if (t.gotGrade > t.gaveGrade) {
        up++;
      } else if (t.gotGrade == t.gaveGrade) {
        same++;
      }
    }
  }
  return (chances: chances, seen: seen, done: done, same: same, up: up);
}

/// 바꾼 교환들 (새 판부터)
List<MzTrade> mzTradeList(List<MzPlay> plays) => [
  for (final p in [...plays]..sort((a, b) => b.at.compareTo(a.at)))
    for (final c in p.captures)
      if (c.trade case final t? when t.done) t,
];

/// 등급 하나의 확률: 상대를 적은 판 중 그 등급이 나온 판 · 볼을 던졌을 때 앞에 있던 그 등급 중 잡은 것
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
      for (final o in mzOutcomes(p, c)) {
        if (o.grade != grade) continue;
        tries++;
        if (o.caught) caught++;
      }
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
      m[k] = (tries: o.tries + 1, fails: o.fails + (c.hitTarget ? 0 : 1), spend: o.spend + c.price);
    }
  }
  final out = [
    for (final e in m.entries)
      MzTargetRow(tag: e.key, tries: e.value.tries, fails: e.value.fails, spend: e.value.spend),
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
