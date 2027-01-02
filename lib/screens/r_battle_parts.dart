// 화면 R-B 배틀 추천의 조각들 — 출력 순위 줄 · 피해 막대 · 두 팀 비교 화면 · 실제 결과 적기 · 내 덱 · 화면 찍어 상대 채우기.
// 본 화면은 r_battle_screen.dart. 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식).
//
// ┌──────── 디자인 가이드 대응표: R-B 조각 ────────────────────────────────────────────┐
// │ 번호   │ Flutter 위젯명          │ 비즈니스 명칭(한글)                                 │ 원칙(P번호) │
// │ RB-10 │ DamageBar               │ 피해 막대: 진함 = 룰렛 가장 작게 · 옅음 = 가장 크게 · 파란 금 = 1위  │ P01 │
// │ RB-11 │ RankRow · WinTag        │ 출력 순위 한 줄: 순위 · 그림 3장 · 「n턴」 · 비교 칸(A · B) · 덱 저장 │ P06 · P07 │
// │ RB-12 │ BattleCompareScreen     │ 두 팀 비교: 맨 위 크게 ✓ n턴 · ✕ n% 남음, 줄마다 나은 쪽만 짙게, 턴마다 상대 HP 막대 · 켠 기믹 │ P01 · P10 │
// │ RB-13 │ showRecordSheet         │ 실제 결과 적기: 예상 HP 원 ↔ 실제(밀기) · 쓰러짐 · 기록 n번       │ P07 │
// │ RB-14 │ showDeckSheet           │ 내 덱: 내 3장 + 그때 상대 3마리 · 날짜 · 그때 상대로 불러오기 · 이름 · 지우기 │ P07 │
// │ RB-15 │ PhotoFoeSheet           │ 화면 찍어 상대 채우기: 칸마다 맞힌 포켓몬 · 등급 고르기 · 다른 후보 · 넣기 │ P06 │
// │ RB-17 │ BattleTeamCards         │ 고른 순위 줄을 펼친 3장: 큰 그림 · 타입 · 기술 · 상대마다 배율 · 끝난 뒤 HP · 가진 장 수 ±  │ P06 · P07 │
// │ RB-18 │ showBattleTag           │ 카드 누르기 → 도감 상세(R-6) + 기술마다 상대에게 주는 피해 막대 · 바꾸기 · 비우기 │ P07 · P10 │
// │ RB-16 │ showWhySheet            │ 왜 이 조합? (누르면만)                                       │ P10 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../ml/mz_tag_vectors.dart';
import '../ml/visual_search.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_arena.dart' show ArenaSide, ArenaTurn, HpBarPainter, arenaHit, arenaTurns;
import 'r_battle_why.dart';
import 'r_mezastar_screen.dart' show MissingTag, showTagSheet, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart';

/// 비교 A · B 색
Color cmpColor(int i) => i == 0 ? Gp.accent : Gp.star;

/// 「n턴」 이긴 턴 · 못 이기면 「n마리」 쓰러뜨림 · 둘 다 없으면 null
String? winLabel(MzPlan p) => p.winTurn > 0
    ? trf('{n}턴', {'n': '${p.winTurn}'})
    : p.foesDown > 0
    ? trf('{n}마리', {'n': '${p.foesDown}'})
    : null;

/// 두 계획 차이 — A 쪽에서 본 말 (비교 화면 아래 · 내 3장 줄)
List<String> planGap(MzPlan a, MzPlan b) {
  final out = <String>[];
  if (a.winTurn > 0 && b.winTurn > 0 && a.winTurn != b.winTurn) {
    final d = (a.winTurn - b.winTurn).abs();
    out.add(a.winTurn < b.winTurn ? trf('-{n}턴', {'n': '$d'}) : trf('+{n}턴', {'n': '$d'}));
  } else if (a.winTurn > 0 && b.winTurn == 0) {
    out.add(tr('단독 승리'));
  } else if (a.winTurn == 0 && b.winTurn > 0) {
    out.add(tr('승리 불가'));
  }
  final dd = a.total - b.total;
  if (dd != 0) out.add('${tr('총피해')} ${dd > 0 ? '+' : ''}$dd');
  final fd = a.oursDown - b.oursDown;
  if (fd != 0) out.add(fd < 0 ? trf('기절 -{n}', {'n': '${-fd}'}) : trf('기절 +{n}', {'n': '$fd'}));
  return out;
}

/// RB-10 피해 막대 (0–1)
class DamageBar extends StatelessWidget {
  const DamageBar({super.key, required this.low, required this.high, this.marker, this.color, this.height = 8});
  final double low, high;
  final double? marker;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Gp.danger;
    return SizedBox(
      height: height + 4,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          double x(double v) => w * v.clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: height,
                decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(height / 2)),
              ),
              Container(
                width: x(math.max(low, high)),
                height: height,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
              Container(
                width: x(low),
                height: height,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(height / 2)),
              ),
              if (marker case final m?)
                Positioned(
                  left: (x(m) - 1.5).clamp(0, math.max(0, w - 3)),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 3, color: Gp.accent),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 🏳 이긴 턴 · 못 이기면 ✕ 쓰러뜨린 수 + ♥ 끝내야 할 상대에게 남은 HP — 글자 없이 (2026-12-12 주인)
