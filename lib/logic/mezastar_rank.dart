// 메자스타 순위 (순수 Dart — 위젯 · 데이터 파일 없음). 화면은 lib/screens/r_rank_screen.dart.
//
// 네 가지를 센다. 한 방의 피해와 판 계획은 배틀 추천과 같은 엔진(mezastar_battle.dart)을 쓴다 — 두 화면의 숫자가 다르지 않게.
//   · 공격: 태그마다 가장 센 한 방 ([bestBlow]) — 룰렛은 고른 칸, 그 칸이 없는 태그는 그보다 작은 칸 중 가장 큰 것.
//   · 방어: 그 상대를 가장 아프게 때리는 3장으로 평균 몇 번 쳐야 쓰러지나 ([wallRank]).
//     전에는 타입 18개 평균이었는데 「단단하다」만 알고 무엇으로 잡을지는 몰랐다 (주인 2026-12-13).
//   · 내 태그로: 상대 하나와 3턴 싸운 계획 ([soloPlan]) — 피로 · 기믹 한 판 한 번 · 상대 반격까지.
//     「가장 센 것 ×2 + 다음 ×1」 로 세면 Z기술을 두 번 쓰게 된다 (2026-12-13).
//   · 뽑기 추천: 없는 태그 하나를 더하면 ★5 · ★6 상대를 몇 마리 더 이기나 ([pullRank]).
import 'dart:math' as math;

import 'mezastar_battle.dart';

/// 룰렛 고르기: 태그마다 가운데(계획과 같은 값) · 가장 작은 칸 · 가장 큰 칸. 그 밖의 수 = 그 칸
const mzRollMid = 0, mzRollMin = -1, mzRollMax = 999;

/// 화면에서 고를 수 있는 칸 (25 · 60 · 70 은 다이맥스만 나온다)
const mzRolls = [mzRollMin, ...mzDynaWheel, mzRollMax];

const mzGimmicks = {MzGimmick.mega, MzGimmick.dynamax, MzGimmick.zMove, MzGimmick.tag};

/// [wheel](작은 → 큰)에서 [roll] 에 맞는 칸 — 없는 칸을 고르면 그보다 작은 칸 중 가장 큰 것, 그것도 없으면 가장 작은 칸
int rollOn(List<int> wheel, int roll, {required int mid}) => switch (roll) {
  mzRollMid => mid,
  mzRollMin => wheel.first,
  mzRollMax => wheel.last,
  _ => wheel.lastWhere((v) => v <= roll, orElse: () => wheel.first),
};

/// 태그 하나의 한 방
class MzBlow {
  const MzBlow({required this.by, required this.strike, required this.gimmick, this.scale = 1});
  final MzFighter by;
  final MzStrike strike;

  /// 켠 기믹 (없으면 none)
  final MzGimmick gimmick;

  /// 적어 둔 실제 결과로 맞춘 배율 (배틀 추천과 같은 값)
  final double scale;

  double get damage => strike.damage * scale;
}

/// [a] 가 [d] 를 가장 세게 치는 한 방 — 보통 기술과 [on] 에 든 기믹을 켠 공격 가운데 큰 쪽
MzBlow bestBlow(MzFighter a, MzFighter d, {int roll = mzRollMid, Set<MzGimmick> on = mzGimmicks, double scale = 1}) {
  final wheel = a.wheelValues;
  final r = rollOn(wheel, roll, mid: a.roulette);
  MzBlow blow(MzStrike s, [MzGimmick g = MzGimmick.none]) => MzBlow(by: a, strike: s, gimmick: g, scale: scale);
  final plain = blow(strike(a, a.main, d, roulette: r));
  if (!on.contains(a.gimmick)) return plain;
  final move = a.special ?? a.main;
  final boosted = switch (a.gimmick) {
    MzGimmick.mega => blow(strike(a, a.main, d, statBoost: 15, roulette: r), MzGimmick.mega),
    MzGimmick.dynamax => blow(
      strike(
        a,
        move,
        d,
        offBoost: mzDynaStat,
        roulette: rollOn(mzDynaWheel, roll, mid: math.max(a.roulette, 35)),
      ),
      MzGimmick.dynamax,
    ),
    MzGimmick.zMove => blow(
      strike(
        a,
        move,
        d,
        // Z기술은 공격 룰렛이 없다 → 고른 칸과 상관없이 +60, 최소 · 최대만 50 · 70
        offBoost: switch (roll) {
          mzRollMin => mzZPowerLow,
          mzRollMax => mzZPowerHigh,
          _ => mzZPower,
        },
        roulette: 0,
      ),
      MzGimmick.zMove,
    ),
    MzGimmick.tag => blow(tagStrike(a, d), MzGimmick.tag), // 룰렛이 없다 → 고른 칸과 상관없다
    MzGimmick.none || MzGimmick.other => plain,
  };
  return boosted.damage > plain.damage ? boosted : plain;
}

