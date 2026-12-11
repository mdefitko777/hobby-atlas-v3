// 메자스타 배틀 추천 (순수 Dart — 위젯 · 데이터 파일 없음). 화면은 lib/screens/r_battle_screen.dart.
//
// 무엇을 하나: 내 태그(구매함) 중 3장 + 턴마다 누가 칠지 + 기믹(메가 · 다이맥스 · Z기술)을 언제 쓸지를 다 해 보고,
// 상대 3마리에게 준 피해가 가장 큰 계획을 고른다. 숫자는 모두 추정 (공식 공식은 공개되지 않았다) — 화면에 「비공식」.
//
// 규칙 (주인 2026-12-11 + 일본 공략):
//   · 턴마다 우리 3마리 중 1마리가 친다 — 기술은 상대 3마리를 같은 피해로 모두 친다 (상대도 같다).
//   · 친 태그는 다음 턴 피로 → 못 친다. 그다음 턴엔 다시 칠 수 있다 (A → B → A).
//   · HP 가 0 이 되면 기절 — 우리 쪽도 기절한다. 기절한 태그는 더 못 친다.
//   · 상대는 정해 준 순서대로 한 마리씩 친다 (기절한 상대는 건너뛴다). 누가 먼저 치는지는 고를 수 있다.
//   · 한 판 3턴 (2026-12-12 주인: 턴 수는 3 하나).
//   · 상대 공격은 우리 공격보다 약하다 — [mzFoeScale] (2026-12-12 주인: 상대 피해가 너무 컸다).
//   · 기믹은 한 판에 종류마다 한 번: 메가 = 그 뒤로 능력치 +15, 다이맥스 = 다음 두 번 공격 +100 · 다이 기술,
//     Z기술 = 그 한 번 ×1.2 (주인이 준 일본 플레이어 실측표).
// 피해 = K × (공격 + 룰렛) ÷ 방어 × 타입 배율 × 같은 타입 1.2 × 기술 룰렛 배율 × 기믹 — 타입 배율은 일본 실측 1.6 · 0.65 · 0.4.
library;

import 'dart:math' as math;

/// 영어 타입 이름 (데이터 그대로) — 표 순서
const mzTypes = [
  'Normal',
  'Fire',
  'Water',
  'Electric',
  'Grass',
  'Ice',
  'Fighting',
  'Poison',
  'Ground',
  'Flying',
  'Psychic',
  'Bug',
  'Rock',
  'Ghost',
  'Dragon',
  'Dark',
  'Steel',
  'Fairy',
];

/// 본가 상성 (공격 타입 → 효과가 다른 방어 타입: 2 = 굉장함, h = 별로, 0 = 없음)
const _chart = <String, ({List<String> x2, List<String> half, List<String> zero})>{
  'Normal': (x2: [], half: ['Rock', 'Steel'], zero: ['Ghost']),
  'Fire': (x2: ['Grass', 'Ice', 'Bug', 'Steel'], half: ['Fire', 'Water', 'Rock', 'Dragon'], zero: []),
  'Water': (x2: ['Fire', 'Ground', 'Rock'], half: ['Water', 'Grass', 'Dragon'], zero: []),
  'Electric': (x2: ['Water', 'Flying'], half: ['Electric', 'Grass', 'Dragon'], zero: ['Ground']),
  'Grass': (
    x2: ['Water', 'Ground', 'Rock'],
    half: ['Fire', 'Grass', 'Poison', 'Flying', 'Bug', 'Dragon', 'Steel'],
    zero: [],
  ),
  'Ice': (x2: ['Grass', 'Ground', 'Flying', 'Dragon'], half: ['Fire', 'Water', 'Ice', 'Steel'], zero: []),
  'Fighting': (
    x2: ['Normal', 'Ice', 'Rock', 'Dark', 'Steel'],
    half: ['Poison', 'Flying', 'Psychic', 'Bug', 'Fairy'],
    zero: ['Ghost'],
  ),
  'Poison': (x2: ['Grass', 'Fairy'], half: ['Poison', 'Ground', 'Rock', 'Ghost'], zero: ['Steel']),
  'Ground': (x2: ['Fire', 'Electric', 'Poison', 'Rock', 'Steel'], half: ['Grass', 'Bug'], zero: ['Flying']),
  'Flying': (x2: ['Grass', 'Fighting', 'Bug'], half: ['Electric', 'Rock', 'Steel'], zero: []),
  'Psychic': (x2: ['Fighting', 'Poison'], half: ['Psychic', 'Steel'], zero: ['Dark']),
  'Bug': (
    x2: ['Grass', 'Psychic', 'Dark'],
    half: ['Fire', 'Fighting', 'Poison', 'Flying', 'Ghost', 'Steel', 'Fairy'],
    zero: [],
  ),
  'Rock': (x2: ['Fire', 'Ice', 'Flying', 'Bug'], half: ['Fighting', 'Ground', 'Steel'], zero: []),
  'Ghost': (x2: ['Psychic', 'Ghost'], half: ['Dark'], zero: ['Normal']),
  'Dragon': (x2: ['Dragon'], half: ['Steel'], zero: ['Fairy']),
  'Dark': (x2: ['Psychic', 'Ghost'], half: ['Fighting', 'Dark', 'Fairy'], zero: []),
  'Steel': (x2: ['Ice', 'Rock', 'Fairy'], half: ['Fire', 'Water', 'Electric', 'Steel'], zero: []),
  'Fairy': (x2: ['Fighting', 'Dragon', 'Dark'], half: ['Fire', 'Poison', 'Steel'], zero: []),
};

