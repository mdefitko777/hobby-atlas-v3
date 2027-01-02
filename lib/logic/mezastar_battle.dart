// 메자스타 배틀 추천 (순수 Dart — 위젯 · 데이터 파일 없음). 화면은 lib/screens/r_battle_screen.dart.
//
// 무엇을 하나: 태그 3장 + 턴마다 누가 칠지 + 기믹(메가 · 다이맥스 · Z기술)을 언제 쓸지를 다 해 보고,
// 가장 빨리 이기고(가장 높은 등급 · 보스를 쓰러뜨림) 그중 총피해가 큰 계획을 고른다. 숫자는 추정 — 화면에 「비공식」.
// 총피해는 남은 HP 로 자르지 않는다 — 5 만 남았어도 더 세게 치는 태그를 고른다 (주인 2026-12-13).
//
// 규칙 (주인 2026-12-11 · 12-12 + 일본 · 한국 플레이어 실측):
//   · 턴마다 우리 3마리 중 1마리가 친다 — 기술은 상대를 모두 같은 식으로 친다 (상대도 같다).
//   · 친 태그는 다음 턴 피로 → 못 친다. 그다음 턴엔 다시 칠 수 있다 (A → B → A).
//   · HP 가 0 이 되면 기절 — 우리 쪽도 기절한다. 기절한 태그는 더 못 친다.
//   · 3 대 3: 가장 높은 등급 상대가 쓰러지면 판이 끝난다. 보스: 보스가 쓰러지면 끝.
//   · 둘이서 (우리 6마리 vs 보스): 턴마다 두 사람이 한 번씩 친다, 서포트 없음, 보스 HP 는 [mzDuoBossHp] 배 (추정).
//     공격 룰렛은 두 사람 중 높은 쪽이 둘 다에 걸린다 (공식 「스페셜 태그 배틀」). 같이 하는 사람은 기믹을 처음 치는 턴에 켠다고 본다.
//   · 서포트: 공격마다 성공 1/3 → (쓰러뜨릴 때마다) 2/4 · 3/5, 실패 = 공격 +10. 성공 피해는 몰라 계획엔 +10 만.
//   · 상대는 정해 준 순서대로 한 마리씩 친다 (기절한 상대는 건너뛴다). 누가 먼저 치는지는 고를 수 있다.
//   · 한 판 3턴.
//   · 빗나가면 피해 0, 급소에 맞으면 ×2 ([mzCrit]). 둘 다 운이라 계획에는 넣지 않고, 판 중에 일어난 턴에만 적는다.
//     끝낼 공격이 빗나갔을 때 남은 턴에 누가 치나 = [MzPlan.spare] (주인 2026-12-13).
//   · HP 와 피해는 정수로 센다 — 화면에 보이는 피해를 빼면 화면에 보이는 남은 HP 가 되게 (주인 2026-12-13).
//   · 기믹은 한 판에 종류마다 한 번: 메가 = 그 뒤로 메가 모습의 능력치 · 타입 · 룰렛([MzFighter.evolved]),
//     다이맥스 = 다음 두 번 공격 +20 · 룰렛 20/35/70 · 다이 기술,
//     Z기술 = 그 한 번 공격 +60 (Z파워, 최대 +70) 대신 공격 룰렛 · 서포트 없음.
//     주인이 준 표의 「다이맥스 공격 약 +100」 은 능력치 +20 쯤에 룰렛 70 을 더한 최대값이고(eda333.com 2022-02-23 · 134 → 230),
//     「Z기술 약 ×1.2」 는 (161 + 60) ÷ (161 + 20) 과 맞는다 → 전에는 +100 에 룰렛을 또 더해 두 번 셌다 (2026-12-12 고침).
//     태그 기술 = 한 카드에 두 마리. 처음 치는 한 번만 둘이 이어서 친다 — 그때는 공격 룰렛 · 서포트가 없다
//     (ameblo.jp/mutant-turtles entry-12776261145 · leo8blog.com/mezastar-playing). 그 뒤로는 주인공 기술만, 룰렛도 다시 돈다.
//     짝의 능력치는 카드에 없다 → 카드에 적힌 능력치로 친다고 본다. 버튼을 잘 맞춘 만큼 세지는 값도 몰라 넣지 않는다 (2026-12-13).
//     다이 · Z 기술의 위력은 어디에도 없다 → 바탕 기술(move)의 위력을 쓴다. 본편도 바탕 기술로 정한다 ([fighterOf]).
// 피해 = K × 위력/100 × (공격 + 룰렛) ÷ 방어 × 타입 배율 × 같은 타입 1.2 — 타입 배율은 일본 실측 1.6 · 0.65 · 0.4,
// K 는 한국 실측과 견준 어림 ([mzDamageScale]). 판 기록(실제로 깎인 HP)이 쌓이면 [calibScale] 로 맞춘다.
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
  const MzMove({
    required this.name,
    required this.type,
    this.category = '',
    this.ar = 100,
    this.guess = false,
    this.gimmick = false,
  });
  final String name;
  final String type;

  /// Physical · Special · ''
  final String category;

  /// 위력 (100 = 보통) · 자료가 없어 100 으로 본 것인가
  final double ar;
  final bool guess;
  final bool gimmick;
}

/// 기믹 종류 (데이터의 gimmick 글자 → 엔진이 다루는 것)
enum MzGimmick { none, mega, dynamax, zMove, tag, other }

MzGimmick gimmickOf(String s) => switch (s) {
  'Mega Evolution' => MzGimmick.mega,
  'Dynamax' || 'Gigantamax' => MzGimmick.dynamax,
  'Z-Move' || 'Z-Move Signature' => MzGimmick.zMove,
  'Tag Move' => MzGimmick.tag,
  '' => MzGimmick.none,
  _ => MzGimmick.other,
};

/// 메가진화한 뒤의 모습 — 포켓몬마다 오르는 능력치가 다르다 (피죤투 특공 +57, 거북왕 +50, 가디안 +41).
/// 전에는 모두 +15 로 봤다. 데이터(mezastar-intl.json 의 mega)는 본편 능력치 식으로 구한 값이고,
/// 기계에서 본 메가진화 뒤 에너지와 맞는다 (shootdoy.github.io, 2026-12-13)
class MzMega {
  const MzMega({
    required this.types,
    required this.atk,
    required this.def,
    required this.spa,
    required this.spd,
    required this.spe,
    this.wheel = const [],
  });
  final List<String> types;
  final int atk, def, spa, spd, spe;

  /// 메가진화 뒤 룰렛 — 모르면 빈 목록 (원래 룰렛으로 본다)
  final List<int> wheel;
}

/// 메가 모습을 모르는 태그의 능력치마다 오르는 값 — 아는 22장의 평균 (2026-12-13)
const mzMegaGuess = 20;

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
    this.mega,
    this.before,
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

  /// 메가진화하면 어떻게 되나 (메가 태그만)
  final MzMega? mega;

  /// 메가진화한 모습이면 그 전 모습 — 계산식에 오른 몫을 나눠 적는 데 쓴다
  final MzFighter? before;

  /// 메가진화한 모습 (HP 는 그대로)
  MzFighter get evolved {
    if (gimmick != MzGimmick.mega || before != null) return this;
    final m =
        mega ??
        MzMega(
          types: types,
          atk: atk + mzMegaGuess,
          def: def + mzMegaGuess,
          spa: spa + mzMegaGuess,
          spd: spd + mzMegaGuess,
          spe: spe + mzMegaGuess,
        );
    return MzFighter(
      id: id,
      species: species,
      types: m.types,
      hp: hp,
      atk: m.atk,
      def: m.def,
      spa: m.spa,
      spd: m.spd,
      spe: m.spe,
      energy: energy + ((m.atk + m.def + m.spa + m.spd + m.spe - atk - def - spa - spd - spe) / 5).round(),
      moves: moves,
      grade: grade,
      gimmick: gimmick,
      wheel: m.wheel.isEmpty ? wheel : m.wheel,
      mega: mega,
      before: this,
    );
  }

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