/// 공격 순위 — [pool] 을 [d] 에게 주는 피해가 큰 순서로
List<MzBlow> blowRank(
  List<MzFighter> pool,
  MzFighter d, {
  int roll = mzRollMid,
  Set<MzGimmick> on = mzGimmicks,
  double scale = 1,
}) =>
    [for (final a in pool) bestBlow(a, d, roll: roll, on: on, scale: scale)]
      ..sort((a, b) => b.damage.compareTo(a.damage));

/// 포켓몬을 안 고르고 타입만(또는 아무것도) 고른 상대 — [pool] 의 ★5 · ★6 가운데 값의 HP · 방어
MzFighter plainFoe(List<MzFighter> pool, List<String> types) {
  final hi = [
    for (final f in pool)
      if (f.grade >= 5) f,
  ];
  final from = hi.isEmpty ? pool : hi;
  int mid(int Function(MzFighter) of, int none) {
    final v = [for (final f in from) of(f)]..sort();
    return v.isEmpty ? none : v[v.length ~/ 2];
  }

  return MzFighter(
    id: '',
    types: types,
    hp: mid((f) => f.hp, 150),
    atk: 0,
    def: mid((f) => f.def, 95),
    spa: 0,
    spd: mid((f) => f.spd, 95),
    spe: 0,
    energy: 0,
    moves: const [MzMove(name: '', type: '')],
  );
}

/// 방어 순위 한 줄 — [top] = 가장 아프게 때리는 3장
class MzWall {
  const MzWall(this.foe, this.top);
  final MzFighter foe;
  final List<MzBlow> top;

  double get average => top.isEmpty ? 0 : top.fold(0.0, (a, b) => a + b.damage) / top.length;

  /// 그 3장으로 평균 몇 번 쳐야 쓰러지나
  double get times => average <= 0 ? double.infinity : foe.hp / average;
}

/// 방어 순위 — 여러 번 쳐야 쓰러지는 상대부터. 자기 자신은 때리는 쪽에서 뺀다
List<MzWall> wallRank(List<MzFighter> foes, List<MzFighter> attackers, {double scale = 1}) => [
  for (final d in foes)
    MzWall(
      d,
      blowRank(
        [
          for (final a in attackers)
            if (a.id != d.id) a,
        ],
        d,
        scale: scale,
      ).take(3).toList(),
    ),
]..sort((a, b) => b.times.compareTo(a.times));

/// [own] 에서 [d] 를 세게 치는 것 [n] 장 (같은 포켓몬은 센 것 하나만 — 한 팀에 둘을 넣지 않는다)
List<MzFighter> _bestOwn(List<MzFighter> own, MzFighter d, int n) {
  final seen = <String>{};
  return [
    for (final b in blowRank(own, d))
      if (seen.add(b.by.kind)) b.by,
  ].take(n).toList();
}

/// 내 태그(+ 없는 태그 [plus])로 상대 하나와 싸우는 가장 좋은 계획. 낼 태그가 없으면 null
MzPlan? soloPlan(List<MzFighter> own, MzFighter foe, {MzFighter? plus, double scale = 1}) =>
    _solo(_bestOwn(own, foe, 5), foe, plus: plus, scale: scale);

MzPlan? _solo(List<MzFighter> best, MzFighter foe, {MzFighter? plus, double scale = 1}) {
  final pool = [
    for (final f in best)
      if (f.kind != plus?.kind) f,
  ].take(plus == null ? 4 : 3).toList();
  final room = math.min(pool.length, plus == null ? 3 : 2);
  final setup = MzSetup(foes: [foe], foeOrder: const [0], scale: scale);
  MzPlan? top;
  void go(int from, List<MzFighter> acc) {
    if (acc.length == room) {
      final p = bestForTeam([?plus, ...acc], setup);
      if (p != null && (top == null || p.score > top!.score)) top = p;
      return;
    }
    for (var i = from; i < pool.length; i++) {
      go(i + 1, [...acc, pool[i]]);
    }
  }

  go(0, const []);
  return top;
}

/// 없는 태그 하나를 더한 계획
class MzExtra {
  const MzExtra(this.tag, this.plan, {required this.ready});
  final MzFighter tag;
  final MzPlan plan;