class WinTag extends StatelessWidget {
  const WinTag(this.plan, {super.key, this.small = false});
  final MzPlan plan;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final win = plan.winTurn > 0;
    final left = win ? 0 : plan.topHp.round();
    final down = winLabel(plan);
    final s = [
      ?down,
      if (left > 0) trf('남은 HP {n}', {'n': '$left'}),
    ].join(' · ');
    if (s.isEmpty) return const SizedBox.shrink();
    final c = win ? Gp.danger : Gp.muted;
    final style = TextStyle(
      fontSize: small ? Gp.t12 : Gp.t14,
      fontWeight: small ? FontWeight.w500 : FontWeight.w700,
      color: c,
    );
    return Semantics(
      label: s,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (down != null) ...[
            Icon(win ? Icons.flag_outlined : Icons.close, size: small ? 13 : Gp.iS, color: c),
            const SizedBox(width: 2),
            Text('${win ? plan.winTurn : plan.foesDown}', style: style),
            // 이긴 판도 쓰러뜨린 수가 다르면 순서가 달라진다 (다 쓰러뜨리기)
            if (win && plan.foesDown > 1) ...[
              const SizedBox(width: 6),
              Icon(Icons.close, size: small ? 13 : Gp.iS, color: c),
              const SizedBox(width: 2),
              Text('${plan.foesDown}', style: style),
            ],
          ],
          if (left > 0) ...[
            if (down != null) const SizedBox(width: 6),
            Icon(Icons.favorite, size: small ? 13 : Gp.iS, color: c),
            const SizedBox(width: 2),
            Text('$left', style: style),
          ],
        ],
      ),
    );
  }
}

/// 태그 하나가 치는 턴 (1부터) — [on] = 계획대로, [spare] = 못 끝냈을 때
typedef TagTurns = ({List<int> on, List<int> spare});

/// 치는 턴 표시 — 「1·3」, 못 끝냈을 때 치는 턴은 주황 글자, 한 번도 안 치면 달(쉬는 태그)
class TurnBadge extends StatelessWidget {
  const TurnBadge(this.turns, {super.key, this.height = 15});
  final TagTurns turns;
  final double height;

  @override
  Widget build(BuildContext context) => FittedBox(
    // 「1턴 · 못 끝냈을 때 2·3턴」 처럼 길면 줄여서 한 줄에
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (turns.on.isNotEmpty) _box(turns.on, Gp.ink),
        if (turns.on.isNotEmpty && turns.spare.isNotEmpty) const SizedBox(width: 2),
        if (turns.spare.isNotEmpty)
          Semantics(
            label: trf('미완료 시 {n}턴', {'n': turns.spare.join('·')}),
            excludeSemantics: true,
            child: _box(turns.spare, spareColor),
          ),
        if (turns.on.isEmpty && turns.spare.isEmpty) _box(const [], Gp.ink),
      ],
    ),
  );

  /// 안 치는 태그는 달 + 「휴식」 — 그림만 흐려서는 왜 흐린지 모른다 (2027-01-02 주인: 안 나오는 태그 표시)
  Widget _box(List<int> turns, Color color) {
    final rest = turns.isEmpty;
    final text = Text(
      rest ? tr('휴식') : trf('{n}턴', {'n': turns.join('·')}),
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: height - 1,
        height: 1.15,
        fontWeight: rest ? FontWeight.w500 : FontWeight.w800,
        color: rest ? Gp.muted : color,
      ),
    );
    if (!rest) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.bedtime, size: height - 1, color: Gp.muted),
        const SizedBox(width: 2),
        text,
      ],
    );
  }
}

/// 팀 칸마다 치는 턴
List<TagTurns> turnsOf(MzPlan p) => [
  for (var i = 0; i < p.team.length; i++)
    (
      on: [
        for (final t in p.turns)
          if (t.ours?.attacker == i) t.turn,
      ],
      spare: [
        for (final (b, k) in p.spareTurns)
          if (b.turns[k].ours?.attacker == i) b.turns[k].turn,
      ],
    ),
];

/// 태그 그림 + 아래 치는 턴 ([turns] null = 안 보임)
class BattlePic extends StatelessWidget {
  const BattlePic(this.card, {super.key, required this.size, this.missing = false, this.turns, this.onTap});
  final TagCard card;
  final double size;
  final bool missing;

  final TagTurns? turns;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pic = RankPic(
      card,
      width: size,
      height: turns == null ? size : size * 0.74,
      missing: missing,
      dim: switch (turns) {
        final t? => t.on.isEmpty && t.spare.isEmpty, // 안 나오는 태그는 흐리게 + 「휴식」
        null => false,
      },
      onTap: onTap,
    );
    if (turns == null) return pic;
    // 치는 턴은 그림 위에 얹지 않고 아래에
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        pic,
        const SizedBox(height: 2),
        SizedBox(height: 15, child: Center(child: TurnBadge(turns!, height: 12))),
      ],
    );
  }
}

/// 태그 그림 칸 — 순위 · 배틀 추천이 같이 쓴다 (2026-12-15 하나로). [corner] = 오른쪽 위 표시, [missing] = 장바구니(아직 안 산 태그)
class RankPic extends StatelessWidget {
  const RankPic(
    this.card, {
    super.key,
    this.width,
    required this.height,
    this.corner,
    this.missing = false,
    this.dim = false,
    this.onTap,
  });
  final TagCard card;
  final double? width;
  final double height;
  final Widget? corner;
  final bool missing;

  /// 흐리게 (배틀 추천: 없는 태그 · 앱이 채운 칸)
  final bool dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: dim ? 0.55 : 1,
              child: AppImage(card.image, fit: BoxFit.contain),
            ),
          ),
          if (corner != null) Positioned(right: 2, top: 2, child: corner!),
          if (missing) Positioned(left: 0, bottom: 0, child: MissingTag(card)),
        ],
      ),
    );
    if (onTap == null) return box;
    return Semantics(
      button: true,
      label: card.name,
      child: GestureDetector(onTap: onTap, child: box),
    );
  }
}

/// RB-17 고른 조합의 3장 — 크게. 그림을 누르면 [onCard] (상세)
class BattleTeamCards extends StatelessWidget {
  const BattleTeamCards({
    super.key,
    required this.cards,
    required this.plan,
    required this.foeCards,
    required this.foes,
    required this.onCard,
    this.missing = const [false, false, false],
    this.hearts,
    this.slot,
    this.auto = const [false, false, false],
  });
  final List<TagCard> cards;
  final MzPlan plan;
  final List<bool> missing;

  /// 「하트」 추천 — 그림 아래 하트
  final List<int>? hearts;