/// 피해 크기 — 피해 = K × 위력/100 × (공격 + 룰렛) ÷ 방어 × 타입 × 같은 타입, HP 에서 뺀다.
/// K = 20: 한국 플레이어 실측(shootdoy.github.io)과 견줌. 룰렛 값이 적힌 3건은 18.8 · 20.4 · 25.4 → 20 과 맞는다.
/// 룰렛이 안 적힌 2건은 룰렛을 10–35 로 놓으면 10–16 → 우리 피해를 크게 보는 쪽일 수 있다 (2026-12-12 다시 계산).
/// 치는 태그가 무엇인지 글에 없어 비슷한 태그로 본 값이라 어림이다. 전에는 40 이라 피해가 실측의 두 배였다 (주인: 상대 피해가 너무 컸다)
const mzDamageScale = 20.0;

/// 상대 공격도 같은 식으로 본다 (상대 공격만 따로 맞춘 근거는 아직 없다)
const mzFoeScale = 1.0;

/// 한 판 턴 수
const mzTurns = 3;

/// 급소에 맞으면 피해 배율 — 공식 값은 없다. 한국 플레이어가 화면으로 잰 두 건이 1.80 · 1.95 · 2.07 배로 나왔고
/// 잰 사람도 2.0 에 가깝다고 본다 (shootdoy.github.io 「급소 배율 추정」, 2026-12-13 확인)
const mzCrit = 2.0;

/// 다이맥스: 능력치마다 +20 쯤 (레벨 10, eda333.com 이 본 값 21–23) — 룰렛은 따로 [mzDynaWheel]
const mzDynaStat = 20;

/// Z파워: 그 공격에 더하는 값 — 보통 +60, 가장 잘 모으면 +70 (eda333.com), 못 모으면 +50 으로 어림
const mzZPower = 60, mzZPowerLow = 50, mzZPowerHigh = 70;

/// 서포트: 실패 = 그 공격 +10, 성공 = 서포트 포켓몬이 같이 친다 (피해는 모름 → 계획에는 +10 만 넣는다)
const mzSupportBonus = 10;

/// 서포트 성공 확률 — 처음 1/3, 상대를 쓰러뜨릴 때마다 2/4 · 3/5 (주인 2026-12-12)
double supportChance(int downs) => (1 + downs) / (3 + downs);

/// 둘이서 보스 HP = 혼자 만날 때의 몇 배 (자료 없음 — 기록으로 맞춘다, 화면에 「추정」)
const mzDuoBossHp = 2.0;

/// 판 종류: 3 대 3 (가장 높은 등급이 쓰러지면 끝) · 보스 1마리 · 둘이서 보스 (우리 6마리, 서포트 없음)
enum MzMode { wild, boss, duo }

/// 목표: 다 쓰러뜨리고 끝내기 · 가장 높은 등급만 빨리
enum MzGoal { all, top }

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
    required this.damage,
    this.extra = 0,
    this.second,
    this.luck = 1,
  });
  final MzMove move;

  /// 공격 수치 (기술 종류에 따라 공격 · 특수공격, 메가로 오른 몫 · 다이맥스 +20 · Z파워 +60 포함)
  final double off;
  final int roulette;

  /// 받는 쪽 방어 · 특수방어
  final double defStat;

  /// 타입 배율 · 같은 타입 · 기술 위력
  final double type, stab, ar;

  /// 이 공격의 피해 — 태그 기술이면 둘의 합
  final double damage;

  /// 태그 기술: 이어서 치는 짝의 공격
  final MzStrike? second;

  /// 짝을 뺀 이 기술만의 피해
  double get own => damage - (second?.damage ?? 0);

  /// 운: 1 = 그냥 맞음 · 0 = 빗나감 · [mzCrit] = 급소 ([damage] 에 들어 있다)
  final double luck;
  bool get missed => luck == 0;
  bool get crit => luck > 1;

  /// 같은 공격이 [times] 배로 들어갔을 때
  MzStrike lucky(double times) => times == luck || luck == 0
      ? this
      : MzStrike(
          move: move,
          off: off,
          roulette: roulette,
          defStat: defStat,
          type: type,
          stab: stab,
          ar: ar,
          damage: damage / luck * times,
          extra: extra,
          second: second?.lucky(times),
          luck: times,
        );

  /// [off] 에 든 기믹 몫 (메가로 오른 몫 · 다이맥스 +20 · Z파워 +60)
  final int extra;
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

/// 카드 상세에 보이는 피해 — 기믹 기술이면 그 기믹을 켠 값으로 (계획을 짤 때와 같게)
MzStrike gimmickStrike(MzFighter att, MzMove move, MzFighter def) => !move.gimmick
    ? strike(att, move, def)
    : switch (att.gimmick) {
        MzGimmick.mega => strike(att.evolved, move, def),
        MzGimmick.dynamax => strike(att, move, def, offBoost: mzDynaStat, roulette: mzDynaWheel[1]),
        MzGimmick.zMove => strike(att, move, def, offBoost: mzZPower, roulette: 0),
        MzGimmick.tag => strike(att, move, def, roulette: 0),
        MzGimmick.none || MzGimmick.other => strike(att, move, def),
      };

/// 태그 기술 — 주인공의 기술에 이어 짝의 기술까지 (룰렛 · 서포트 없음)
MzStrike tagStrike(MzFighter att, MzFighter def) {
  final a = strike(att, att.main, def, roulette: 0);
  final mate = att.special;
  if (mate == null) return a;
  final b = strike(att, mate, def, roulette: 0);
  return MzStrike(
    move: a.move,
    off: a.off,
    roulette: 0,
    defStat: a.defStat,
    type: a.type,
    stab: a.stab,
    ar: a.ar,
    damage: a.damage + b.damage,
    second: b,
  );
}

/// [att] 가 [move] 로 [def] 를 칠 때 (메가 뒤면 [att] = [MzFighter.evolved]). [offBoost] = 다이맥스 +20 · Z파워 +60,
/// [roulette] = 룰렛 칸 (없으면 가운데 칸으로 어림)
MzStrike strike(MzFighter att, MzMove move, MzFighter def, {int offBoost = 0, int? roulette}) {
  final base = att.before == null ? _offStat(att, move) : _offStat(att.before!, move);
  final off = _offStat(att, move) + offBoost;
  final r = roulette ?? att.roulette;
  final ds = _defStat(def, move);
  final t = typeMult(move.type, def.types);
  final stab = att.types.contains(move.type) ? mzStab : 1.0;
  final ar = move.ar <= 0 ? 100.0 : move.ar;
  final dmg = mzDamageScale * (off + r) / ds * t * stab * (ar / 100);
  return MzStrike(
    move: move,
    off: off,
    roulette: r,
    defStat: ds,
    type: t,
    stab: stab,
    ar: ar,
    damage: dmg,
    extra: (off - base).round(),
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
    this.mode = MzMode.wild,
    this.goal = MzGoal.all,
    this.partner = const [],
    this.scale = 1,
    this.bossHp = mzDuoBossHp,
  });

  /// 상대 (보스 · 둘이서는 1마리)
  final List<MzFighter> foes;

  /// 상대가 치는 순서 (foes 칸 번호)
  final List<int> foeOrder;
  final int turns;
  final MzFirst first;

  /// ★5 · ★6 태그를 끝까지 남기면 점수 (좋은 볼 이야기 — 화면에서는 뺐다)
  final bool highBalls;
  final MzMode mode;
  final MzGoal goal;

  /// 둘이서: 같이 하는 사람의 3마리 (턴마다 한 번씩 같이 친다)
  final List<MzFighter> partner;

  /// 기록으로 맞춘 우리 피해 배율 (기본 1)
  final double scale;

  /// 둘이서 보스 HP 배수
  final double bossHp;

  bool get support => mode != MzMode.duo;

  /// 이 상대가 쓰러지면 판이 끝난다 — 가장 높은 등급 (같으면 앞 칸)
  int get topFoe {
    var best = 0;
    for (var i = 1; i < foes.length; i++) {
      if (foes[i].grade > foes[best].grade) best = i;
    }
    return best;
  }
}

