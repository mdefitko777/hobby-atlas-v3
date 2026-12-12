// 순위(r_rank_screen) 의 시트 둘 — 누가 몇 턴에 치나(공격 순서) · 한 방이 왜 이만큼인가(한 방 풀이).
// 배틀 추천의 피해 풀이(showHitWhy)는 상대 셋을 한 번에 보여 주고, 여기는 한 마리만 크게 본다. 계산은 같은 엔진.
//
// ┌──────── 디자인 가이드 대응표: R-K 순위 시트 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명     │ 비즈니스 명칭(한글)                                   │ 원칙(P번호) │
// │ RK-8  │ showOrderSheet    │ 태그 3장(＋ = 없는 태그)과 턴마다 누가 얼마나 깎나          │ P10 · P06 │
// │ RK-9  │ showStrikeSheet   │ 한 방 풀이: 공격 · 방어 · 기술 배율 · 계산식              │ P10       │
// └─────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_arena.dart' show HpBarPainter, RouletteCoin;
import 'r_battle_why.dart' show moveLabel, powerLabel;
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart';
import 'r_rank_parts.dart';

Future<void> _sheet(BuildContext context, Key key, List<Widget> Function(BuildContext sheet) children) =>
    showGpSheet<void>(
      context,
      tall: true,
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.88),
        child: ListView(
          key: key,
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 24),
          children: children(sheet),
        ),
      ),
    );

Widget _hpBar(double before, double after, {double height = 16}) => SizedBox(
  width: double.infinity,
  height: height,
  child: CustomPaint(
    painter: HpBarPainter(before: before, after: after),
  ),
);

Widget _hpText(double hp, double before, double after) => Text(
  '♥ ${rankHp(before * hp)} → ${rankHp(after * hp)}',
  style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.muted),
);

// ── RK-8 공격 순서 ─────────────────────────────────────────────────────────────────

/// [plus] = 이 계획에 더한 없는 태그
Future<void> showOrderSheet(
  BuildContext context,
  RankPool pool, {
  required TagCard foe,
  required MzPlan plan,
  TagCard? plus,
}) => _sheet(context, const Key('rank-order'), (sheet) {
  final hits = [for (final t in plan.turns) ?t.ours];
  final turns = [
    for (final t in plan.turns)
      if (t.ours != null) t.turn,
  ];
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
      child: Row(
        children: [
          for (final f in plan.team)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: RankPic(
                  pool.cardOf(f),
                  height: 74,
                  corner: f.id == plus?.tagId
                      ? const RankDot.plus()
                      : pool.lacks(f)
                      ? null
                      : Icon(Icons.bookmark, size: 18, color: Gp.own, semanticLabel: tr('구매함')),
                  missing: pool.lacks(f),
                  onTap: () => openRankTag(sheet, pool, pool.cardOf(f)),
                ),
              ),
            ),
          Icon(Icons.arrow_forward, size: 20, color: Gp.danger),
          const SizedBox(width: 6),
          RankPic(foe, width: 104, height: 74, onTap: () => openRankTag(sheet, pool, foe)),
        ],
      ),
    ),
    SectionHeader(
      tr('순서'),
      padding: rankHeadPad.copyWith(right: Gp.gutter),
      trailing: RankLeft(plan.winTurn > 0 ? 0 : plan.topHp, size: 22),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10),
      child: Row(
        children: [
          TotalHit(plan, size: 22),
          const SizedBox(width: 12),
          Expanded(child: totalCalcText(plan)),
        ],
      ),
    ),
    for (final (i, h) in hits.indexed)
      _Step(
        key: ValueKey('rank-step-${turns[i]}'),
        pool: pool,
        turn: turns[i],
        hit: h,
        card: pool.cardOf(plan.team[h.attacker]),
        foe: foe,
        before: i == 0 ? 1 : hits[i - 1].left.first,
        isPlus: plan.team[h.attacker].id == plus?.tagId,
      ),
    // 앞 턴에 못 끝냈을 때
    for (final (p, i) in plan.spareTurns)
      if (p.turns[i].ours case final h?)
        _Step(
          key: ValueKey('rank-spare-${p.turns[i].turn}'),
          pool: pool,
          turn: p.turns[i].turn,
          hit: h,
          card: pool.cardOf(p.team[h.attacker]),
          foe: foe,
          before: [for (final t in p.turns.take(i)) ?t.ours].lastOrNull?.left.first ?? 1,
          isPlus: p.team[h.attacker].id == plus?.tagId,
          spare: true,
        ),
  ];
});