/// 메자스타 배율 (일본 플레이어 실측): 굉장함 1.6 · 별로 0.65 · 거의 없음 0.4
const mzSuper = 1.6, mzNotVery = 0.65, mzImmune = 0.4, mzStab = 1.2;

/// 공격 타입 하나 → 방어 타입 하나
double typeFactor(String atk, String def) {
  final row = _chart[atk];
  if (row == null) return 1;
  if (row.x2.contains(def)) return mzSuper;
  if (row.half.contains(def)) return mzNotVery;
  if (row.zero.contains(def)) return mzImmune;
  return 1;
}

/// 공격 타입 → 방어 타입들 (두 타입이면 곱한다: 1.6 × 1.6 = 2.56)
double typeMult(String atk, List<String> defTypes) => defTypes.fold(1.0, (m, d) => m * typeFactor(atk, d));

/// 기술 하나
class MzMove {
  const MzMove({required this.name, required this.type, this.category = '', this.ar = 100, this.gimmick = false});
  final String name;
  final String type;

  /// Physical · Special · ''
  final String category;
  final double ar;
  final bool gimmick;
}

/// 기믹 종류 (데이터의 gimmick 글자 → 엔진이 다루는 것)
enum MzGimmick { none, mega, dynamax, zMove, other }

MzGimmick gimmickOf(String s) => switch (s) {
  'Mega Evolution' => MzGimmick.mega,
  'Dynamax' || 'Gigantamax' => MzGimmick.dynamax,
  'Z-Move' || 'Z-Move Signature' => MzGimmick.zMove,
  '' => MzGimmick.none,
  _ => MzGimmick.other,
};

/// 싸우는 태그 하나 (우리 · 상대 같음)
class MzFighter {
  const MzFighter({
    required this.id,
    required this.types,
    required this.hp,
    required this.atk,
    required this.def,
    required this.spa,
    required this.spd,
    required this.spe,
    required this.energy,
    required this.moves,
    this.grade = 0,
    this.gimmick = MzGimmick.none,
    this.wheel = const [],
    this.species = '',
  });
  final String id;

  /// 같은 포켓몬 세기 (이름) — 없으면 [id]
  final String species;
  String get kind => species.isEmpty ? id : species;
  final List<String> types;
  final int hp, atk, def, spa, spd, spe, energy, grade;

  /// [0] = 늘 쓰는 기술, 기믹 기술은 gimmick: true
  final List<MzMove> moves;
  final MzGimmick gimmick;

  /// 공격 룰렛 [작은 · 중간 · 큰] — 없으면 등급으로 어림
  final List<int> wheel;

  MzMove get main => moves.firstWhere((m) => !m.gimmick, orElse: () => moves.first);
  MzMove? get special => moves.where((m) => m.gimmick).firstOrNull;

  /// 계획에 쓰는 룰렛 값 (가운데 칸) — 실제로는 멈추는 곳에 따라 다르다
  int get roulette => wheel.length >= 2 ? wheel[1] : (grade >= 5 ? 20 : 10);

  /// 룰렛 가장 큰 칸 (상세 화면)
  int get rouletteMax => wheel.isNotEmpty ? wheel.reduce(math.max) : (grade >= 5 ? 35 : 20);