  /// 내 3장: 누르면 그 칸을 바꾼다 (null = 카드 상세). [auto] = 앱이 채운 칸 (점선)
  final ValueChanged<int>? slot;
  final List<bool> auto;

  /// 엔진 칸 순서의 상대
  final List<TagCard> foeCards;
  final List<MzFighter> foes;
  final ValueChanged<TagCard> onCard;

  @override
  Widget build(BuildContext context) {
    final turns = turnsOf(plan);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 6, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, c) in cards.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            // 태블릿에서도 사진이 화면을 다 차지하지 않게 폭을 묶는다
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: _card(i, c, turns[i])),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _card(int i, TagCard c, TagTurns turns) {
    final f = plan.team[i];
    final move = f.main;
    final gimmick = gimmickIcon(c.battle!.gimmick, size: 16);
    double mult(MzFighter foe) => typeMult(move.type, foe.types) * (f.types.contains(move.type) ? mzStab : 1);
    final pic = Opacity(
      // 흐림 = 이 판에 안 나오는 태그만. 앱이 채운 칸은 점선 (둘 다 흐리면 섞인다)
      opacity: turns.on.isEmpty && turns.spare.isEmpty ? 0.55 : 1,
      child: AppImage(c.image, fit: BoxFit.contain),
    );
    // 그림 아래는 한 줄: 치는 기술 타입 · 기믹 · 배율 (속성 줄 · 남은 HP 줄 · 장 수 단추를 여기서 뺐다, 2027-01-02 주인:
    // 「너무 어지럽다」 — 속성 · 장 수는 누르면 나오는 카드 상세, 남은 HP 는 바로 아래 턴에 있다)
    return Column(
      children: [
        InkWell(
          key: ValueKey(slot == null ? 'battle-team-$i' : 'battle-my-$i'),
          borderRadius: BorderRadius.circular(Gp.rSmall),
          onTap: () => slot == null ? onCard(c) : slot!(i),
          child: Column(
            children: [
              SizedBox(height: 22, child: Center(child: TurnBadge(turns))),
              AspectRatio(
                aspectRatio: TagTile.aspect,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    pic,
                    if (auto[i])
                      CustomPaint(key: ValueKey('battle-my-auto-$i'), foregroundPainter: DashPainter(Gp.muted)),
                    if (missing[i]) Positioned(left: 4, bottom: 0, child: MissingTag(c)),
                  ],
                ),
              ),
              if (hearts case final h? when h[i] > 0)
                HeartLevel(h[i].clamp(1, 3), size: 12, compact: true, tagId: c.id, dex: c.dex),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            typeIcon(move.type, size: 18),
            if (gimmick != null) ...[const SizedBox(width: 3), gimmick],
            if (foes.length == 1) ...[const SizedBox(width: 5), _mult(mult(foes.single))],
          ],
        ),
        if (foes.length > 1)
          for (final (k, foe) in foes.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(width: 30, height: 20, child: AppImage(foeCards[k].image, fit: BoxFit.contain)),
                  const SizedBox(width: 4),
                  _mult(mult(foe)),
                ],
              ),
            ),
      ],
    );
  }

  Widget _mult(double m) => Text(
    '×${multLabel(m)}',
    maxLines: 1,
    style: TextStyle(fontSize: Gp.t12, color: multColor(m), fontWeight: FontWeight.w700),
  );
}

/// RB-18 카드 상세 = 도감 상세 시트 + 기술마다 [targets] 에게 주는 피해. [onChange] · [onClear] = 칸에서 열었을 때
Future<void> showBattleTag(
  BuildContext context,
  TagCard card, {
  required TagBook book,
  required List<TagCard> targets,
  VoidCallback? onChange,
  VoidCallback? onClear,
}) {
  final b = card.battle, me = fighterOf(card);
  return showTagSheet(
    context,
    card,
    book: book,
    extra: [
      if (onChange != null || onClear != null) ...[
        const SizedBox(height: 8),
        Builder(
          builder: (sheet) => Row(
            children: [
              if (onChange != null)
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('battle-tag-change'),
                    icon: const Icon(Icons.swap_horiz),
                    label: Text(tr('변경')),
                    onPressed: () {
                      Navigator.pop(sheet);
                      onChange();
                    },
                  ),
                ),
              if (onChange != null && onClear != null) const SizedBox(width: 8),
              if (onClear != null)
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('battle-tag-clear'),
                    icon: const Icon(Icons.close),
                    label: Text(tr('초기화')),
                    onPressed: () {
                      Navigator.pop(sheet);
                      onClear();
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
      if (b != null && me != null)
        for (final (i, m) in b.moves.indexed) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              typeIcon(m.type, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  m.label,
                  style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                ),
              ),
              if (m.gimmick) ?gimmickIcon(b.gimmick, size: 18),
              const SizedBox(width: 6),
              Text(
                joinDot([
                  if (m.category == 'Physical') tr('물리'),
                  if (m.category == 'Special') tr('특수'),
                  trf('위력 {n}', {'n': powerLabel(me.moves[i])}),
                ]),
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
            ],
          ),
          for (final t in targets)
            if (fighterOf(t) case final MzFighter f)
              _StrikeLine(by: card, card: t, strike: gimmickStrike(me, me.moves[i], f), hp: f.hp),
        ],
    ],
  );
}

/// 상대 그림 · 계산식 · 주는 피해(-n%)
class _StrikeLine extends StatelessWidget {
  const _StrikeLine({required this.by, required this.card, required this.strike, required this.hp});

  /// 치는 카드 · 맞는 카드
  final TagCard by, card;
  final MzStrike strike;
  final num hp;