/// 한 번 친 결과
class MzHit {
  const MzHit({
    required this.attacker,
    required this.move,
    required this.damage,
    required this.left,
    this.mateLeft = const [],
    this.strikes = const [],
    this.mateStrikes = const [],
    this.maxHp = const [],
    this.bonus = 0,
    this.scale = 1,
    this.gimmick,
    this.chance = 0,
  });

  /// 친 쪽 칸 번호 (우리 = team, 같이 = partner, 상대 = foes)
  final int attacker;
  final MzMove move;

  /// 맞은 쪽마다 피해 (HP 수치)
  final List<double> damage;

  /// 맞은 뒤 맞은 쪽마다 남은 HP 비율 0–1
  final List<double> left;

  /// 둘이서: 상대가 친 뒤 같이 하는 사람 칸마다 남은 HP 비율
  final List<double> mateLeft;

  /// 맞은 쪽마다 계산에 쓴 숫자 (이미 쓰러져 안 맞았으면 null) · 둘이서 상대가 친 같이 하는 사람 쪽
  final List<MzStrike?> strikes, mateStrikes;

  /// 맞은 쪽마다 가득 찬 HP (보스는 배수까지)
  final List<double> maxHp;

  /// 서포트 실패로 더한 공격 (룰렛에 들어 있다) · 실제 결과로 맞춘 배율
  final int bonus;
  final double scale;

  /// 이 공격에서 켠 기믹 (없으면 null)
  final MzGimmick? gimmick;

  /// 이 공격 때 서포트 성공 확률 (서포트가 없으면 0)
  final double chance;

  /// 공격 룰렛을 안 돌린 공격 (Z기술 · 태그 기술)
  bool get noWheel => gimmick == MzGimmick.zMove || gimmick == MzGimmick.tag;

  /// 태그 기술: 이어서 친 짝의 기술
  MzMove? get second => strikes.nonNulls.firstOrNull?.second?.move;

  /// 맞은 쪽 [i] 에게 준 피해 — 남은 HP 로 자르지 않은 값 ([damage] 는 자른 값, 안 맞았으면 0)
  double raw(int i) => i < strikes.length ? ((strikes[i]?.damage ?? 0) * scale).roundToDouble() : 0;

  /// 빗나간 공격
  bool get missed => strikes.nonNulls.any((s) => s.missed);
}

/// 한 턴
class MzTurn {
  const MzTurn({required this.turn, required this.usFirst, this.ours, this.mate, this.theirs});
  final int turn;
  final bool usFirst;

  /// 우리 공격 · 같이 하는 사람 공격(둘이서) · 상대 공격
  final MzHit? ours;
  final MzHit? mate;
  final MzHit? theirs;
}

/// 한 판 계획
class MzPlan {
  const MzPlan({
    required this.team,
    required this.turns,
    required this.score,
    required this.foeLeft,
    required this.teamLeft,
    this.order = const [],
    this.mateOrder = const [],
    this.gimmickTurn = const {},
    this.winTurn = 0,
    this.low = 0,
    this.high = 0,
    this.sure = false,
    this.topHp = 0,
    this.aim = const [],
    this.spare,
  });
  final List<MzFighter> team;
  final List<MzTurn> turns;
  final double score;

  /// 끝난 뒤 남은 HP 비율
  final List<double> foeLeft, teamLeft;

  /// 턴마다 친 팀 칸 · 같이 하는 사람 칸 · 기믹을 켠 턴 (룰렛을 넣고 다시 짤 때 앞 턴을 그대로 두려고)
  final List<int> order;
  final List<int> mateOrder;
  final Map<int, int> gimmickTurn;

  /// 이긴 턴 (가장 높은 등급 · 보스를 쓰러뜨린 턴, 0 = 못 이김)
  final int winTurn;

  /// 룰렛이 가장 작게 · 크게 나올 때 상대에게 준 피해 (상대 평균, 0–1)
  final double low, high;

  /// 룰렛이 가장 작은 칸만 나와도 같은 턴에 이기나
  final bool sure;

  /// 못 이겼을 때 그 상대(가장 높은 등급 · 보스)에게 남은 HP
  final double topHp;

  /// 총피해에 세는 상대 칸 (★ 높은 쪽만 노리면 그 하나)
  final List<int> aim;

  /// 끝낼 공격이 빗나갔을 때의 계획 — [winTurn] 까지는 이 계획과 같고 남은 턴만 새로 고른 것. 남는 턴이 없으면 null
  final MzPlan? spare;

  /// 못 끝냈을 때 치는 턴들: (그 턴이 든 계획, 그 안의 칸 번호) — 1턴에 이기는 계획이면 2 · 3턴 둘
  List<(MzPlan, int)> get spareTurns {
    final out = <(MzPlan, int)>[];
    for (MzPlan? a = this, b = spare; a != null && b != null; a = b, b = b.spare) {
      for (var i = a.turns.length; i < b.turns.length; i++) {
        out.add((b, i));
      }
    }
    return out;
  }

  /// 우리 쪽 공격마다 준 피해의 합 (턴, 피해) — 남은 HP 로 자르지 않는다.
  /// 상대마다 반올림한 뒤 더한다 — 화면에 보이는 숫자끼리 더한 값과 같게 (120 + 120 = 241 로 보이지 않게)
  List<(int, int)> get hitTotals => [
    for (final t in turns)
      for (final h in [?t.ours, ?t.mate]) (t.turn, aim.fold(0, (a, i) => a + h.raw(i).round())),
  ];

  /// 총피해 — 추천 순서는 이긴 턴 · 쓰러뜨린 수 다음에 이 값으로 정한다
  int get total => hitTotals.fold(0, (a, b) => a + b.$2);

  /// 실제로 친 팀 칸 (친 순서, 되풀이 포함) · 한 번도 안 치는 칸 — 셋째 태그는 거의 안 친다 (친 태그는 한 턴 쉬어 A → B → A)
  List<int> get attackers => [for (final t in turns) ?t.ours?.attacker];
  Set<int> get bench => {for (var i = 0; i < team.length; i++) i}.difference(attackers.toSet());

  /// 싸움 내용이 같은 팀끼리 같은 글자 (쉬는 태그는 보지 않는다)
  String get foughtKey => [
    for (final i in attackers) team[i].id,
    for (final e in gimmickTurn.entries) '${team[e.key].id}@${e.value}',
    ...mateOrder,
  ].join('|');

  int get foesDown => foeLeft.where((l) => l <= 0).length;
  int get oursDown => teamLeft.where((l) => l <= 0).length;

