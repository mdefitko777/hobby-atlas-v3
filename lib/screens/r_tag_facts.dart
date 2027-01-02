// 메자스타 태그의 숫자 조각 — 룰렛 칸(보통 · 기믹을 켠 뒤) · 기술 상성 · 약한 타입 · 피해 계산식.
// 주인 2026-12-13: 피해 숫자 아래에는 늘 계산 과정을, 태그 상세와 한 방 풀이에는 룰렛 · 약점 · 상성을 보인다.
// 도감 상세 · 배틀 추천 · 순위가 같은 조각을 써서 어디서 봐도 같은 모양이다. 계산은 lib/logic/mezastar_battle.dart.
//
// ┌──────── 디자인 가이드 대응표: R-6 태그 숫자 ────────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명   │ 비즈니스 명칭(한글)                                      │ 원칙(P번호) │
// │ R-6d │ TagWheels       │ 룰렛: 보통 · 기믹마다 나오는 칸과 더하는 공격 (쓴 칸은 파란 테)     │ P01 · P10 │
// │ R-6e │ MoveMatch       │ 기술 타입이 잘 통하는 · 안 통하는 타입 (배율마다)               │ P01 · P10 │
// │ R-6f │ TypeMatch       │ 이 태그가 약한 · 버티는 타입 (배율마다)                       │ P01 · P10 │
// │ R-6g │ CalcTip · CritText │ 피해 숫자를 누르면 계산식 — 20 × (공격 + 룰렛) ÷ 방어 × 배율 · 급소면 얼마 │ P10     │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_arena.dart' show RouletteCoin;
import 'r_battle_why.dart' show moveLabel, powerLabel;
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';

// ── R-6g 계산식 ──────────────────────────────────────────────────────────────────

String calcNum(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// 「20 × (143 + 20) ÷ 95 × 1.2 × 1.2」 — 크기 × (공격 + 기믹 + 룰렛 + 서포트) ÷ 방어 × 위력 × 같은 타입 × 타입 배율 × 실제 기록
String calcOf(MzStrike s, {double scale = 1, int bonus = 0}) {
  if (s.missed) return tr('명중 실패');
  final add = [
    calcNum(s.off - s.extra),
    if (s.extra > 0) '${s.extra}',
    if (s.roulette - bonus > 0) '${s.roulette - bonus}',
    if (bonus > 0) '$bonus',
  ];
  return [
    '${mzDamageScale.round()} × ${add.length > 1 ? '(${add.join(' + ')})' : add.single} ÷ ${calcNum(s.defStat)}',
    if (s.ar != 100) multLabel(s.ar / 100),
    if (s.stab != 1) multLabel(s.stab),
    if (s.type != 1) multLabel(s.type),
    if ((scale - 1).abs() > 0.005) scale.toStringAsFixed(2),
    if (s.crit) calcNum(s.luck),
  ].join(' × ');
}

/// 못 끝냈을 때 치는 턴의 색 — 파란 턴(계획)과 다르게 (주인 2026-12-13)
const spareColor = Gp.wheelMid;

/// 「급소 ×2 = 240」 — 같은 공격이 급소에 맞으면
class CritText extends StatelessWidget {
  const CritText(this.strike, {super.key, this.scale = 1});
  final MzStrike strike;
  final double scale;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
      children: [
        TextSpan(text: '${tr('급소')} ×${calcNum(mzCrit)} = '),
        TextSpan(
          text: '${(strike.lucky(mzCrit).damage * scale).round()}',
          style: TextStyle(fontWeight: FontWeight.w700, color: Gp.danger),
        ),
      ],
    ),
    maxLines: 1,
  );
}

/// 피해 숫자를 누르면 나오는 계산식. 태그 기술이면 두 줄 (각각의 피해까지)
String calcLines(MzStrike strike, {double scale = 1, int bonus = 0}) => [
  for (final x in [strike, ?strike.second])
    '${calcOf(x, scale: scale, bonus: bonus)}${strike.second == null ? '' : ' = ${(x.own * scale).round()}'}',
].join('\n');

