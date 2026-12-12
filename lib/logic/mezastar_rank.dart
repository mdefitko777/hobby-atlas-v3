// 메자스타 순위 (순수 Dart — 위젯 · 데이터 파일 없음). 화면은 lib/screens/r_rank_screen.dart.
//
// 네 가지를 센다. 한 방의 피해와 판 계획은 배틀 추천과 같은 엔진(mezastar_battle.dart)을 쓴다 — 두 화면의 숫자가 다르지 않게.
//   · 공격: 태그마다 가장 센 한 방 ([bestBlow]) — 룰렛은 고른 칸, 그 칸이 없는 태그는 그보다 작은 칸 중 가장 큰 것.
//   · 방어: 그 상대와 3턴을 가장 잘 싸웠을 때 남는 HP ([wallRank]) — 태그 전부로, 또는 내 태그로.
//     전에는 센 3장의 평균 피해로 「n번」을 셌는데, 한 판에 한 번뿐인 다이맥스가 두 번 들어가고 서포트 +10 이 빠져
//     3턴에 이기는 상대도 3.1번이라고 나왔다 (주인 2026-12-13).
//   · 내 태그로: 상대 하나와 3턴 싸운 계획 ([soloPlans]) — 배틀 추천에서 그 상대를 고른 것과 같은 목록이다 (주인 2026-12-13:
//     목표를 열면 배틀 추천과 같은 조합이 나와야 한다). 그래서 조건([MzRules])도 배틀 추천에 남긴 것을 쓴다.
//     「가장 센 것 ×2 + 다음 ×1」 로 세면 Z기술을 두 번 쓰게 된다 (2026-12-13).
//   · 뽑기 추천: 없는 태그 하나를 더하면 ★5 · ★6 상대를 몇 마리 더 이기나 ([pullRank]).

import 'mezastar_battle.dart';

/// 룰렛 고르기: 태그마다 가운데(계획과 같은 값) · 가장 작은 칸 · 가장 큰 칸. 그 밖의 수 = 그 칸
const mzRollMid = 0, mzRollMin = -1, mzRollMax = 999;