  /// 상대에게 준 피해 (상대 평균, 0–1)
  double get dealt => foeLeft.isEmpty ? 0 : foeLeft.fold(0.0, (a, l) => a + (1 - l)) / foeLeft.length;

  MzPlan withScore(double v) => _copy(score: v);
  MzPlan withRange(double lo, double hi, {required bool sure, MzPlan? spare}) =>
      _copy(low: lo, high: hi, sure: sure, spare: spare);

  MzPlan _copy({double? score, double? low, double? high, bool? sure, MzPlan? spare}) => MzPlan(
    team: team,
    turns: turns,
    score: score ?? this.score,
    foeLeft: foeLeft,
    teamLeft: teamLeft,
    order: order,
    mateOrder: mateOrder,
    gimmickTurn: gimmickTurn,
    winTurn: winTurn,
    low: low ?? this.low,
    high: high ?? this.high,
    sure: sure ?? this.sure,
    topHp: topHp,
    aim: aim,
    spare: spare ?? this.spare,
  );
}

/// 이긴 턴 · 쓰러뜨린 수가 하나 다른 만큼의 점수 — 총피해(×10)가 아무리 커도 못 넘는다
const mzRankStep = 1e6;

/// 다이맥스한 공격의 룰렛 세 칸 — 버튼을 다 누른 때(레벨 10). 반만 누르면(레벨 5) 큰 칸이 60, 실패하면 원래 룰렛이다
/// (shootdoy.github.io 가 기계에서 적은 4번, 2026-12-13 확인)
const mzDynaWheel = [20, 35, 70];

/// 다이맥스한 턴에 나온 적이 있는 칸 전부 (2026-12-12 주인이 기계에서 본 칸) — 실제로 나온 칸을 적을 때 쓴다
const mzDynaSeen = [10, 20, 25, 35, 50, 60, 70];

/// 룰렛 칸 고르기 — 계획 = 가운데, 범위 = 가장 작은 · 큰 칸
typedef MzWheelPick = int Function(MzFighter f);
int _mid(MzFighter f) => f.roulette;
int _min(MzFighter f) => f.wheelValues.first;
int _max(MzFighter f) => f.wheelValues.last;

/// 한 판을 [order](턴마다 칠 팀 칸, -1 = 쉼) · [gimmickTurn](팀 칸 → 기믹을 켤 턴) 대로 돌린다.
/// [roulette] = 턴(0부터) → 그 턴에 실제로 나온 룰렛 칸 · [mateOrder] = 둘이서 같이 하는 사람이 칠 칸
/// [luck] = 턴 → 우리 공격의 운 (0 = 빗나감 · [mzCrit] = 급소) · [blank] = 같이 하는 사람까지 다 빗나간 것으로 보는 턴
MzPlan simulate(
  List<MzFighter> team,
  MzSetup s,
  List<int> order,
  Map<int, int> gimmickTurn, {
  Map<int, int> roulette = const {},
  List<int> mateOrder = const [],
  MzWheelPick wheel = _mid,
  Map<int, double> luck = const {},
  Set<int> blank = const {},
}) {
  final foes = s.foes;
  final duo = s.mode == MzMode.duo;
  final foeMax = [for (final f in foes) (f.hp * (duo ? s.bossHp : 1.0)).roundToDouble()];
  final foeHp = [...foeMax];
  final ourHp = [for (final f in team) f.hp.toDouble()];
  final mateHp = [for (final f in s.partner) f.hp.toDouble()];
  // 메가진화하면 그 칸이 메가 모습으로 바뀐다 — 그 뒤로 능력치(방어 · 스피드도) · 타입 · 룰렛이 다르다
  final us = [...team], mates = [...s.partner];
  final dynaLeft = List.filled(team.length, 0), mateDyna = List.filled(s.partner.length, 0);
  final mateUsed = <MzGimmick>{};
  final turns = <MzTurn>[];
  final top = s.topFoe;
  var foeCursor = 0;
  var winTurn = 0;
  var downsBeforeWin = 0;
  bool over() => winTurn > 0 || foeHp.every((h) => h <= 0);
  int downs() => foeHp.where((h) => h <= 0).length;

  for (var t = 0; t < order.length; t++) {
    if (over()) break;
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
      MzFirst.speed => mine < 0 || foeIdx == null || us[mine].spe >= foes[foeIdx].spe,
    };

    final mateNow = duo && t < mateOrder.length ? mateOrder[t] : -1;

    /// 이 턴의 룰렛 — 둘이서는 두 사람 중 높은 쪽
    int roll(MzFighter f) =>
        roulette[t] ??
        [
          wheel(f),
          // Z기술 · 태그 기술을 쓰는 사람은 룰렛을 안 돌린다
          if (duo &&
              mine >= 0 &&
              ourHp[mine] > 0 &&
              !(const {MzGimmick.zMove, MzGimmick.tag}.contains(team[mine].gimmick) && gimmickTurn[mine] == t))
            wheel(us[mine]),
          if (mateNow >= 0 && mateNow < s.partner.length && mateHp[mateNow] > 0) wheel(mates[mateNow]),
        ].reduce(math.max);

    /// 우리 쪽 한 번 치기 (우리 · 같이 하는 사람 같은 식)
    MzHit? hit(MzFighter now, int idx, {required bool ours}) {
      var f = now;
      MzGimmick? used;
      var move = f.main;
      var offBoost = 0;
      var z = false; // Z기술 · 태그 기술 — 공격 룰렛 · 서포트 룰렛이 없다
      var pair = false; // 태그 기술 — 둘이 이어서 친다
      final dyna = ours ? dynaLeft : mateDyna;
      if (ours ? gimmickTurn[idx] == t : mateUsed.add(f.gimmick)) {
        used = f.gimmick;
        switch (f.gimmick) {
          case MzGimmick.mega:
            f = (ours ? us : mates)[idx] = f.evolved;
          case MzGimmick.dynamax:
            dyna[idx] = 2;
          case MzGimmick.zMove:
            move = f.special ?? f.main;
            z = true;
            offBoost = wheel == _min ? mzZPowerLow : (wheel == _max ? mzZPowerHigh : mzZPower);
          case MzGimmick.tag:
            z = pair = true;
          case MzGimmick.none || MzGimmick.other:
            used = null;
        }
      }
      if (dyna[idx] > 0) {
        move = f.special ?? f.main;
        offBoost = mzDynaStat;
        dyna[idx]--;
      }
      final chance = s.support && !z ? supportChance(downs()) : 0.0;
      var r = z ? 0 : roll(f);
      // 다이맥스한 공격의 룰렛은 칸이 더 높다 — 실제로 나온 칸을 안 적었으면 [mzDynaWheel] 의 작은 · 가운데 · 큰 칸으로
      if (!z && offBoost > 0 && roulette[t] == null) {
        if (wheel == _min) r = math.max(r, mzDynaWheel.first);
        if (wheel == _mid) r = math.max(r, mzDynaWheel[1]);
        if (wheel == _max) r = math.max(r, mzDynaWheel.last);
      }
      final bonus = s.support && !z ? mzSupportBonus : 0;
      final dmg = <double>[];
      final strikes = <MzStrike?>[];
      final times = blank.contains(t) ? 0.0 : (ours ? luck[t] ?? 1.0 : 1.0);
      for (var i = 0; i < foes.length; i++) {
        if (foeHp[i] <= 0) {
          dmg.add(0);
          strikes.add(null);
          continue;
        }
        final x = (pair ? tagStrike(f, foes[i]) : strike(f, move, foes[i], offBoost: offBoost, roulette: r + bonus))
            .lucky(times);
        strikes.add(x);
        final real = math.min((x.damage * s.scale).roundToDouble(), foeHp[i]);
        foeHp[i] -= real;
        dmg.add(real);
      }
      if (winTurn == 0) {
        final ended = s.mode == MzMode.wild ? foeHp[top] <= 0 : foeHp.every((h) => h <= 0);
        if (ended) {
          winTurn = t + 1;
          downsBeforeWin = downs() - (s.mode == MzMode.wild ? 1 : 0);
        }
      }
      return MzHit(
        attacker: idx,
        move: move,
        damage: dmg,
        left: [for (var i = 0; i < foes.length; i++) math.max(0, foeHp[i]) / foeMax[i]],
        strikes: strikes,
        maxHp: foeMax,
        bonus: bonus,
        scale: s.scale,
        gimmick: used,
        chance: chance,
      );
    }

    MzHit? doOurs() {
      if (over() || mine < 0 || ourHp[mine] <= 0) return null;
      return hit(us[mine], mine, ours: true);
    }

    MzHit? doMate() {
      if (!duo || t >= mateOrder.length) return null;
      final m = mateOrder[t];
      if (over() || m < 0 || m >= s.partner.length || mateHp[m] <= 0) return null;
      return hit(mates[m], m, ours: false);
    }

    MzHit? doTheirs() {
      if (over() || foeIdx == null || foeHp[foeIdx] <= 0) return null;
      final f = foes[foeIdx];
      final move = f.main;
      final dmg = <double>[];
      final strikes = <MzStrike?>[], mateStrikes = <MzStrike?>[];
      for (var i = 0; i < team.length; i++) {
        if (ourHp[i] <= 0) {
          dmg.add(0);
          strikes.add(null);
          continue;
        }
        final x = strike(f, move, us[i]);
        strikes.add(x);
        final real = math.min((x.damage * mzFoeScale).roundToDouble(), ourHp[i]);
        ourHp[i] -= real;
        dmg.add(real);
      }
      for (var i = 0; i < s.partner.length; i++) {
        final x = mateHp[i] > 0 ? strike(f, move, mates[i]) : null;
        mateStrikes.add(x);
        if (x != null) mateHp[i] -= math.min((x.damage * mzFoeScale).roundToDouble(), mateHp[i]);
      }
      return MzHit(
        attacker: foeIdx,
        move: move,
        damage: dmg,
        left: [for (var i = 0; i < team.length; i++) math.max(0, ourHp[i]) / team[i].hp],
        mateLeft: [for (final (i, f) in s.partner.indexed) math.max(0, mateHp[i]) / f.hp],
        strikes: strikes,
        mateStrikes: mateStrikes,
        maxHp: [
          for (final f in [...team, ...s.partner]) f.hp.toDouble(),
        ],
        scale: mzFoeScale,
      );
    }

    MzHit? ours, mate, theirs;
    if (usFirst) {
      ours = doOurs();
      mate = doMate();
      theirs = doTheirs();
    } else {
      theirs = doTheirs();
      ours = doOurs();
      mate = doMate();
    }
    turns.add(MzTurn(turn: t + 1, usFirst: usFirst, ours: ours, mate: mate, theirs: theirs));
  }
  final foeLeft = [for (var i = 0; i < foes.length; i++) math.max(0.0, foeHp[i]) / foeMax[i]];
  final teamLeft = [for (var i = 0; i < team.length; i++) math.max(0.0, ourHp[i]) / team[i].hp];
  final aim = s.goal == MzGoal.top ? [top] : [for (var i = 0; i < foes.length; i++) i];
  final plan = MzPlan(
    team: team,
    turns: turns,
    score: 0,
    foeLeft: foeLeft,
    teamLeft: teamLeft,
    order: order,
    mateOrder: mateOrder,
    gimmickTurn: gimmickTurn,
    winTurn: winTurn,
    topHp: winTurn > 0 ? 0 : math.max(0, foeHp[top]),
    aim: aim,
  );
  // 순서: 빨리 이기기 → (다 쓰러뜨리기 목표면) 쓰러뜨린 수 → 총피해 → 덜 다친 쪽. 앞의 것이 다르면 뒤는 보지 않는다
  var rank = winTurn > 0 ? 100 + (s.turns - winTurn + 1) * 10 : 0;
  if (s.goal == MzGoal.all) rank += winTurn > 0 ? downsBeforeWin : plan.foesDown;
  var score = rank * mzRankStep + plan.total * 10;
  score -= plan.oursDown;
  score += teamLeft.fold(0.0, (a, b) => a + b);
  if (s.highBalls) {
    for (final (i, f) in team.indexed) {
      if (teamLeft[i] > 0) score += f.grade >= 6 ? 40 : (f.grade == 5 ? 25 : 0);
    }
  }
  return plan.withScore(score);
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