  @override
  Widget build(BuildContext context) {
    final share = hp <= 0 ? 0.0 : strike.damage / hp;
    return InkWell(
      onTap: () => showHitWhy(context, [
        HitView(
          card: by,
          targets: [(card: card, strike: strike, before: 1, after: math.max(0, 1 - share), hp: hp.toDouble())],
        ),
      ]),
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            SizedBox.square(dimension: 34, child: AppImage(card.image, fit: BoxFit.contain)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                moveLabel(by, strike.move),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
            ),
            SizedBox(
              width: 52,
              child: CalcTip(
                calcLines(strike),
                child: DamageText(hp: strike.damage, share: share, end: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 비교 칸 — 비었으면 빈 네모, 고르면 A · B 색 글자
class CmpBox extends StatelessWidget {
  const CmpBox({super.key, required this.slot, required this.onTap});

  /// null = 안 고름, 0 = A, 1 = B
  final int? slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Gp.rSmall),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: s == null ? null : cmpColor(s),
            borderRadius: BorderRadius.circular(Gp.rSmall),
            border: Border.all(color: s == null ? Gp.faint : cmpColor(s), width: 1.5),
          ),
          child: s == null
              ? null
              : Text(
                  s == 0 ? 'A' : 'B',
                  style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w800, color: Colors.white),
                ),
        ),
      ),
    );
  }
}

/// RB-11 출력 순위 한 줄
class RankRow extends StatelessWidget {
  const RankRow({
    super.key,
    required this.id,
    required this.lead,
    required this.cards,
    required this.missing,
    required this.plan,
    required this.selected,
    required this.cmp,
    required this.onTap,
    required this.onCheck,
    required this.onSave,
    this.saved = false,
    this.gap = '',
    this.detail,
    this.hearts,
    this.foot,
  });

  /// 가로 배열 — 순위 · 총피해는 위 숫자 줄에 있으니 머리를 빼고, 남은 HP · 비교 · 저장을 그림 아래 한 줄로.
  /// 안의 것은 그 줄에 같이 두는 턴 단추
  final List<Widget>? foot;

  /// 「하트」 추천 — 태그마다 하트 수 (그림 아래). 2026-12-27
  final List<int>? hearts;

  /// 키 꼬리 ('r0' · 'my')
  final String id;
  final Widget lead;
  final List<TagCard> cards;
  final List<bool> missing;
  final MzPlan plan;
  final bool selected, saved;
  final int? cmp;
  final String gap;
  final VoidCallback onTap, onCheck, onSave;

  /// 고른 줄을 펼친 것 (RB-17)
  final Widget? detail;

  /// 한 줄씩, 상자 없이 가는 선으로만 나눈다. 고른 줄은 아래로 펼쳐 크게 보인다
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: selected && detail == null ? Gp.accent.withValues(alpha: 0.08) : null, // 순위 시트에서 지금 고른 줄
      border: foot == null ? Border(bottom: Gp.bandLine) : null,
    ),
    child: InkWell(
      key: ValueKey('battle-rank-$id'),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(Gp.gutter, 8, detail == null ? Gp.gutter : 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (detail == null) _small() else if (foot == null) _head(),
            if (gap.isNotEmpty)
              Text(
                gap,
                style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
              ),
            ?detail,
            if (foot case final f?)
              PlanFoot(id: id, plan: plan, cmp: cmp, saved: saved, onCheck: onCheck, onSave: onSave, children: f),
          ],
        ),
      ),
    ),
  );

  /// 펼친 줄 머리: 총피해 크게 · 이긴 턴 · 남은 HP · 비교 · 저장
  Widget _head() => Row(
    children: [
      lead,
      const SizedBox(width: 8),
      TotalHit(plan, size: Gp.t24, label: false),
      const SizedBox(width: 10),
      WinTag(plan),
      const Spacer(),
      CmpBox(key: ValueKey('battle-cmp-$id'), slot: cmp, onTap: onCheck),
      IconButton(
        key: ValueKey('battle-deck-save-$id'),
        visualDensity: VisualDensity.compact,
        tooltip: tr('덱에 저장'),
        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: Gp.iL, color: saved ? Gp.accent : Gp.ink),
        onPressed: onSave,
      ),
    ],
  );

  /// 접힌 줄: 순위 · 세 장 · 이긴 턴 · 남은 HP · 총피해 · 비교 (저장은 펼치면)
  Widget _small() => LayoutBuilder(
    builder: (context, box) {
      final pic = ((box.maxWidth - 168) / 3).clamp(44.0, 72.0);
      return Row(
        children: [
          lead,
          const SizedBox(width: 6),
          for (final (i, c) in cards.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            _withHearts(BattlePic(c, size: pic, missing: missing[i], turns: turnsOf(plan)[i]), hearts, i, c),
          ],
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(fit: BoxFit.scaleDown, child: WinTag(plan, small: true)),
            ),
          ),
          const SizedBox(width: 6),
          TotalHit(plan, label: false),
          CmpBox(key: ValueKey('battle-cmp-$id'), slot: cmp, onTap: onCheck),
        ],
      );
    },
  );
}

/// 그림 아래 하트 (0 이면 자리만)
Widget _withHearts(Widget pic, List<int>? hearts, int i, TagCard card) => hearts == null
    ? pic
    : Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          pic,
          SizedBox(
            height: 13,
            child: hearts[i] > 0
                ? HeartLevel(hearts[i].clamp(1, 3), size: 11, compact: true, tagId: card.id, dex: card.dex)
                : null,
          ),
        ],
      );

/// 고른 조합 그림 아래 한 줄: 이긴 턴 · 남은 HP … 처음 계획 · 이유 · 비교 · 저장
class PlanFoot extends StatelessWidget {
  const PlanFoot({
    super.key,
    required this.id,
    required this.plan,
    required this.cmp,
    required this.saved,
    required this.onCheck,
    required this.onSave,
    required this.children,
  });
  final String id;
  final MzPlan plan;
  final int? cmp;
  final bool saved;
  final VoidCallback onCheck;
  final VoidCallback? onSave;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: 4),
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(fit: BoxFit.scaleDown, child: WinTag(plan)),
        ),
      ),
      ...children,
      IconButton(
        key: ValueKey('battle-cmp-$id'),
        visualDensity: VisualDensity.compact,
        tooltip: tr('비교'),
        onPressed: onCheck,
        icon: switch (cmp) {
          null => Icon(Icons.compare_arrows, size: Gp.iL, color: Gp.ink),
          final s => Text(
            s == 0 ? 'A' : 'B',
            style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800, color: cmpColor(s)),
          ),
        },
      ),
      IconButton(
        key: ValueKey('battle-deck-save-$id'),
        visualDensity: VisualDensity.compact,
        tooltip: tr('덱에 저장'),
        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: Gp.iL, color: saved ? Gp.accent : Gp.ink),
        onPressed: onSave,
      ),
    ],
  );
}