/// 총피해 — 큰 빨간 숫자. 누르면 턴마다 나눈 것 ([totalCalc]) 이 말풍선으로 (2027-01-02 주인: 작은 글은 숨긴다)
class TotalHit extends StatelessWidget {
  const TotalHit(this.plan, {super.key, this.size = Gp.t19, this.label = true, this.tight = false});
  final MzPlan plan;

  /// 앞에 「총피해」 — 줄마다 되풀이되는 곳에서는 숫자만
  final bool label;

  /// 숫자 줄 안에서 — 옆 숫자와 높이 · 간격을 맞춘다
  final bool tight;
  final double size;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        if (label)
          TextSpan(
            text: '${tr('총피해')} ',
            style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.muted),
          ),
        // 누르는 곳은 빨간 숫자만 — 줄 전체를 잡으면 카드(순서 · 상세)를 누르려다 말풍선이 뜬다
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: CalcTip(
            totalCalc(plan),
            padding: tight ? EdgeInsets.zero : const EdgeInsets.fromLTRB(2, 6, 10, 6),
            child: Text(
              '${plan.total}',
              maxLines: 1,
              style: TextStyle(
                fontSize: size,
                fontWeight: FontWeight.w800,
                color: Gp.danger,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    ),
    maxLines: 1,
  );
}

/// 누르면 계산식이 숫자 위에 말풍선으로 — 밖을 누르거나 조금 지나면 닫힌다
class CalcTip extends StatelessWidget {
  const CalcTip(this.message, {super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(2, 6, 10, 6)});
  final String message;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: message,
    triggerMode: TooltipTriggerMode.tap,
    showDuration: const Duration(seconds: 6),
    preferBelow: false,
    decoration: BoxDecoration(color: Gp.ink, borderRadius: BorderRadius.circular(Gp.rSmall)),
    textStyle: TextStyle(
      fontSize: Gp.t14,
      height: 1.35,
      color: Gp.bg,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// 「1턴 120 + 2턴 92」 — 총피해가 어디서 왔나
String totalCalc(MzPlan plan) => [
  for (final (turn, d) in plan.hitTotals) '${trf('{n}턴', {'n': '$turn'})} $d',
].join(' + ');

// ── R-6d 룰렛 ─────────────────────────────────────────────────────────────────────

/// [used] = 이 공격에 쓴 것 — 그 줄의 나온 칸에 파란 테 ([bonus] = 서포트 몫)
class TagWheels extends StatelessWidget {
  const TagWheels(this.card, {super.key, this.used, this.bonus = 0});
  final TagCard card;
  final MzStrike? used;
  final int bonus;

  @override
  Widget build(BuildContext context) {
    final f = fighterOf(card);
    if (f == null) return const SizedBox.shrink();
    final u = used;
    final boosted = u != null && (u.extra > 0 || u.second != null);
    final roll = u == null ? 0 : u.roulette - bonus;
    final gimmick = card.battle!.gimmick;
    Widget row(Widget label, List<int> wheel, {String add = '', required bool on}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Align(alignment: Alignment.centerLeft, child: label),
          ),
          Expanded(
            child: Wrap(
              spacing: 5,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (add.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      '${tr('공격')} $add',
                      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                    ),
                  ),
                if (wheel.isEmpty)
                  Text(
                    tr('룰렛 없음'),
                    style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
                  ),
                for (final v in wheel)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: on && v == roll ? Gp.accent : Colors.transparent, width: 2),
                    ),
                    child: RouletteCoin(v, size: 30),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    Widget text(String s) => Text(
      s,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.muted),
    );
    return Column(
      children: [
        row(text(tr('보통')), f.wheelValues, on: u != null && !boosted),
        if (f.gimmick != MzGimmick.none && f.gimmick != MzGimmick.other)
          row(
            Row(
              children: [
                ?gimmickIcon(gimmick, size: 22),
                const SizedBox(width: 4),
                Flexible(child: text(gimmickLabel(gimmick))),
              ],
            ),
            switch (f.gimmick) {
              MzGimmick.mega => f.evolved.wheelValues,
              MzGimmick.dynamax => mzDynaWheel,
              _ => const [], // Z기술 · 태그 기술은 공격 룰렛을 안 돌린다
            },
            add: switch (f.gimmick) {
              // 이 태그의 기술이 쓰는 쪽(공격 · 특공)이 오르는 만큼
              MzGimmick.mega => '+${strike(f.evolved, f.main, f).extra}',
              MzGimmick.dynamax => '+$mzDynaStat',
              MzGimmick.zMove => '+$mzZPowerLow–$mzZPowerHigh',
              _ => '',
            },
            on: boosted,
          ),
      ],
    );
  }
}