/// 혼자 얼마나 세게 치는지 (후보 줄이기용): 상대마다 보통 기술 + 기믹을 켠 한 방의 합 (대장은 두 배).
/// 기믹은 종류마다 한 판 한 번이라 보통 기술도 같이 본다
double soloScore(MzFighter f, List<MzFighter> foes) {
  var sum = 0.0;
  var top = 0;
  for (var i = 1; i < foes.length; i++) {
    if (foes[i].grade > foes[top].grade) top = i;
  }
  for (final (i, foe) in foes.indexed) {
    final plain = strike(f, f.main, foe).damage;
    final best = switch (f.gimmick) {
      MzGimmick.mega => strike(f.evolved, f.main, foe).damage,
      MzGimmick.tag => tagStrike(f, foe).damage,
      _ => f.special == null ? plain : gimmickStrike(f, f.special!, foe).damage,
    };
    final v = plain + math.max(plain, best);
    sum += i == top ? v * 2 : v;
  }
  return sum;
}

/// 같은 포켓몬이 [maxSame] 마리를 넘지 않나
bool fitsSame(List<MzFighter> team, MzLimit limit) {
  final kinds = <String, int>{}, ids = <String, int>{}, allow = <String, int>{};
  for (final f in team) {
    kinds[f.kind] = (kinds[f.kind] ?? 0) + 1;
    ids[f.id] = (ids[f.id] ?? 0) + 1;
    allow[f.kind] = math.max(allow[f.kind] ?? limit.maxSame, limit.ofTag(f.id));
  }
  return ids.entries.every((e) => e.value <= limit.ofTag(e.key)) &&
      kinds.entries.every((e) => e.value <= allow[e.key]!);
}

/// 같은 포켓몬을 몇 마리까지 — [maxSame] = 설정(이름이 같은 태그), [copies] = 가진 장 수(2장이면 같은 태그 두 번).
/// [strict] = 내 태그만: 가진 장 수보다 많이는 못 쓴다
class MzLimit {
  const MzLimit({this.maxSame = 1, this.copies = const {}, this.strict = false});
  final int maxSame;
  final Map<String, int> copies;
  final bool strict;

  int ofTag(String id) {
    final have = copies[id] ?? 1;
    return strict ? have : math.max(maxSame, have);
  }
}