/// RB-11b 가로 배열의 조합 한 칸 — 순위와 총피해 숫자만 (그림은 바로 아래에 크게 한 번만, 2027-01-02 주인:
/// 같은 그림 · 숫자가 두 번이라 어지럽다). 고른 것만 빨강 + 밑줄, 그 숫자를 누르면 계산식
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.lead, required this.plan, required this.selected, required this.onTap});

  /// 순위 숫자 · 사람 그림
  final Widget lead;

  /// null = 아직 안 채운 내 3장
  final MzPlan? plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: 26,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  lead,
                  if (plan case final p?) ...[
                    const SizedBox(width: 3),
                    if (selected)
                      TotalHit(p, size: Gp.t19, label: false, tight: true)
                    else
                      Text(
                        '${p.total}',
                        style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w500, color: Gp.muted),
                      ),
                    if (p.winTurn > 0) Icon(Icons.flag_outlined, size: 13, color: selected ? Gp.danger : Gp.muted),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            TabLine(on: selected, width: 32),
          ],
        ),
      ),
    ),
  );
}

/// 가로 배열 줄 — 작은 조합 칸을 옆으로 밀기. 고른 칸이 보이게 처음에 그 자리로
class PlanStrip extends StatelessWidget {
  const PlanStrip({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: Gp.gutter),
  });
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), w],
        ],
      ),
    ),
  );
}

/// 순위 숫자
class RankNum extends StatelessWidget {
  const RankNum(this.n, {super.key});
  final int n;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 18,
    child: Text(
      '$n',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: Gp.t14,
        fontWeight: FontWeight.w800,
        color: n == 1 ? Gp.star : Gp.muted,
      ), // 1위 = 금색 (순위 화면과 같이, 2026-12-15)
    ),
  );
}

/// 상대에게 굉장한(×1.6 이상) 기술을 가진 태그 수
int superCount(MzPlan p, List<MzFighter> foes) =>
    p.team.where((f) => foes.any((foe) => typeMult(f.main.type, foe.types) > 1.5)).length;

/// 두 계획이 사실상 같은가 — 피해 차이가 어림 계산의 오차(5%p) 안이고, 이긴 턴도 다르지 않을 때
/// (한쪽만 이겼어도 다른 쪽이 5% 안으로 남겼으면 같은 편으로 본다)
bool plansClose(MzPlan a, MzPlan b) {
  const slack = 0.05;
  if ((a.dealt - b.dealt).abs() > slack) return false;
  if ((a.total - b.total).abs() > slack * math.max(a.total, b.total)) return false;
  return a.winTurn == b.winTurn || a.winTurn == 0 || b.winTurn == 0;
}

/// RB-12 두 팀 비교 — 맨 위에 이겼나(✓ n턴) · 못 이겼으면 남은 HP, 아래 줄마다 나은 쪽을 짙게
class BattleCompareScreen extends StatelessWidget {
  const BattleCompareScreen({
    super.key,
    required this.plans,
    required this.teams,
    required this.foeCards,
    required this.foes,
    required this.onCard,
  });
  final ValueChanged<TagCard> onCard;

  /// [A, B]
  final List<MzPlan> plans;
  final List<List<TagCard>> teams;
  final List<TagCard> foeCards;
  final List<MzFighter> foes;

  /// 쓰러뜨려야 끝나는 상대 (가장 높은 등급 — 보스면 그 하나)
  int get _top {
    var top = 0;
    for (var i = 1; i < foes.length; i++) {
      if (foes[i].grade > foes[top].grade) top = i;
    }
    return top;
  }