/// 한 턴: 치는 태그 · 기술 타입 · 기믹 · 룰렛 · 깎인 HP
class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.pool,
    required this.turn,
    required this.hit,
    required this.card,
    required this.foe,
    required this.before,
    required this.isPlus,
    this.spare = false,
  });

  /// 못 끝냈을 때 치는 턴 — 주황
  final bool spare;
  final RankPool pool;
  final int turn;
  final MzHit hit;
  final TagCard card, foe;
  final double before;
  final bool isPlus;

  @override
  Widget build(BuildContext context) {
    final hp = foe.battle!.hp.toDouble();
    final after = hit.left.first;
    final s = hit.strikes.first;
    final roll = (s?.roulette ?? 0) - hit.bonus;
    return rankLine(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Text(
                trf('{n}턴', {'n': '$turn'}),
                style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: spare ? spareColor : Gp.ink),
              ),
            ),
            RankPic(
              card,
              width: 104,
              height: 76,
              corner: isPlus ? const RankDot.plus() : null,
              onTap: () => openRankTag(context, pool, card),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      typeIcon(hit.move.type, size: 24),
                      if (hit.second case final m?) ...[const SizedBox(width: 4), typeIcon(m.type, size: 24)],
                      // 다이맥스는 켠 다음 공격에도 이어진다 → 켠 턴이 아니라 이 공격에 든 기믹 몫으로 본다
                      if ((s?.extra ?? 0) > 0 || hit.gimmick == MzGimmick.tag) ...[
                        const SizedBox(width: 6),
                        ?gimmickIcon(card.battle!.gimmick, size: 26),
                      ],
                      if (roll > 0) ...[const SizedBox(width: 6), RouletteCoin(roll, size: 26)],
                      const Spacer(),
                      RankHit(
                        hit.raw(0),
                        size: 22,
                        onTap: s == null
                            ? null
                            : () => showStrikeSheet(
                                context,
                                pool,
                                by: card,
                                foe: foe,
                                strike: s,
                                scale: hit.scale,
                                bonus: hit.bonus,
                                hp: hp,
                                before: before,
                              ),
                      ),
                    ],
                  ),
                  if (s != null) CalcText(s, scale: hit.scale, bonus: hit.bonus),
                  const SizedBox(height: 4),
                  _hpBar(before, after, height: 14),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _hpText(hp, before, after),
                      if (after <= 0) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.flag_outlined, size: 18, color: Gp.own, semanticLabel: tr('이겨요')),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── RK-9 한 방 풀이 ────────────────────────────────────────────────────────────────

String _n(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// [foe] 가 없으면 타입만 고른 상대 — [types] 아이콘과 ★5 · ★6 보통 방어로 (HP 줄 없음)
Future<void> showStrikeSheet(
  BuildContext context,
  RankPool pool, {
  required TagCard by,
  required MzStrike strike,
  TagCard? foe,
  List<String> types = const [],
  double scale = 1,
  int bonus = 0,
  double hp = 0,
  double before = 1,
}) => _sheet(context, const Key('rank-strike'), (sheet) {
  final damage = strike.damage * scale;
  final defTypes = foe?.types ?? types;
  final after = hp <= 0 ? 0.0 : math.max(0.0, before - damage / hp);
  Widget text(String s) => Text(s, maxLines: 1, style: rankSmall);
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 10),
      child: Row(
        children: [
          Expanded(flex: 5, child: _side(sheet, pool, by)),
          Expanded(
            flex: 4,
            child: Column(
              children: [
                RankHit(damage, size: 30),
                if (foe != null) text('${(damage / hp * 100).round()}%'),
                Icon(Icons.arrow_forward, color: Gp.danger),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: foe != null
                ? _side(sheet, pool, foe)
                : Column(
                    children: [
                      Container(
                        height: 100,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
                        child: types.isEmpty
                            ? Icon(Icons.remove, color: Gp.muted)
                            : Wrap(spacing: 6, children: [for (final t in types) typeIcon(t, size: 38)]),
                      ),
                      const SizedBox(height: 4),
                      text(tr('★5 · ★6 보통')),
                    ],
                  ),
          ),
        ],
      ),
    ),
    if (foe != null) ...[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: _hpBar(before, after),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
        child: Align(alignment: Alignment.centerRight, child: _hpText(hp, before, after)),
      ),
    ],
    // 태그 기술이면 짝의 공격까지 두 번
    for (final x in [strike, ?strike.second]) ...[
      if (!identical(x, strike))
        Divider(height: 24, thickness: 0.5, indent: Gp.gutter, endIndent: Gp.gutter, color: Gp.line),
      ..._strikeRows(by, x, whole: strike, defTypes: defTypes, scale: scale, bonus: bonus),
    ],
    // 치는 태그의 약점 (맞는 쪽 약점은 방어 칸 아래)
    SectionHeader(tr('타입'), padding: rankHeadPad),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RankPic(by, width: 72, height: 54),
          const SizedBox(width: 12),
          Expanded(child: TypeMatch(by.types)),
        ],
      ),
    ),
  ];
});