/// 가장 좋은 계획 [limit] 개 (팀이 서로 다른 것). [mine] = 고를 수 있는 태그 (배틀 수치가 있는 것).
/// 나오지 않는 태그(한 번도 안 치는 칸)만 다른 팀은 결과가 같다 → 가장 좋은 하나만 남긴다 (2026-12-12 주인)
List<MzPlan> bestPlans(
  List<MzFighter> mine,
  MzSetup s, {
  int? candidates,
  int limit = 5,
  MzLimit same = const MzLimit(),
  Map<String, int> hearts = const {},
}) {
  if (mine.isEmpty || s.foes.isEmpty) return const [];
  // 상대가 하나면 8장이면 된다 — 실제 태그 213장으로 견주니 20장을 다 해 본 것과 1위가 같았다 (2026-12-13)
  final n = candidates ?? (s.mode == MzMode.duo ? 9 : (s.foes.length == 1 ? 8 : 14));
  final ranked = [...mine]..sort((a, b) => soloScore(b, s.foes).compareTo(soloScore(a, s.foes)));
  final pool = ranked.take(n).toList();
  final plans = <MzPlan>[];
  final seen = <String>{};
  void tryTeam(List<MzFighter> team) {
    final key = ([for (final f in team) f.id]..sort()).join('|');
    if (!seen.add(key)) return;
    if (bestForTeam(team, s) case final p?) plans.add(p);
  }

  if (pool.length < 3 && pool.every((f) => same.ofTag(f.id) <= 1)) {
    tryTeam(pool);
  } else {
    // 같은 칸을 여러 번 고를 수 있게 (a ≤ b ≤ c) — 같은 포켓몬 수는 [fitsSame] 이 막는다
    for (var a = 0; a < pool.length; a++) {
      for (var b = a; b < pool.length; b++) {
        for (var c = b; c < pool.length; c++) {
          final team = [pool[a], pool[b], pool[c]];
          if (fitsSame(team, same)) tryTeam(team);
        }
      }
    }
    if (plans.isEmpty) tryTeam(pool.take(3).toList());
  }
  plans.sort((a, b) => b.score.compareTo(a.score));
  // 싸움이 같은 팀 가운데서는, 못 끝냈을 때 남은 턴에 가장 세게 칠 수 있는 쉬는 태그를 데려간다 (주인 2026-12-13)
  final best = <String, MzPlan>{};
  for (final p in plans) {
    final key = p.foughtKey, had = best[key];
    if (had == null) {
      if (best.length < limit) best[key] = p;
    } else if (_spareHit(p) > _spareHit(had)) {
      best[key] = p;
    }
  }
  return [for (final p in best.values) _heartBench(p, mine, s, same, hearts)];
}

/// 한 번도 안 치는 칸은 누구든 피해가 같다 → 하트 태그가 있으면 그것으로 (2027-01-02 주인).
/// 못 끝냈을 때 대신 칠 태그([_spareHit])는 그대로 두고, 싸움(누가 언제 치나 · 총피해)이 조금이라도 달라지면 바꾸지 않는다
MzPlan _heartBench(MzPlan p, List<MzFighter> mine, MzSetup s, MzLimit same, Map<String, int> hearts) {
  if (p.bench.isEmpty || _spareHit(p) > 0) return p;
  int h(MzFighter f) => hearts[f.id] ?? 0;
  final k = p.bench.reduce((a, b) => h(p.team[a]) <= h(p.team[b]) ? a : b);
  final loved = [
    for (final f in mine)
      if (h(f) > h(p.team[k]) && p.team.every((t) => t.id != f.id)) f,
  ]..sort((a, b) => h(b) - h(a));
  for (final f in loved.take(8)) {
    final team = [...p.team]..[k] = f;
    if (!fitsSame(team, same)) continue;
    final q = bestForTeam(team, s);
    if (q != null && q.foughtKey == p.foughtKey && q.total == p.total && q.winTurn == p.winTurn) return q;
  }
  return p;
}

/// 「하트」 계획의 앞뒤 (2027-01-02 주인): 이기는 것 먼저 → 실제로 치는 태그의 하트 합 → 하트 모음 순서 → 센 것.
/// 쉬기만 하는 칸의 하트는 세지 않는다 (예전엔 세어서 하트 태그가 늘 벤치에 앉아 있었다)
int Function(MzPlan, MzPlan) _byHeart(Map<String, int> hearts, Map<String, int> ranks) {
  (int, int) of(MzPlan p) {
    var sum = 0, order = 0;
    for (final i in p.attackers.toSet()) {
      final id = p.team[i].id, h = hearts[id] ?? 0;
      sum += h;
      order += h > 0 ? math.min(ranks[id] ?? 9999, 9999) : 9999;
    }
    return (sum, order);
  }

  int rest(MzPlan p) => p.bench.fold(0, (n, i) => n + (hearts[p.team[i].id] ?? 0));
  final memo = <MzPlan, (int, int)>{};
  return (a, b) {
    final win = (b.winTurn > 0 ? 1 : 0) - (a.winTurn > 0 ? 1 : 0);
    if (win != 0) return win;
    final x = memo[a] ??= of(a), y = memo[b] ??= of(b);
    if (x.$1 != y.$1) return y.$1 - x.$1;
    if (x.$2 != y.$2) return x.$2 - y.$2;
    // 싸움이 같으면(이긴 턴 · 쓰러뜨린 수 · 총피해) 쉬는 칸도 하트 태그로
    for (final d in [a.winTurn - b.winTurn, b.foesDown - a.foesDown, b.total - a.total, rest(b) - rest(a)]) {
      if (d != 0) return d;
    }
    return b.score.compareTo(a.score);
  };
}

/// 배틀 추천 「하트」 (2026-12-26 주인): 하트 많은 태그를 먼저 내보낸다. 순서는 [_byHeart].
/// [hearts] = 태그 id([MzFighter.id]) → 하트 수 (1 ~ 3). [pins] = 「이번 판」 태그 (최대 3) — 모든 계획에 들어가고 꼭 친다.
/// 하트 태그끼리(하트 많은 [top] 장 안에서) 짜고, 그걸로 못 이기면 · 모자라면 빈 칸을 [pool] 에서 채운다.
/// 하트 태그도 [pins] 도 없으면 [bestPlans] 와 같다
List<MzPlan> heartPlans(
  List<MzFighter> pool,
  Map<String, int> hearts,
  MzSetup s, {
  int limit = 5,
  int top = 8,
  MzLimit same = const MzLimit(),
  Map<String, int> ranks = const {},
  List<String> pins = const [],
}) {
  if (pool.isEmpty || s.foes.isEmpty) return const [];
  final pinned = [for (final id in pins.take(3)) ?pool.where((f) => f.id == id).firstOrNull];
  if (pinned.isNotEmpty) {
    if (pinned.length >= 3) {
      final p = bestForTeam(pinned, s, use: const [0, 1, 2]) ?? bestForTeam(pinned, s);
      return [?p];
    }
    final found = fillTeams(pinned, pool, s, same: same, limit: limit, hearts: hearts, ranks: ranks);
    return found.isNotEmpty ? found : [?fillTeam(pinned, pool, s, same: same)];
  }
  int h(MzFighter f) => hearts[f.id] ?? 0;
  // 같은 하트면 하트 모음에서 정한 순서 → 강함 (2026-12-27)
  int r(MzFighter f) => ranks[f.id] ?? 1 << 30;
  final loved =
      [
        for (final f in pool)
          if (h(f) > 0) f,
      ]..sort((a, b) {
        final d = h(b).compareTo(h(a));
        if (d != 0) return d;
        final o = r(a).compareTo(r(b));
        return o != 0 ? o : soloScore(b, s.foes).compareTo(soloScore(a, s.foes));
      });
  if (loved.isEmpty) return bestPlans(pool, s, limit: limit, same: same);
  final order = _byHeart(hearts, ranks);
  final plans = <String, MzPlan>{};
  // 같은 팀은 앞서는 계획 하나만
  void add(MzPlan? p) {
    if (p == null) return;
    final key = ([for (final f in p.team) f.id]..sort()).join('|'), had = plans[key];
    if (had == null || order(p, had) < 0) plans[key] = p;
  }

  final best = loved.take(top).toList();
  for (var a = 0; a < best.length; a++) {
    for (var b = a + 1; b < best.length; b++) {
      for (var c = b + 1; c < best.length; c++) {
        final team = [best[a], best[b], best[c]];
        if (!fitsSame(team, same)) continue;
        final p = bestForTeam(team, s);
        add(p);
        // 셋 다 쳐도 이기면 그쪽이 하트를 더 쓴다
        if (p != null && p.bench.isNotEmpty) {
          add(bestForTeam(team, s, use: const [0, 1, 2]));
        }
      }
    }
  }
  if (!plans.values.any((p) => p.winTurn > 0)) {
    // 하트 태그가 한두 장 · 같은 포켓몬이라 셋을 못 짬 · 하트끼리는 못 이김 — 하트 태그를 꼭 치게 하고 나머지를 채운다
    for (final must in [
      if (best.length > 1) [best[0], best[1]],
      for (final f in best.take(3)) [f],
    ]) {
      for (final p in fillTeams(must, pool, s, same: same, limit: 2, hearts: hearts, ranks: ranks)) {
        add(p);
      }
    }
    if (plans.isEmpty) add(fillTeam(best.take(2).toList(), pool, s, same: same));
  }
  for (final p in bestPlans(pool, s, limit: limit, same: same)) {
    add(p);
  }
  return (plans.values.toList()..sort(order)).take(limit).toList();
}