  /// 그 태그를 지금 내 태그로 이길 수 있나 (바로 잡으러 갈 수 있다)
  final bool ready;
  bool get wins => plan.winTurn > 0;
}

/// 목표 하나 — 지금 계획([now]) + 더하면 좋은 태그들([more])
class MzGoalPlan {
  const MzGoalPlan(this.foe, this.now, this.more);
  final MzFighter foe;
  final MzPlan? now;
  final List<MzExtra> more;

  bool get wins => (now?.winTurn ?? 0) > 0;

  /// 남는 HP (이기면 0)
  double get left => now?.topHp ?? foe.hp.toDouble();
}

/// 별 순서로 쓰는 값 — 등급을 모르는 태그는 맨 뒤
int _star(MzFighter f) => f.grade == 0 ? 9 : f.grade;

/// 상대마다 지금 계획과, [others](없는 태그) 중 하나를 더하면 나아지는 것 — 이기는 것 먼저(낮은 등급부터), 그다음 HP 가 적게 남는 순.
/// 이미 이기는 상대에는 더 권하지 않는다
List<MzGoalPlan> goalPlans(List<MzFighter> foes, List<MzFighter> own, List<MzFighter> others, {double scale = 1}) {
  final ready = <String, bool>{};
  bool canBeat(MzFighter f) => ready[f.id] ??= (soloPlan(own, f, scale: scale)?.winTurn ?? 0) > 0;
  return [
    for (final d in foes)
      () {
        final best = _bestOwn(own, d, 5);
        final now = _solo(best, d, scale: scale);
        if ((now?.winTurn ?? 0) > 0) return MzGoalPlan(d, now, const []);
        final left = now?.topHp ?? d.hp.toDouble();
        final more = [
          for (final c in others)
            if (c.id != d.id)
              if (_solo(best, d, plus: c, scale: scale) case final p? when p.winTurn > 0 || p.topHp < left - 0.5)
                MzExtra(c, p, ready: canBeat(c)),
        ];
        more.sort((a, b) {
          if (a.wins != b.wins) return a.wins ? -1 : 1;
          final by = a.wins ? _star(a.tag).compareTo(_star(b.tag)) : a.plan.topHp.compareTo(b.plan.topHp);
          return by != 0 ? by : b.plan.score.compareTo(a.plan.score);
        });
        return MzGoalPlan(d, now, more);
      }(),
  ];
}

/// 뽑기 추천 한 줄 — [beats] = 이 태그가 있으면 새로 이기는 상대
class MzPull {
  const MzPull(this.tag, this.beats, {required this.ready});
  final MzFighter tag;
  final List<MzFighter> beats;
  final bool ready;
}

/// 뽑기 추천 — [foes] 가운데 지금 못 이기는 상대를 많이 이기게 해 주는 태그부터 (같으면 낮은 등급부터)
List<MzPull> pullRank(List<MzFighter> foes, List<MzFighter> own, List<MzFighter> others, {double scale = 1}) {
  final hard = <(MzFighter, List<MzFighter>)>[];
  final ready = <String, bool>{};
  for (final d in foes) {
    final best = _bestOwn(own, d, 5);
    final wins = (_solo(best, d, scale: scale)?.winTurn ?? 0) > 0;
    ready[d.id] = wins;
    if (!wins) hard.add((d, best));
  }
  final out = <MzPull>[];
  for (final c in others) {
    final beats = [
      for (final (d, best) in hard)
        if (d.id != c.id && (_solo(best, d, plus: c, scale: scale)?.winTurn ?? 0) > 0) d,
    ];
    if (beats.isEmpty) continue;
    out.add(MzPull(c, beats, ready: ready[c.id] ??= (soloPlan(own, c, scale: scale)?.winTurn ?? 0) > 0));
  }
  return out..sort((a, b) {
    final n = b.beats.length.compareTo(a.beats.length);
    return n != 0 ? n : _star(a.tag).compareTo(_star(b.tag));
  });
}

/// 배틀 추천 화면에 적어 둔 실제 결과([raw] = UserStore.mzBattle['calib'], [계산, 실제, 둘이서?])로 맞춘 배율
double calibOf(Object? raw) => calibScale([
  if (raw is List)
    for (final r in raw)
      if (r is List && r.length >= 2 && r[0] is num && r[1] is num && !(r.length > 2 && r[2] == 1))
        ((r[0] as num).toDouble(), (r[1] as num).toDouble()),
]);