  /// 룰렛 칸들 (작은 → 큰) — 판 중에 실제로 나온 칸을 고르는 데 쓴다. 없으면 등급으로 어림
  List<int> get wheelValues {
    final w = {...wheel}.toList()..sort();
    if (w.isNotEmpty) return w;
    return grade >= 5 ? const [10, 20, 35] : const [5, 10, 20];
  }
}

/// 피해 크기 맞춤 (보통 태그끼리 한 번에 HP 의 3분의 1쯤이 되게)
const mzDamageScale = 40.0;

/// 상대(야생) 공격은 우리 공격의 절반쯤 — 실제 판에서 한 번에 우리 HP 의 15–25% 정도
const mzFoeScale = 0.5;

/// 한 판 턴 수
const mzTurns = 3;

/// 한 번 치기의 계산 — 상세 시트가 줄마다 보여 준다
class MzStrike {
  const MzStrike({
    required this.move,
    required this.off,
    required this.roulette,
    required this.defStat,
    required this.type,
    required this.stab,
    required this.ar,
    required this.boost,
    required this.damage,
  });
  final MzMove move;

  /// 공격 수치 (기술 종류에 따라 공격 · 특수공격, 메가 +15 · 다이맥스 +100 포함)
  final double off;
  final int roulette;

  /// 받는 쪽 방어 · 특수방어
  final double defStat;

  /// 타입 배율 · 같은 타입 · 기술 룰렛 배율(%) · 기믹 배율
  final double type, stab, ar, boost;
  final double damage;
}

/// 공격 수치: 물리 → 공격, 특수 → 특수공격, 모르면 뚜렷이 큰 쪽 · 아니면 에너지
double _offStat(MzFighter f, MzMove m) {
  final a = f.atk.toDouble(), s = f.spa.toDouble();
  if (m.category == 'Physical' && a > 0) return a;
  if (m.category == 'Special' && s > 0) return s;
  if (a >= s * 1.5) return a;
  if (s >= a * 1.5) return s;
  return f.energy > 0 ? f.energy.toDouble() : math.max(a, s);
}

double _defStat(MzFighter f, MzMove m) {
  final d = f.def.toDouble(), s = f.spd.toDouble();
  final v = switch (m.category) {
    'Physical' => d,
    'Special' => s,
    _ => (d + s) / 2,
  };
  return math.max(v, 20);
}

/// [att] 가 [move] 로 [def] 를 칠 때. [statBoost] = 메가 뒤 +15, [offBoost] = 다이맥스 +100, [boost] = Z기술 1.2,
/// [roulette] = 판에서 실제로 나온 룰렛 칸 (없으면 가운데 칸으로 어림)
MzStrike strike(
  MzFighter att,
  MzMove move,
  MzFighter def, {
  int statBoost = 0,
  int offBoost = 0,
  double boost = 1,
  int? roulette,
}) {
  final off = _offStat(att, move) + statBoost + offBoost;
  final r = roulette ?? (offBoost > 0 ? math.max(att.roulette, 35) : att.roulette); // 다이맥스 룰렛은 최대 70 → 가운데쯤
  final ds = _defStat(def, move);
  final t = typeMult(move.type, def.types);
  final stab = att.types.contains(move.type) ? mzStab : 1.0;
  final ar = move.ar <= 0 ? 100.0 : move.ar;
  final dmg = mzDamageScale * (off + r) / ds * t * stab * (ar / 100) * boost;
  return MzStrike(
    move: move,
    off: off,
    roulette: r,
    defStat: ds,
    type: t,
    stab: stab,
    ar: ar,
    boost: boost,
    damage: dmg,
  );
}

/// 누가 먼저 치나
enum MzFirst { speed, us, them }

/// 계획 조건
class MzSetup {
  const MzSetup({
    required this.foes,
    this.foeOrder = const [0, 1, 2],
    this.turns = mzTurns,
    this.first = MzFirst.speed,
    this.highBalls = false,
  });

  /// 상대 3마리 (모자라도 된다)
  final List<MzFighter> foes;

  /// 상대가 치는 순서 (foes 의 칸 번호)
  final List<int> foeOrder;
  final int turns;
  final MzFirst first;

  /// 좋은 볼 노리기 — ★5 · ★6 태그를 자리에 두는 쪽을 조금 더 친다 (볼 룰렛은 자리의 등급이 높을수록 좋은 볼이 잘 나온다는 이야기)
  final bool highBalls;
}