/// 못 끝냈을 때 남은 턴에 주는 피해
int _spareHit(MzPlan p) => p.spareTurns.fold(0, (a, x) {
  final h = x.$1.turns[x.$2].ours;
  return h == null ? a : a + x.$1.aim.fold(0, (b, i) => b + h.raw(i).round());
});

/// 고른 1–2장([must])은 그대로 두고 빈 칸을 [pool] 에서 채운 가장 좋은 계획 (2026-12-12 주인).
/// 팀 앞쪽 = 고른 태그(고른 순서대로), 뒤쪽 = 채운 태그. 고른 태그는 모두 한 번은 친다 ([bestForTeam] 의 use).
/// 채울 태그가 없으면 고른 것만으로 짠다
MzPlan? fillTeam(List<MzFighter> must, List<MzFighter> pool, MzSetup s, {MzLimit same = const MzLimit()}) {
  if (must.isEmpty || s.foes.isEmpty) return null;
  if (must.length >= 3) return bestForTeam(must, s);
  return fillTeams(must, pool, s, same: same, limit: 1).firstOrNull ?? bestForTeam(must, s);
}

/// [fillTeam] 의 여러 가지 — 고른 태그는 그대로, 채운 태그가 다른 계획을 점수 순으로 [limit] 개 (2026-12-27 주인:
/// 내 3장을 고른 뒤 추천이 하나뿐이라 적다 → 아래 줄에 다른 조합). 채울 것이 없으면 빈 목록.
/// [hearts] 를 주면(「하트」) 하트 태그부터 채우고 [_byHeart] 순서로 (2027-01-02)
List<MzPlan> fillTeams(
  List<MzFighter> must,
  List<MzFighter> pool,
  MzSetup s, {
  MzLimit same = const MzLimit(),
  int limit = 5,
  Map<String, int> hearts = const {},
  Map<String, int> ranks = const {},
}) {
  if (must.isEmpty || must.length >= 3 || s.foes.isEmpty) return const [];
  final use = [for (var i = 0; i < must.length; i++) i];
  MzPlan? plan(List<MzFighter> team) => bestForTeam(team, s, use: use);

  // 고른 것끼리 이미 같은 포켓몬이면 (직접 골랐으니 둔다) 채우는 태그만 본다
  final free = !fitsSame(must, same);
  final kinds = {for (final f in must) f.kind};
  bool fits(List<MzFighter> add) =>
      free ? fitsSame(add, same) && !add.any((f) => kinds.contains(f.kind)) : fitsSame([...must, ...add], same);

  final duo = s.mode == MzMode.duo;
  final n = must.length == 2 ? (duo ? 40 : 80) : (duo ? 14 : 24);
  final score = {for (final f in pool) f: soloScore(f, s.foes)};
  final strong = [
    for (final f in pool)
      if (fits([f])) f,
  ]..sort((a, b) => score[b]!.compareTo(score[a]!));
  // 하트 태그(많은 것부터)로 반까지, 나머지는 센 것 — 하트끼리 못 이겨도 이기는 조합이 남게
  final loved = [
    for (final l in [3, 2, 1])
      for (final f in strong)
        if ((hearts[f.id] ?? 0).clamp(0, 3) == l) f,
  ].take(n ~/ 2).toList();
  final near = [...loved, ...strong.where((f) => !loved.contains(f)).take(n - loved.length)];
  final found = <MzPlan>[];
  void tryAdd(List<MzFighter> add) {
    if (!fits(add)) return;
    final p = plan([...must, ...add]);
    if (p != null) found.add(p);
  }

  if (must.length == 1) {
    for (var a = 0; a < near.length; a++) {
      for (var b = a; b < near.length; b++) {
        tryAdd([near[a], near[b]]);
      }
    }
  }
  if (found.isEmpty) {
    for (final f in near) {
      tryAdd([f]);
    }
  }
  // 점수 순 (같으면 먼저 찾은 것 — 예전 하나만 고르던 것과 같은 1등), 같은 팀은 한 번
  final byHeart = hearts.isEmpty ? null : _byHeart(hearts, ranks);
  final order = [for (var i = 0; i < found.length; i++) i]
    ..sort((a, b) {
      final d = byHeart?.call(found[a], found[b]) ?? found[b].score.compareTo(found[a].score);
      return d != 0 ? d : a.compareTo(b);
    });
  final seen = <String>{};
  return [
    for (final i in order)
      if (seen.add(([for (final f in found[i].team) f.id]..sort()).join('|'))) found[i],
  ].take(limit).toList();
}

/// 내 3장의 칸 하나에 넣을 후보 (2026-12-27 주인: 점선 칸을 누르면 그 칸 후보) — [team] 의 [k] 번째를
/// [pool] 의 태그로 바꿔 본 계획, 점수 순 [limit] 개. 후보도 [use](직접 고른 칸)도 꼭 친다 —
/// 예전엔 후보가 벤치에 앉은 채라 총피해가 다 같게 나왔다 (2027-01-02 주인). 같은 태그 · 같은 포켓몬 수를 지킨다.
/// [k] == 팀 크기면 뒤에 더하고, -1 이면 아직 고른 것이 없어 [team] 은 곁에 설 태그일 뿐 (후보 + 그중 둘)
List<(MzFighter, MzPlan)> slotOptions(
  List<MzFighter> team,
  int k,
  List<int> use,
  List<MzFighter> pool,
  MzSetup s, {
  MzLimit same = const MzLimit(),
  int limit = 20,
  int near = 40,
}) {
  if (k < -1 || k > team.length || team.length > 3 || s.foes.isEmpty) return const [];
  (List<MzFighter>, int)? place(MzFighter f) {
    if (k >= 0) {
      if (team.any((t) => t.id == f.id)) return null;
      final t = k == team.length ? [...team, f] : ([...team]..[k] = f);
      return fitsSame(t, same) ? (t, k) : null;
    }
    final t = [f];
    for (final x in team) {
      if (t.length < 3 && x.id != f.id && fitsSame([...t, x], same)) t.add(x);
    }
    return (t, 0);
  }

  final cand = ([
    for (final f in pool)
      if (place(f) != null) f,
  ]..sort((a, b) => soloScore(b, s.foes).compareTo(soloScore(a, s.foes)))).take(near);
  final out = <(MzFighter, MzPlan)>[];
  for (final f in cand) {
    final (t, at) = place(f)!;
    final p = bestForTeam(t, s, use: {if (k >= 0) ...use, at}.toList()) ?? bestForTeam(t, s, use: [at]);
    if (p != null) out.add((f, p));
  }
  out.sort((a, b) => b.$2.score.compareTo(a.$2.score));
  return out.take(limit).toList();
}