/// 화면에서 고를 수 있는 칸 (60 은 메가진화 · 다이맥스, 25 · 70 은 다이맥스만 나온다)
const mzRolls = [mzRollMin, ...mzDynaSeen, mzRollMax];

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
    MzGimmick.mega => blow(
      strike(a.evolved, a.main, d, roulette: rollOn(a.evolved.wheelValues, roll, mid: a.evolved.roulette)),
      MzGimmick.mega,
    ),
    MzGimmick.dynamax => blow(
      strike(
        a,
        move,
        d,
        offBoost: mzDynaStat,
        // 칸을 하나 골랐으면 나온 적 있는 칸에서, 최소 · 최대는 버튼을 다 눌렀을 때의 세 칸에서
        roulette: roll == mzRollMin ? mzDynaWheel.first : rollOn(mzDynaSeen, roll, mid: mzDynaWheel[1]),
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

/// 배틀 추천 화면에 남긴 조건 — 누가 먼저 치나 · 같은 포켓몬 · 가진 장 수 · 맞춘 배율
class MzRules {
  const MzRules({this.first = MzFirst.speed, this.limit = const MzLimit(strict: true), this.scale = 1});
  final MzFirst first;
  final MzLimit limit;
  final double scale;

  MzSetup against(MzFighter foe) => MzSetup(foes: [foe], foeOrder: const [0], first: first, scale: scale);
}

/// 내 태그로 상대 하나와 싸우는 계획 [limit] 개, 좋은 것부터 — 배틀 추천과 같은 계산
List<MzPlan> soloPlans(List<MzFighter> own, MzFighter foe, {MzRules rules = const MzRules(), int limit = 5}) =>
    bestPlans(own, rules.against(foe), limit: limit, same: rules.limit);

/// 그중 가장 좋은 것. 낼 태그가 없으면 null
MzPlan? soloPlan(List<MzFighter> own, MzFighter foe, {MzRules rules = const MzRules()}) =>
    soloPlans(own, foe, rules: rules, limit: 1).firstOrNull;

/// 내 태그에 없는 태그 [plus] 를 더한 가장 좋은 계획
MzPlan? plusPlan(List<MzFighter> own, MzFighter foe, MzFighter plus, {MzRules rules = const MzRules()}) =>
    _plus(_bestOwn(own, foe), foe, plus, rules);

/// [own] 에서 [d] 를 세게 치는 4장 (같은 포켓몬은 하나만) — 더할 태그를 하나씩 다 해 볼 때 쓴다
List<MzFighter> _bestOwn(List<MzFighter> own, MzFighter d) {
  final score = {
    for (final f in own) f: soloScore(f, [d]),
  };
  final seen = <String>{};
  return [
    for (final f in [...own]..sort((a, b) => score[b]!.compareTo(score[a]!)))
      if (seen.add(f.kind)) f,
  ].take(4).toList();
}

MzPlan? _plus(List<MzFighter> best, MzFighter foe, MzFighter plus, MzRules rules) {
  final setup = rules.against(foe);
  final pool = [
    for (final f in best)
      if (fitsSame([plus, f], rules.limit)) f,
  ].take(3).toList();
  MzPlan? top;
  void go(List<MzFighter> team) {
    final p = bestForTeam(team, setup);
    if (p != null && (top == null || p.score > top!.score)) top = p;
  }

  // 2장 가진 태그는 두 번 낼 수 있다 (배틀 추천과 같은 규칙)
  for (var i = 0; i < pool.length; i++) {
    for (var j = i; j < pool.length; j++) {
      if (fitsSame([plus, pool[i], pool[j]], rules.limit)) go([plus, pool[i], pool[j]]);
    }
  }
  if (top == null) go([plus, ...pool.take(1)]);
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

/// 상대마다 지금 계획과, [others](없는 태그) 중 하나를 더하면 나아지는 것.
/// 순서: 이기는 것 → 지금 내 태그로 잡을 수 있는 것(깃발) → 낮은 등급 · HP 가 적게 남는 것.
/// 그것을 먼저 두는 까닭: 잡을 수 없는 ★6 을 권해 봐야 쓸 수 없다 (주인 2026-12-13). 이미 이기는 상대에는 더 권하지 않는다
List<MzGoalPlan> goalPlans(
  List<MzFighter> foes,
  List<MzFighter> own,
  List<MzFighter> others, {
  MzRules rules = const MzRules(),
}) {
  final ready = <String, bool>{};
  bool canBeat(MzFighter f) => ready[f.id] ??= (soloPlan(own, f, rules: rules)?.winTurn ?? 0) > 0;
  return [
    for (final d in foes)
      () {
        final now = soloPlan(own, d, rules: rules);
        if ((now?.winTurn ?? 0) > 0) return MzGoalPlan(d, now, const []);
        final left = now?.topHp ?? d.hp.toDouble();
        final best = _bestOwn(own, d);
        final more = [
          for (final c in others)
            if (c.id != d.id)
              if (_plus(best, d, c, rules) case final p? when p.winTurn > 0 || p.topHp < left)
                MzExtra(c, p, ready: canBeat(c)),
        ];
        more.sort((a, b) {
          if (a.wins != b.wins) return a.wins ? -1 : 1;
          if (a.ready != b.ready) return a.ready ? -1 : 1;
          final by = a.wins ? _star(a.tag).compareTo(_star(b.tag)) : a.plan.topHp.compareTo(b.plan.topHp);
          return by != 0 ? by : b.plan.score.compareTo(a.plan.score);
        });
        return MzGoalPlan(d, now, more);
      }(),
  ];
}

/// 방어 순위 — [own] 으로 가장 잘 싸워도 HP 가 많이 남는 상대부터. 이기는 상대는 늦게 이기는 쪽 · HP 에 견준 총피해가 작은 쪽이 위.
/// [self] = 상대와 같은 태그도 낸다 (배틀 추천과 같이 쓰는 설정, r_battle_rules.dart)
List<MzGoalPlan> wallRank(
  List<MzFighter> foes,
  List<MzFighter> own, {
  MzRules rules = const MzRules(),
  bool self = false,
}) =>
    [
      for (final d in foes)
        MzGoalPlan(
          d,
          // 후보 수는 배틀 추천과 같은 처음 값 — 6장만 보면 1~2 다른 상대가 있었다 (2026-12-13)
          bestPlans(
            self
                ? own
                : [
                    for (final a in own)
                      if (a.id != d.id) a,
                  ],
            rules.against(d),
            limit: 1,
            same: rules.limit,
          ).firstOrNull,
          const [],
        ),
    ]..sort((a, b) {
      final n = b.left.compareTo(a.left);
      if (n != 0) return n;
      final w = (b.now?.winTurn ?? 0).compareTo(a.now?.winTurn ?? 0);
      return w != 0 ? w : ((a.now?.total ?? 0) / a.foe.hp).compareTo((b.now?.total ?? 0) / b.foe.hp);
    });

/// 아직 못 이기지만 남는 HP 가 [from] → [to] 로 크게 줄어드는 상대
class MzCut {
  const MzCut(this.foe, this.from, this.to);
  final MzFighter foe;
  final double from;
  final double to;
  double get cut => from - to;
}

/// 뽑기 추천 한 줄 — [beats] = 이 태그가 있으면 새로 이기는 상대, [cuts] = 못 이겨도 많이 깎는 상대 (많이 깎는 것부터)
class MzPull {
  const MzPull(this.tag, this.beats, {required this.ready, this.cuts = const []});
  final MzFighter tag;
  final List<MzFighter> beats;
  final List<MzCut> cuts;
  final bool ready;

  double get cutSum => cuts.fold(0, (n, c) => n + c.cut);
}

/// 남는 HP 가 이만큼(비율) 넘게 줄어야 「많이 깎는다」 — 57 → 33 이 42%
const mzBigCut = 1 / 3;

/// 뽑기 추천 — [foes] 가운데 지금 못 이기는 상대를 많이 이기게 해 주는 태그부터 (같으면 낮은 등급부터).
/// 그 뒤에 혼자서는 못 이기게 해도 남는 HP 를 크게 깎는 태그 — 깎는 양을 다 더한 순서 (2026-12-13 주인: 57 → 29 도 뽑을 만하다)
List<MzPull> pullRank(
  List<MzFighter> foes,
  List<MzFighter> own,
  List<MzFighter> others, {
  MzRules rules = const MzRules(),
}) {
  final hard = <(MzFighter, List<MzFighter>, double)>[];
  final ready = <String, bool>{};
  for (final d in foes) {
    final now = soloPlan(own, d, rules: rules);
    final wins = (now?.winTurn ?? 0) > 0;
    ready[d.id] = wins;
    if (!wins) hard.add((d, _bestOwn(own, d), now?.topHp ?? d.hp.toDouble()));
  }
  final out = <MzPull>[];
  for (final c in others) {
    final beats = <MzFighter>[], cuts = <MzCut>[];
    for (final (d, best, left) in hard) {
      if (d.id == c.id) continue;
      final p = _plus(best, d, c, rules);
      if (p == null) continue;
      if (p.winTurn > 0) {
        beats.add(d);
      } else if (left - p.topHp >= left * mzBigCut) {
        cuts.add(MzCut(d, left, p.topHp));
      }
    }
    if (beats.isEmpty && cuts.isEmpty) continue;
    cuts.sort((a, b) => b.cut.compareTo(a.cut));
    out.add(
      MzPull(
        c,
        beats,
        cuts: cuts,
        ready: ready[c.id] ??= (soloPlan(own, c, rules: rules)?.winTurn ?? 0) > 0,
      ),
    );
  }
  return out..sort((a, b) {
    final n = b.beats.length.compareTo(a.beats.length);
    if (n != 0) return n;
    final m = a.beats.isEmpty ? b.cutSum.compareTo(a.cutSum) : 0;
    return m != 0 ? m : _star(a.tag).compareTo(_star(b.tag));
  });
}

/// 배틀 추천 화면에 적어 둔 실제 결과([raw] = UserStore.mzBattle['calib'], [계산, 실제, 둘이서?])로 맞춘 배율
double calibOf(Object? raw) => calibScale([
  if (raw is List)
    for (final r in raw)
      if (r is List && r.length >= 2 && r[0] is num && r[1] is num && !(r.length > 2 && r[2] == 1))
        ((r[0] as num).toDouble(), (r[1] as num).toDouble()),
]);