/// 한 번의 공격 (우리 · 상대)
class MzHit {
  const MzHit({required this.attacker, required this.move, required this.damage, required this.left, this.gimmick});

  /// 친 쪽의 칸 번호 (우리 = 팀 칸, 상대 = foes 칸)
  final int attacker;
  final MzMove move;

  /// 맞은 쪽 칸마다 준 피해 (이미 기절한 칸은 0)
  final List<double> damage;

  /// 맞은 뒤 남은 HP 비율 0–1
  final List<double> left;

  /// 이번에 켠 기믹 (없으면 null)
  final MzGimmick? gimmick;
}

/// 한 턴
class MzTurn {
  const MzTurn({required this.turn, required this.usFirst, this.ours, this.theirs});
  final int turn;
  final bool usFirst;

  /// null = 칠 수 있는 태그가 없었다 (모두 피로 · 기절)
  final MzHit? ours;
  final MzHit? theirs;
}

/// 계획 하나
class MzPlan {
  const MzPlan({
    required this.team,
    required this.turns,
    required this.score,
    required this.foeLeft,
    required this.teamLeft,
    this.order = const [],
    this.gimmickTurn = const {},
  });
  final List<MzFighter> team;

  /// 턴마다 친 팀 칸 · 기믹을 켠 턴 (룰렛을 넣고 다시 짤 때 앞 턴을 그대로 두려고)
  final List<int> order;
  final Map<int, int> gimmickTurn;
  final List<MzTurn> turns;
  final double score;

  /// 끝난 뒤 상대 · 우리 남은 HP 비율
  final List<double> foeLeft, teamLeft;

  int get foesDown => foeLeft.where((l) => l <= 0).length;
  int get oursDown => teamLeft.where((l) => l <= 0).length;
}