/// 팀 하나로 가장 좋은 계획 — 순서(피로 규칙) · 기믹 켤 턴(· 둘이서면 같이 하는 사람 순서)을 다 해 본다.
/// 판 중에 룰렛을 넣으면: [fixed] = 이미 친 턴들의 순서, [fixedGimmick] = 그 턴들에 기믹을 켠 팀 칸 (턴 → 칸),
/// [use] = 꼭 한 번은 쳐야 하는 칸 (직접 고른 태그),
/// [fixedMate] = 같이 하는 사람의 이미 친 순서, [roulette] = 턴 → 나온 룰렛 칸, [luck] = 턴 → 빗나감 · 급소 ([simulate]).
/// 앞 턴은 그대로 두고 남은 턴만 다시 고른다
MzPlan? bestForTeam(
  List<MzFighter> team,
  MzSetup s, {
  List<int> fixed = const [],
  Map<int, int> fixedGimmick = const {},
  List<int> fixedMate = const [],
  List<int> use = const [],
  Map<int, int> roulette = const {},
  Map<int, double> luck = const {},
  Set<int> blank = const {},
}) {
  if (team.isEmpty) return null;
  final mates = s.mode == MzMode.duo && s.partner.isNotEmpty
      ? [
          for (final o in attackOrders(s.partner.length, s.turns))
            if (!fixedMate.indexed.any((e) => o[e.$1] != e.$2)) o,
        ]
      : const [<int>[]];
  final tried = <MzPlan>[];
  for (final order in attackOrders(team.length, s.turns)) {
    if (fixed.indexed.any((e) => order[e.$1] != e.$2)) continue;
    if (use.any((i) => !order.contains(i))) continue;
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
      for (final m in mates) {
        tried.add(simulate(team, s, order, g, roulette: roulette, mateOrder: m, luck: luck, blank: blank));
      }
    }
  }
  if (tried.isEmpty) return null;
  // 순서에 넣어도 그 전에 판이 끝나면 안 친 것이다 → 정말 친 계획 가운데서 (그런 계획이 없을 때만 그대로)
  final acted = [
    for (final p in tried)
      if (use.every(p.attackers.contains)) p,
  ];
  final best = (acted.isEmpty ? tried : acted).reduce((a, b) => b.score > a.score ? b : a);
  MzPlan sim(MzWheelPick wheel) => simulate(
    team,
    s,
    best.order,
    best.gimmickTurn,
    roulette: roulette,
    mateOrder: best.mateOrder,
    wheel: wheel,
    luck: luck,
    blank: blank,
  );
  final lo = sim(_min), hi = sim(_max);
  return best.withRange(
    lo.dealt,
    math.max(hi.dealt, best.dealt),
    // 룰렛이 가장 작아도 같은 턴에 이기나
    sure: best.winTurn > 0 && lo.winTurn > 0 && lo.winTurn <= best.winTurn,
    spare: best.winTurn == 0 || best.winTurn >= s.turns
        ? null
        : bestForTeam(
            team,
            s,
            fixed: best.order.take(best.winTurn).toList(),
            fixedGimmick: {
              for (final e in best.gimmickTurn.entries)
                if (e.value < best.winTurn) e.value: e.key,
            },
            fixedMate: best.mateOrder.take(best.winTurn).toList(),
            roulette: roulette,
            luck: luck,
            blank: {...blank, best.winTurn - 1},
          ),
  );
}

/// 한 장만 더 있으면 — [base] 팀의 한 칸을 [c] 로 바꾸면 나아지는 계획
class MzUpgrade {
  const MzUpgrade(this.tag, this.plan, this.base);
  final MzFighter tag;
  final MzPlan plan, base;
}

/// 「한 장만 더」에서 효과가 비슷하다고 보는 피해 차이 (상대 평균, 0–1)
const mzUpNear = 0.08;

/// 내 태그([owned])로 짠 1위 팀에 없는 태그([others]) 하나를 넣어 보고, 더 빨리 이기거나 피해가 3%p 넘게 느는 것 [limit] 개.
/// 가장 좋은 것과 이기는 턴이 같고 피해 차이가 [mzUpNear] 안이면 구하기 쉬운 낮은 등급부터 (2026-12-12 주인)
List<MzUpgrade> upgrades(
  List<MzFighter> owned,
  List<MzFighter> others,
  MzSetup s, {
  int limit = 3,
  MzLimit same = const MzLimit(),
  int candidates = 10,
}) {
  final base = bestPlans(owned, s, same: same, limit: 1).firstOrNull;
  if (base == null) return const [];
  final have = {for (final f in owned) f.id};
  final pool = [
    for (final f in others)
      if (!have.contains(f.id)) f,
  ]..sort((a, b) => soloScore(b, s.foes).compareTo(soloScore(a, s.foes)));
  // ★6 만 앞자리를 다 차지하지 않게 ★5 아래도 같은 수만큼 본다 (등급을 모르면 ★6 처럼)
  int star(MzFighter f) => f.grade <= 0 ? 6 : f.grade;
  final tries = [
    ...pool.where((f) => star(f) >= 6).take(candidates),
    ...pool.where((f) => star(f) < 6).take(candidates),
  ];
  final out = <MzUpgrade>[];
  for (final c in tries) {
    MzPlan? best;
    for (var j = 0; j < base.team.length; j++) {
      final team = [...base.team]..[j] = c;
      if (!fitsSame(team, same)) continue;
      final p = bestForTeam(team, s);
      if (p != null && (best == null || p.score > best.score)) best = p;
    }
    if (best == null) continue;
    final faster = best.winTurn > 0 && (base.winTurn == 0 || best.winTurn < base.winTurn);
    if (faster || best.dealt - base.dealt > 0.03) out.add(MzUpgrade(c, best, base));
  }
  out.sort((a, b) => b.plan.score.compareTo(a.plan.score));
  if (out.isEmpty) return out;
  final top = out.first.plan;
  bool near(MzUpgrade u) => u.plan.winTurn == top.winTurn && top.dealt - u.plan.dealt <= mzUpNear;
  final easy = out.where(near).toList();
  final rest = out.where((u) => !near(u)).toList();
  easy.sort((a, b) {
    final g = star(a.tag).compareTo(star(b.tag));
    return g != 0 ? g : b.plan.score.compareTo(a.plan.score);
  });
  return [...easy, ...rest].take(limit).toList();
}

/// 기록으로 맞추기: (계산한 피해, 실제 피해) 들 → 우리 피해 배율 (3건 미만이면 1, 0.4–2.5 로 자름)
double calibScale(List<(double predicted, double actual)> records) {
  final r = [
    for (final (p, a) in records)
      if (p > 0.01) a / p,
  ]..sort();
  if (r.length < 3) return 1;
  final m = r.length.isOdd ? r[r.length ~/ 2] : (r[r.length ~/ 2 - 1] + r[r.length ~/ 2]) / 2;
  return m.clamp(0.4, 2.5);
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