// ── R-6e · R-6f 상성 ──────────────────────────────────────────────────────────────

/// 배율이 같은 타입끼리 한 묶음: ×1.6 [그림들] · ×2.56 [그림들]
Widget _matchRow(String label, Color color, Map<double, List<String>> groups) {
  if (groups.isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 64,
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              label,
              style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, e) in groups.entries.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 44,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '×${multLabel(e.key)}',
                            maxLines: 1,
                            style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: color),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [for (final t in e.value) typeIcon(t, size: 22)],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 타입 18개를 배율로 묶는다. [high] = 1 보다 큰 쪽(큰 것부터), 아니면 작은 쪽(작은 것부터)
Map<double, List<String>> matchGroups(double Function(String t) of, {required bool high}) {
  final m = <double, List<String>>{};
  for (final t in mzTypes) {
    final v = double.parse(of(t).toStringAsFixed(4));
    // 굉장함 × 별로 = 1.04 는 보통으로 본다
    if (high ? v > 1.2 : v < 0.9) (m[v] ??= []).add(t);
  }
  final keys = m.keys.toList()..sort((a, b) => high ? b.compareTo(a) : a.compareTo(b));
  return {for (final k in keys) k: m[k]!};
}

/// 이 타입이 약한 · 버티는 공격 타입
class TypeMatch extends StatelessWidget {
  const TypeMatch(this.types, {super.key});
  final List<String> types;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _matchRow(tr('약점'), Gp.danger, matchGroups((t) => typeMult(t, types), high: true)),
      _matchRow(tr('내성'), Gp.own, matchGroups((t) => typeMult(t, types), high: false)),
    ],
  );
}

/// 이 기술 타입이 잘 통하는 · 안 통하는 상대 타입
class MoveMatch extends StatelessWidget {
  const MoveMatch(this.type, {super.key});
  final String type;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _matchRow(tr('유리'), Gp.own, matchGroups((t) => typeFactor(type, t), high: true)),
      _matchRow(tr('불리'), Gp.danger, matchGroups((t) => typeFactor(type, t), high: false)),
    ],
  );
}

/// 태그 상세에 놓는 한 벌: 룰렛 · 기술 · 타입 (배틀 수치가 없으면 아무것도 없다)
class TagFacts extends StatelessWidget {
  const TagFacts(this.card, {super.key});
  final TagCard card;

  @override
  Widget build(BuildContext context) {
    final f = fighterOf(card);
    if (f == null) return const SizedBox.shrink();
    const pad = EdgeInsets.fromLTRB(0, 14, 0, 6);
    return Column(
      key: const Key('tag-facts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(tr('룰렛'), padding: pad),
        TagWheels(card),
        SectionHeader(tr('기술'), padding: pad),
        for (final (i, m) in f.moves.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 6, bottom: 8),
            child: Row(
              children: [
                typeIcon(m.type, size: 22),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    moveLabel(card, m),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                  ),
                ),
                if (m.gimmick) ...[const SizedBox(width: 6), ?gimmickIcon(card.battle!.gimmick, size: 20)],
                const SizedBox(width: 10),
                Text(
                  trf('위력 {n}', {'n': powerLabel(m)}),
                  style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                ),
              ],
            ),
          ),
          // 타입이 같은 기술이 이어지면 상성은 마지막에 한 번만
          if (i == f.moves.length - 1 || f.moves[i + 1].type != m.type) MoveMatch(m.type),
        ],
        SectionHeader(tr('타입'), padding: pad),
        TypeMatch(card.types),
      ],
    );
  }
}