/// 한 판을 [order](턴마다 칠 팀 칸, -1 = 쉼) · [gimmickTurn](팀 칸 → 기믹을 켤 턴) 대로 돌린다.
/// [roulette] = 턴(0부터) → 그 턴에 실제로 나온 룰렛 칸
MzPlan simulate(
  List<MzFighter> team,
  MzSetup s,
  List<int> order,
  Map<int, int> gimmickTurn, {
  Map<int, int> roulette = const {},
}) {
  final foes = s.foes;
  final foeHp = [for (final f in foes) f.hp.toDouble()];
  final ourHp = [for (final f in team) f.hp.toDouble()];
  final statBoost = List.filled(team.length, 0);
  final dynaLeft = List.filled(team.length, 0);
  final turns = <MzTurn>[];
  var foeCursor = 0;
  var dealt = 0.0;
  for (var t = 0; t < order.length; t++) {
    if (foeHp.every((h) => h <= 0)) break;
    final mine = order[t];
    // 상대 공격자: 순서대로 다음 살아 있는 상대
    int? foeIdx;
    for (var k = 0; k < s.foeOrder.length; k++) {
      final i = s.foeOrder[(foeCursor + k) % s.foeOrder.length];
      if (i < foes.length && foeHp[i] > 0) {
        foeIdx = i;
        foeCursor = (foeCursor + k + 1) % s.foeOrder.length;
        break;
      }
    }
    final usFirst = switch (s.first) {
      MzFirst.us => true,
      MzFirst.them => false,
      MzFirst.speed => mine < 0 || foeIdx == null || team[mine].spe >= foes[foeIdx].spe,
    };
    MzHit? ours, theirs;
    MzHit? doOurs() {
      if (mine < 0 || ourHp[mine] <= 0) return null;
      final f = team[mine];
      MzGimmick? used;
      var move = f.main;
      var boost = 1.0;
      if (gimmickTurn[mine] == t) {
        used = f.gimmick;
        switch (f.gimmick) {
          case MzGimmick.mega:
            statBoost[mine] = 15;
          case MzGimmick.dynamax:
            dynaLeft[mine] = 2;
          case MzGimmick.zMove:
            move = f.special ?? f.main;
            boost = 1.2;
          case MzGimmick.none || MzGimmick.other:
            used = null;
        }
      }
      var offBoost = 0;
      if (dynaLeft[mine] > 0) {
        move = f.special ?? f.main;
        offBoost = 100;
        dynaLeft[mine]--;
      }
      final dmg = <double>[];
      for (var i = 0; i < foes.length; i++) {
        if (foeHp[i] <= 0) {
          dmg.add(0);
          continue;
        }
        final d = strike(
          f,
          move,
          foes[i],
          statBoost: statBoost[mine],
          offBoost: offBoost,
          boost: boost,
          roulette: roulette[t],
        ).damage;
        final real = math.min(d, foeHp[i]);
        dealt += real / foes[i].hp;
        foeHp[i] -= real;
        dmg.add(real);
      }
      return MzHit(
        attacker: mine,
        move: move,
        damage: dmg,
        left: [for (var i = 0; i < foes.length; i++) math.max(0, foeHp[i]) / foes[i].hp],
        gimmick: used,
      );
    }

    MzHit? doTheirs() {
      if (foeIdx == null || foeHp[foeIdx] <= 0) return null;
      final f = foes[foeIdx];
      final move = f.main;
      final dmg = <double>[];
      for (var i = 0; i < team.length; i++) {
        if (ourHp[i] <= 0) {
          dmg.add(0);
          continue;
        }
        final d = strike(f, move, team[i]).damage * mzFoeScale;
        final real = math.min(d, ourHp[i]);
        ourHp[i] -= real;
        dmg.add(real);
      }
      return MzHit(
        attacker: foeIdx,
        move: move,
        damage: dmg,
        left: [for (var i = 0; i < team.length; i++) math.max(0, ourHp[i]) / team[i].hp],
      );
    }

    if (usFirst) {
      ours = doOurs();
      theirs = doTheirs();
    } else {
      theirs = doTheirs();
      ours = doOurs();
    }
    turns.add(MzTurn(turn: t + 1, usFirst: usFirst, ours: ours, theirs: theirs));
  }
  final foeLeft = [for (var i = 0; i < foes.length; i++) math.max(0.0, foeHp[i]) / foes[i].hp];
  final teamLeft = [for (var i = 0; i < team.length; i++) math.max(0.0, ourHp[i]) / team[i].hp];
  var score = dealt * 100 + foeLeft.where((l) => l <= 0).length * 50 - teamLeft.where((l) => l <= 0).length * 80;
  score += teamLeft.fold(0.0, (a, b) => a + b) * 5; // 같으면 덜 다친 쪽
  if (s.highBalls) {
    for (final (i, f) in team.indexed) {
      if (teamLeft[i] > 0) score += f.grade >= 6 ? 40 : (f.grade == 5 ? 25 : 0);
    }
  }
  return MzPlan(
    team: team,
    turns: turns,
    score: score,
    foeLeft: foeLeft,
    teamLeft: teamLeft,
    order: order,
    gimmickTurn: gimmickTurn,
  );
}

/// 피로 규칙을 지키는 순서 전부 (바로 앞 턴에 친 태그는 못 친다). 칠 태그가 없으면 -1(쉼)
List<List<int>> attackOrders(int teamSize, int turns) {
  final out = <List<int>>[];
  void go(List<int> acc) {
    if (acc.length == turns) {
      out.add(List.of(acc));
      return;
    }
    final last = acc.isEmpty ? -1 : acc.last;
    final options = [
      for (var i = 0; i < teamSize; i++)
        if (i != last) i,
    ];
    if (options.isEmpty) {
      go([...acc, -1]);
      return;
    }
    for (final i in options) {
      go([...acc, i]);
    }
  }

  go([]);
  return out;
}

/// 혼자 얼마나 잘 맞는지 (후보 줄이기용): 상대마다 주는 피해의 합
double soloScore(MzFighter f, List<MzFighter> foes) {
  var sum = 0.0;
  for (final foe in foes) {
    sum += math.min(1.2, strike(f, f.main, foe).damage / math.max(1, foe.hp));
  }
  return sum;
}