  @override
  Widget build(BuildContext context) {
    final a = plans[0], b = plans[1];
    final best = a.score >= b.score ? 0 : 1;
    final arenas = [for (final p in plans) arenaTurns(p, foeCards.length)];
    final turns = math.max(arenas[0].length, arenas[1].length);
    final same = a.foughtKey == b.foughtKey;
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('두 팀 비교'))),
      body: ListView(
        padding: EdgeInsets.only(top: 8, bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 2; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: _team(i, win: i == best)),
                  ],
                ],
              ),
            ),
          ),
          if (same || plansClose(a, b))
            Container(
              key: Key(same ? 'battle-compare-same' : 'battle-compare-close'),
              margin: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
              decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
              child: Text(
                same ? tr('치는 태그가 같아서 피해도 같아요') : tr('거의 비슷해요'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.muted),
              ),
            ),
          const SizedBox(height: 12),
          _line(
            Icons.local_fire_department_outlined,
            (a.total - b.total).sign,
            (i) => '${plans[i].total}',
            tip: (i) => totalCalc(plans[i]),
          ),
          _line(
            Icons.heart_broken_outlined,
            (b.oursDown - a.oursDown).sign,
            (i) => trf('기절 {n}', {'n': '${plans[i].oursDown}'}),
          ),
          _line(
            Icons.bolt_outlined,
            (superCount(a, foes) - superCount(b, foes)).sign,
            (i) => '×1.6 · ${superCount(plans[i], foes)}',
          ),
          for (var t = 0; t < turns; t++) _turnLine(context, arenas, t),
        ],
      ),
    );
  }

  Widget _team(int i, {required bool win}) {
    final p = plans[i];
    final won = p.winTurn > 0;
    final left = p.foeLeft.isEmpty ? 1.0 : p.foeLeft[_top];
    final color = won ? Gp.own : Gp.muted;
    final turns = turnsOf(p);
    return Container(
      key: ValueKey('battle-compare-team-$i'),
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
      decoration: BoxDecoration(
        color: win ? Color.alphaBlend(Gp.own.withValues(alpha: 0.06), Gp.bg) : Gp.bg,
        borderRadius: BorderRadius.circular(Gp.radius),
        border: Border.all(color: win ? Gp.own : Gp.line, width: win ? 2 : 1),
      ),
      child: Column(
        children: [
          Text(
            i == 0 ? 'A' : 'B',
            style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w800, color: cmpColor(i)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(won ? Icons.check : Icons.close, size: Gp.iL, color: color),
                const SizedBox(width: 4),
                Text(
                  won
                      ? trf('{n}턴', {'n': '${p.winTurn}'})
                      // 반올림해 0% 가 되면 이긴 것처럼 보이니 1% 부터
                      : trf('잔여 {p}%', {'p': '${math.max(1, (left * 100).round())}'}),
                  style: TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800, color: color),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (k, c) in teams[i].indexed)
                Expanded(
                  child: InkWell(
                    key: ValueKey('battle-compare-$i-$k'),
                    borderRadius: BorderRadius.circular(Gp.rSmall),
                    onTap: () => onCard(c),
                    child: Semantics(
                      label: c.name,
                      child: Column(
                        children: [
                          SizedBox(height: 46, child: AppImage(c.image, fit: BoxFit.contain)),
                          const SizedBox(height: 5),
                          TurnBadge(turns[k], height: 18),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// 값 한 줄 — [better] 1 = A 가 나음, -1 = B, 0 = 같음
  Widget _line(IconData icon, int better, String Function(int i) text, {String Function(int i)? tip}) {
    Widget side(int i) {
      final on = better == 0 || (better > 0) == (i == 0);
      final label = Text(
        text(i),
        style: TextStyle(
          fontSize: Gp.t16,
          fontWeight: on ? FontWeight.w700 : FontWeight.w400,
          color: on ? Gp.ink : Gp.faint,
        ),
      );
      return tip == null ? label : CalcTip(tip(i), child: label);
    }

    return _row(side(0), Icon(icon, size: Gp.iM, color: Gp.muted), side(1));
  }

  /// 한 턴 — 친 태그(켠 기믹) · 기술 타입과 위력 + 상대마다 남은 HP. 누르면 A · B 피해 풀이
  Widget _turnLine(BuildContext context, List<List<ArenaTurn>> arenas, int t) {
    Widget side(int i) {
      if (t >= arenas[i].length) return const SizedBox(height: 34);
      final d = arenas[i][t];
      final h = d.turn.ours;
      final who = h == null ? null : teams[i][h.attacker];
      final icon = h?.gimmick == null ? null : gimmickIcon(who!.battle?.gimmick ?? '', size: 20);
      final thumb = SizedBox(
        width: 46,
        height: 34,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (who != null) Positioned.fill(child: AppImage(who.image, fit: BoxFit.contain)),
            if (icon != null) Positioned(left: -4, bottom: -4, child: icon),
          ],
        ),
      );
      // 「약 100」 처럼 길어도 턴마다 막대 길이가 같게 폭을 묶는다
      final pic = SizedBox(
        width: 62,
        child: Column(
          children: [
            thumb,
            if (h != null) ...[
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    typeIcon(h.move.type, size: 14),
                    const SizedBox(width: 3),
                    Text(
                      powerLabel(h.move),
                      style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.muted),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
      final bars = Expanded(
        child: Column(
          children: [
            for (var k = 0; k < foeCards.length; k++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    if (foeCards.length > 1) ...[
                      SizedBox(width: 24, height: 18, child: AppImage(foeCards[k].image, fit: BoxFit.contain)),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: SizedBox(
                        height: 12,
                        child: CustomPaint(
                          painter: HpBarPainter(before: d.foeBefore[k], after: d.foeAfter[k]),
                        ),
                      ),
                    ),
                    // 이 턴에 깎은 HP
                    if (h != null)
                      SizedBox(
                        width: 34,
                        child: Text(
                          h.missed ? '0' : '-${h.raw(k).round()}',
                          maxLines: 1,
                          textAlign: TextAlign.right,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: Gp.t12, height: 1.2, fontWeight: FontWeight.w600, color: Gp.ink),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
      return Row(children: i == 0 ? [pic, const SizedBox(width: 8), bars] : [bars, const SizedBox(width: 8), pic]);
    }

    final row = _row(
      side(0),
      Text(
        trf('{n}턴', {'n': '${t + 1}'}),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.muted),
      ),
      side(1),
    );
    final hits = [
      for (var i = 0; i < 2; i++)
        if (t < arenas[i].length)
          ?arenaHit(
            arenas[i][t],
            ArenaSide.ours,
            foes: foeCards,
            team: teams[i],
            lead: i == 0 ? 'A' : 'B',
            color: cmpColor(i),
          ),
    ];
    if (hits.isEmpty) return row;
    return InkWell(key: ValueKey('battle-compare-turn-$t'), onTap: () => showHitWhy(context, hits), child: row);
  }

  Widget _row(Widget a, Widget mid, Widget b) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 10),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Gp.line, width: 0.5)),
    ),
    child: Row(
      children: [
        Expanded(child: a),
        SizedBox(width: 52, child: Center(child: mid)),
        Expanded(child: b),
      ],
    ),
  );
}

/// RB-13 실제 결과 적기 → 이 공격으로 실제로 깎인 HP 비율 (0–1). [before] = 맞기 전 남은 비율, [predicted] = 계산이 본 깎임
Future<double?> showRecordSheet(
  BuildContext context, {
  required TagCard foe,
  required double before,
  required double predicted,
  required int count,
}) => showGpSheet<double>(
  context,
  builder: (sheet) => _RecordSheet(foe: foe, before: before, predicted: predicted, count: count),
);

class _RecordSheet extends StatefulWidget {
  const _RecordSheet({required this.foe, required this.before, required this.predicted, required this.count});
  final TagCard foe;
  final double before, predicted;
  final int count;

  @override
  State<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<_RecordSheet> {
  /// 맞은 뒤 남은 HP (실제)
  late double _after = (widget.before - widget.predicted).clamp(0.0, widget.before);

  @override
  Widget build(BuildContext context) {
    final guess = (widget.before - widget.predicted).clamp(0.0, 1.0);
    Widget label(String s) => SizedBox(
      width: 36,
      child: Text(
        s,
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              HpRing(image: widget.foe.image, before: widget.before, after: guess, size: 64),
              const SizedBox(width: 28),
              HpRing(image: widget.foe.image, before: widget.before, after: _after, size: 64),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              label(tr('예상')),
              Expanded(
                child: DamageBar(low: 1 - guess, high: 1 - guess, color: Gp.faint),
              ),
            ],
          ),
          Row(
            children: [
              label(tr('실제')),
              Expanded(
                child: Slider(
                  key: const Key('battle-record-slider'),
                  value: 1 - _after,
                  min: 1 - widget.before,
                  max: 1,
                  onChanged: (v) => setState(() => _after = 1 - v), // STATE: 실제 깎인 만큼
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.track_changes, size: Gp.iS, color: Gp.muted),
              const SizedBox(width: 4),
              Text(
                trf('기록 {n}번', {'n': '${widget.count}'}),
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
              const Spacer(),
              OutlinedButton(
                key: const Key('battle-record-down'),
                onPressed: () => Navigator.pop(context, widget.before),
                child: Text(tr('기절')),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('battle-record-save'),
                onPressed: () => Navigator.pop(context, widget.before - _after),
                child: Text(tr('기록')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 저장한 덱 — 내 3장 + 그때 상대 (주인 2026-12-12: 덱에 상대 조합도 보이게)
class MzDeck {
  const MzDeck({
    required this.id,
    required this.name,
    required this.tags,
    required this.foes,
    required this.mode,
    required this.at,
  });
  final String id, name;

  /// 태그 id (tagId)
  final List<String> tags, foes;
  final MzMode mode;
  final DateTime at;

  MzDeck renamed(String n) => MzDeck(id: id, name: n, tags: tags, foes: foes, mode: mode, at: at);

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'tags': tags,
    'foes': foes,
    'mode': mode.name,
    'at': at.toIso8601String(),
  };

  static MzDeck? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], tags = raw['tags'];
    if (id is! String || tags is! List) return null;
    final foes = raw['foes'];
    return MzDeck(
      id: id,
      name: raw['name'] is String ? raw['name'] as String : '',
      tags: [for (final t in tags) '$t'],
      foes: [
        if (foes is List)
          for (final t in foes) '$t',
      ],
      mode: MzMode.values.where((m) => m.name == raw['mode']).firstOrNull ?? MzMode.wild,
      at: DateTime.tryParse('${raw['at']}') ?? DateTime(2026),
    );
  }
}

/// RB-14 내 덱 시트 — [onUse] 내 3장에 넣기 · [onFoes] 그때 상대로 · [onRename] · [onDelete]
Future<void> showDeckSheet(
  BuildContext context, {
  required List<MzDeck> decks,
  required TagCard? Function(String tagId) card,
  required ValueChanged<MzDeck> onUse,
  required ValueChanged<MzDeck> onFoes,
  required void Function(MzDeck, String) onRename,
  required ValueChanged<MzDeck> onDelete,
  required void Function(BuildContext context, TagCard card) onCard,
}) => showGpSheet<void>(
  context,
  tall: true,
  builder: (sheet) => StatefulBuilder(
    builder: (context, setSheet) {
      Widget pics(List<String> ids, double size) => Row(
        children: [
          for (final id in ids)
            if (card(id) case final c?)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: BattlePic(c, size: size, onTap: () => onCard(context, c)),
              ),
        ],
      );
      return SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: decks.isEmpty
            ? Center(child: Icon(Icons.bookmark_border, size: 40, color: Gp.faint))
            : ListView(
                padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
                children: [
                  Text(
                    tr('내 덱'),
                    style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
                  ),
                  const SizedBox(height: 8),
                  for (final d in decks)
                    Container(
                      key: ValueKey('battle-deck-${d.id}'),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Gp.panel,
                        borderRadius: BorderRadius.circular(Gp.radius),
                        border: Border.all(color: Gp.line, width: 0.5),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(Gp.radius),
                        onTap: () {
                          Navigator.pop(context);
                          onUse(d);
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 2, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      d.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey('battle-deck-rename-${d.id}'),
                                    visualDensity: VisualDensity.compact,
                                    tooltip: tr('이름 변경'),
                                    icon: Icon(Icons.edit_outlined, size: Gp.iS, color: Gp.muted),
                                    onPressed: () async {
                                      final n = await _askName(context, d.name);
                                      if (n == null || n.isEmpty) return;
                                      onRename(d, n);
                                      setSheet(() {});
                                    },
                                  ),
                                  IconButton(
                                    key: ValueKey('battle-deck-delete-${d.id}'),
                                    visualDensity: VisualDensity.compact,
                                    tooltip: tr('삭제'),
                                    icon: Icon(Icons.delete_outline, size: Gp.iS, color: Gp.muted),
                                    onPressed: () {
                                      onDelete(d);
                                      setSheet(() {});
                                    },
                                  ),
                                ],
                              ),
                              pics(d.tags, 56),
                              if (d.foes.isNotEmpty) ...[
                                const Divider(height: 12),
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 34,
                                      child: Text(
                                        tr('상대'),
                                        style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                                      ),
                                    ),
                                    pics(d.foes, 32),
                                    const Spacer(),
                                    Text(
                                      '${d.at.month}/${d.at.day}',
                                      style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                                    ),
                                    IconButton(
                                      key: ValueKey('battle-deck-foes-${d.id}'),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: tr('당시 상대 복원'),
                                      icon: Icon(Icons.history, size: Gp.iM, color: Gp.accent),
                                      onPressed: () {
                                        Navigator.pop(context);
                                        onFoes(d);
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      );
    },
  ),
);

Future<String?> _askName(BuildContext context, String initial) {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(tr('덱 이름')),
      content: TextField(key: const Key('battle-deck-name'), controller: ctl, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('취소'))),
        FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: Text(tr('확인'))),
      ],
    ),
  ).whenComplete(ctl.dispose);
}

/// RB-16 왜 이 조합?
/// [title] = 다른 화면(순위)의 ? 설명이면 그 제목
Future<void> showWhySheet(BuildContext context, List<String> lines, {String title = ''}) => showGpSheet<void>(
  context,
  builder: (sheet) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.isEmpty ? tr('추천 이유') : title,
          style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
        ),
        const SizedBox(height: 8),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Icon(Icons.check, size: Gp.iS, color: Gp.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l,
                    style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  ),
);

/// 사진 칸 하나의 후보 — 포켓몬(이름)마다 가장 비슷한 점수, 그 포켓몬의 태그들(등급)
typedef PhotoGuess = List<({String species, double score, List<TagCard> cards})>;

/// 비슷한 순서 (태그 id, 점수) → 포켓몬마다 묶음 (앞 [limit] 마리)
PhotoGuess groupGuesses(List<(String id, double score)> ranked, Map<String, TagCard> byTag, {int limit = 6}) {
  final order = <String>[];
  final best = <String, double>{};
  final cards = <String, List<TagCard>>{};
  for (final (id, s) in ranked) {
    final c = byTag[id];
    if (c == null) continue;
    if (!best.containsKey(c.name)) {
      order.add(c.name);
      best[c.name] = s;
    }
    (cards[c.name] ??= []).add(c);
  }
  return [
    for (final n in order.take(limit))
      (species: n, score: best[n]!, cards: cards[n]!..sort((a, b) => (a.grade ?? 0).compareTo(b.grade ?? 0))),
  ];
}

/// RB-15 화면 찍어 상대 채우기 — 사진을 칸 [slots] 개로 나눠 맞힌다. 넣기 → 칸마다 태그 (못 고른 칸 null)
class PhotoFoeSheet extends StatefulWidget {
  const PhotoFoeSheet({super.key, required this.photo, required this.slots, required this.pool, required this.bytesOf});
  final Uint8List photo;
  final int slots;
  final List<TagCard> pool;
  final Future<Uint8List?> Function(String url) bytesOf;

  @override
  State<PhotoFoeSheet> createState() => _PhotoFoeSheetState();
}

class _PhotoFoeSheetState extends State<PhotoFoeSheet> {
  List<PhotoGuess>? _guess;
  late final List<TagCard?> _pick = List.filled(widget.slots, null);
  (int, int) _progress = (0, 0);
  String _error = '';

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final byTag = {for (final c in widget.pool) c.tagId: c};
      final table = await ensureTagVectors(
        {for (final c in widget.pool) c.tagId: c.image},
        widget.bytesOf,
        onProgress: (d, t) {
          if (mounted) setState(() => _progress = (d, t)); // STATE: 태그 그림 준비
        },
      );
      final out = <PhotoGuess>[];
      for (final box in screenSlots(widget.slots)) {
        final q = await VisualSearch.instance.embed(widget.photo, crop: box);
        out.add(q == null ? const [] : groupGuesses(rankByVector(q, table), byTag));
      }
      if (!mounted) return;
      setState(() {
        _guess = out; // STATE: 맞힌 결과 — 칸마다 첫 후보의 가장 낮은 등급
        for (var i = 0; i < out.length; i++) {
          _pick[i] = out[i].firstOrNull?.cards.first;
        }
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e'); // STATE: 실패
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _guess;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 20),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Gp.radius),
              child: SizedBox(
                height: 90,
                width: double.infinity,
                child: Image.memory(widget.photo, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 10),
            if (_error.isNotEmpty)
              Expanded(
                child: Center(
                  child: Text(_error, style: TextStyle(color: Gp.danger)),
                ),
              )
            else if (g == null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MiniSpinner(),
                      if (_progress.$2 > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${_progress.$1} / ${_progress.$2}',
                          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < g.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: _slot(i, g[i])),
                    ],
                  ],
                ),
              ),
            FilledButton(
              key: const Key('battle-photo-apply'),
              onPressed: g == null ? null : () => Navigator.pop(context, [..._pick]),
              child: Text(tr('추가')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slot(int i, PhotoGuess g) {
    final cur = _pick[i];
    final species = g.where((x) => x.cards.contains(cur)).firstOrNull ?? g.firstOrNull;
    return SingleChildScrollView(
      child: Column(
        children: [
          if (cur != null)
            BattlePic(cur, size: 72)
          else
            SizedBox.square(dimension: 72, child: Icon(Icons.help_outline, color: Gp.faint)),
          const SizedBox(height: 4),
          if (species != null)
            Wrap(
              spacing: 3,
              runSpacing: 3,
              alignment: WrapAlignment.center,
              children: [
                for (final c in species.cards)
                  _GradeChip(
                    key: ValueKey('battle-photo-$i-${c.tagId}'),
                    label: c.grade == null ? '–' : '★${c.grade}',
                    on: c == cur,
                    onTap: () => setState(() => _pick[i] = c), // STATE: 등급 고름
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final x in g.where((x) => x != species).take(4))
                InkWell(
                  onTap: () => setState(() => _pick[i] = x.cards.first), // STATE: 다른 후보
                  child: BattlePic(x.cards.first, size: 32),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradeChip extends StatelessWidget {
  const _GradeChip({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: on ? Gp.accent : Gp.soft,
    borderRadius: BorderRadius.circular(Gp.rSmall),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.rSmall),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: TextStyle(fontSize: Gp.t11, fontWeight: FontWeight.w700, color: on ? Colors.white : Gp.ink),
        ),
      ),
    ),
  );
}

class DashPainter extends CustomPainter {
  DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Gp.rSmall)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(DashPainter old) => old.color != color;
}