/// 기술 하나의 계산 — 공격 · 방어 · 기술 칸과 계산식
List<Widget> _strikeRows(
  TagCard by,
  MzStrike strike, {
  required MzStrike whole,
  required List<String> defTypes,
  required double scale,
  required int bonus,
}) {
  final b = by.battle;
  final move = strike.move;
  final base = strike.off - strike.extra;
  final special = move.category == 'Special' || (move.category.isEmpty && base != b?.atk && base == b?.spa);
  final damage = strike.own * scale;
  final roll = strike.roulette - bonus;
  final scaled = (scale - 1).abs() > 0.005;
  Widget text(String s) => Text(s, maxLines: 1, style: rankSmall);
  return [
    SectionHeader(tr('공격'), padding: rankHeadPad),
    _panel('+', [
      rankCell(text(special ? tr('특공') : tr('공격')), rankNum(_n(base))),
      if (strike.extra > 0) rankCell(gimmickIcon(b?.gimmick ?? '', size: 26) ?? text('+'), rankNum('${strike.extra}')),
      if (roll > 0) rankCell(text(tr('룰렛')), RouletteCoin(roll, size: 28)),
      if (bonus > 0) rankCell(text(tr('서포트')), rankNum('$bonus')),
    ]),
    if (identical(strike, whole)) ...[
      SectionHeader(tr('룰렛'), padding: rankHeadPad),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: TagWheels(by, used: whole, bonus: bonus),
      ),
    ],
    SectionHeader(tr('방어'), padding: rankHeadPad),
    _panel('', [
      rankCell(
        text(switch (move.category) {
          'Special' => tr('특방'),
          'Physical' => tr('방어'),
          _ => '${tr('방어')} · ${tr('특방')}', // 물리 · 특수를 모르는 기술은 둘의 가운데로 센다
        }),
        rankNum(_n(strike.defStat)),
      ),
    ]),
    if (defTypes.isNotEmpty && identical(strike, whole))
      Padding(padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0), child: TypeMatch(defTypes)),
    SectionHeader(tr('기술'), padding: rankHeadPad),
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8),
      child: Row(
        children: [
          typeIcon(move.type, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              moveLabel(by, move),
              style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
            ),
          ),
        ],
      ),
    ),
    _panel('·', [
      rankCell(text(tr('위력')), rankNum(powerLabel(move))),
      if (strike.stab != 1) rankCell(text(tr('같은 타입')), rankNum('×${_n(strike.stab)}')),
      if (defTypes.isNotEmpty)
        rankCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              typeIcon(move.type, size: 18),
              Icon(Icons.arrow_right_alt, size: 16, color: Gp.muted),
              for (final t in defTypes) Padding(padding: const EdgeInsets.only(right: 2), child: typeIcon(t, size: 18)),
            ],
          ),
          rankNum('×${multLabel(strike.type)}', color: multColor(strike.type)),
        ),
      if (scaled) rankCell(text(tr('실제 기록')), rankNum('×${scale.toStringAsFixed(2)}')),
    ]),
    Padding(padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0), child: MoveMatch(move.type)),
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Text(
              '${calcOf(strike, scale: scale, bonus: bonus)} = ',
              style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
            ),
            rankNum('${damage.round()}', color: Gp.danger, size: 22),
          ],
        ),
      ),
    ),
    if (identical(strike, whole) && strike.luck == 1)
      Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
        child: Center(child: CritText(strike, scale: scale)),
      ),
  ];
}

Widget _side(BuildContext context, RankPool pool, TagCard c) => Column(
  children: [
    RankPic(c, height: 100, onTap: () => openRankTag(context, pool, c)),
    const SizedBox(height: 4),
    rankName(c),
  ],
);

Widget _panel(String between, List<Widget> cells) => Container(
  margin: const EdgeInsets.symmetric(horizontal: Gp.gutter),
  padding: const EdgeInsets.all(10),
  decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
  child: Row(
    children: [
      for (final (i, c) in cells.indexed) ...[
        if (i > 0 && between.isNotEmpty) rankSign(between),
        Expanded(
          child: FittedBox(fit: BoxFit.scaleDown, child: c),
        ),
      ],
    ],
  ),
);