/// 가장 좋은 계획 [limit] 개 (팀이 서로 다른 것). [mine] = 고를 수 있는 태그 (배틀 수치가 있는 것).
/// [maxSame] = 한 팀에 같은 포켓몬(이름이 같은 태그 · 같은 태그 여러 장) 최대 몇 마리 — 1 이면 셋 다 다른 포켓몬
List<MzPlan> bestPlans(List<MzFighter> mine, MzSetup s, {int candidates = 14, int limit = 5, int maxSame = 1}) {
  if (mine.isEmpty || s.foes.isEmpty) return const [];
  final ranked = [...mine]..sort((a, b) => soloScore(b, s.foes).compareTo(soloScore(a, s.foes)));
  final pool = ranked.take(candidates).toList();
  final plans = <MzPlan>[];
  final seen = <String>{};
  void tryTeam(List<MzFighter> team) {
    final key = ([for (final f in team) f.id]..sort()).join('|');
    if (!seen.add(key)) return;
    if (bestForTeam(team, s) case final p?) plans.add(p);
  }

  bool fits(List<MzFighter> team) {
    final counts = <String, int>{};
    for (final f in team) {
      if ((counts[f.kind] = (counts[f.kind] ?? 0) + 1) > maxSame) return false;
    }
    return true;
  }

  if (pool.length < 3 && maxSame <= 1) {
    tryTeam(pool);
  } else {
    // 같은 칸을 여러 번 고를 수 있게 (a ≤ b ≤ c) — 같은 포켓몬 수는 [fits] 가 막는다
    for (var a = 0; a < pool.length; a++) {
      for (var b = a; b < pool.length; b++) {
        for (var c = b; c < pool.length; c++) {
          final team = [pool[a], pool[b], pool[c]];
          if (fits(team)) tryTeam(team);
        }
      }
    }
    if (plans.isEmpty) tryTeam(pool.take(3).toList());
  }
  plans.sort((a, b) => b.score.compareTo(a.score));
  return plans.take(limit).toList();
}

/// 팀 하나로 가장 좋은 계획 — 순서(피로 규칙) · 기믹 켤 턴을 다 해 본다.
/// 판 중에 룰렛을 넣으면: [fixed] = 이미 친 턴들의 순서, [fixedGimmick] = 그 턴들에 기믹을 켠 팀 칸 (턴 → 칸),
/// [roulette] = 턴 → 나온 룰렛 칸. 앞 턴은 그대로 두고 남은 턴만 다시 고른다
MzPlan? bestForTeam(
  List<MzFighter> team,
  MzSetup s, {
  List<int> fixed = const [],
  Map<int, int> fixedGimmick = const {},
  Map<int, int> roulette = const {},
}) {
  MzPlan? best;
  for (final order in attackOrders(team.length, s.turns)) {
    if (fixed.indexed.any((e) => order[e.$1] != e.$2)) continue;
    // 기믹이 있는 칸마다 켤 턴 (그 칸이 치는 턴 중 하나, 또는 안 씀) — 종류마다 한 판 한 번
    final gimmicky = [
      for (var i = 0; i < team.length; i++)
        if (team[i].gimmick != MzGimmick.none && team[i].gimmick != MzGimmick.other) i,
    ];
    final choices = <Map<int, int>>[{}];
    for (final i in gimmicky) {
      final mineTurns = [
        for (var t = 0; t < order.length; t++)
          if (order[t] == i) t,
      ];
      final next = <Map<int, int>>[];
      for (final c in choices) {
        next.add(c);
        for (final t in mineTurns) {
          final kindUsed = c.entries.any((e) => team[e.key].gimmick == team[i].gimmick);
          if (!kindUsed) next.add({...c, i: t});
        }
      }
      choices
        ..clear()
        ..addAll(next);
    }
    for (final g in choices) {
      // 이미 친 턴의 기믹은 실제 판과 같아야 한다
      var same = true;
      for (var t = 0; t < fixed.length && same; t++) {
        final used = g.entries.where((e) => e.value == t).map((e) => e.key).firstOrNull;
        same = used == fixedGimmick[t];
      }
      if (!same) continue;
      final p = simulate(team, s, order, g, roulette: roulette);
      if (best == null || p.score > best.score) best = p;
    }
  }
  return best;
}

/// 서포트 포켓몬 하나 (티켓)
class MzSupport {
  const MzSupport({required this.id, required this.type});
  final String id;

  /// 기술 타입
  final String type;
}

/// 서포트 추천 순서 — 상대 3마리에게 주는 타입 배율의 합이 큰 쪽부터 (같으면 원래 순서)
List<(MzSupport, double)> rankSupports(List<MzSupport> supports, List<MzFighter> foes) {
  final scored = [
    for (final (i, s) in supports.indexed) (s, foes.fold(0.0, (a, f) => a + typeMult(s.type, f.types)), i),
  ];
  scored.sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3));
  return [for (final x in scored) (x.$1, x.$2)];
}
