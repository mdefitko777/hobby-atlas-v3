// 배틀 추천 — 피해가 왜 이만큼인지 숫자로. 한 번 친 공격의 기술 위력 · 공격 · 룰렛 · 배율과, 맞은 카드마다 방어 · 타입 · 피해.
// 대전 화면의 「-28%」 · 기술 줄, 두 팀 비교의 턴 줄, 카드 상세의 기술이 모두 같은 표를 연다. 계산은 lib/logic/mezastar_battle.dart.
//
// ┌──────── 디자인 가이드 대응표: R-B 피해 풀이 ──────────────────────────────────────┐
// │ 번호   │ Flutter 위젯명 │ 비즈니스 명칭(한글)                                        │ 원칙(P번호) │
// │ RB-22 │ MoveBar       │ 이 턴에 쓰는 기술: 타입 · 이름 · 위력 (왼쪽 = 우리, 오른쪽 = 상대). 누르면 피해 풀이 │ P01 · P10 │
// │ RB-23 │ showHitWhy    │ 피해 풀이: 치는 카드 칸(위력 · 공격 · 룰렛 · 배율) · 룰렛 칸 · 상성 + 맞은 카드마다 방어 · 타입 · HP · 피해(%) · 계산식 · 약점 │ P10 · P06 │
// │ RB-24 │ TurnCalc      │ 이 턴의 피해마다 계산식 한 줄 (왼쪽 색 = 친 쪽)                    │ P10 │
// └──────────────────────────────────────────────────────────────────────────────────┘

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart';

/// 맞은 카드 하나 — [before] · [after] = 맞기 전 · 뒤 남은 HP 비율, [hp] = 가득 찬 HP
typedef HitTarget = ({TagCard card, MzStrike strike, double before, double after, double hp});

/// 한 번 친 공격 (피해 풀이 시트에 넘기는 것)
class HitView {
  const HitView({
    required this.card,
    required this.targets,
    this.bonus = 0,
    this.scale = 1,
    this.lead = '',
    this.color,
    this.onRecord,
  });

  /// 친 카드
  final TagCard card;
  final List<HitTarget> targets;

  /// 서포트 실패로 더한 공격 · 적어 둔 실제 결과로 맞춘 배율
  final int bonus;
  final double scale;

  /// 비교에서 A · B
  final String lead;
  final Color? color;

  /// 실제 결과 적기 (우리가 친 공격만)
  final void Function(HitTarget t)? onRecord;

  /// 계획의 한 공격 → 풀이. [targets] = 맞은 쪽 카드 (엔진 칸 순서). 이미 쓰러져 안 맞은 카드는 뺀다
  static HitView of(
    MzHit h,
    TagCard card,
    List<TagCard> targets,
    List<double> before,
    List<double> after, {
    String lead = '',
    Color? color,
    void Function(HitTarget t)? onRecord,
  }) => HitView(
    card: card,
    bonus: h.bonus,
    scale: h.scale,
    lead: lead,
    color: color,
    onRecord: onRecord,
    targets: [
      for (final (i, c) in targets.indexed)
        if (i < h.strikes.length)
          if (h.strikes[i] case final s?) (card: c, strike: s, before: before[i], after: after[i], hp: h.maxHp[i]),
    ],
  );
}

/// 기술 이름 (화면 말로) — 엔진의 기술은 영어 이름만 안다
String moveLabel(TagCard c, MzMove m) =>
    c.battle?.moves.where((x) => x.name == m.name).map((x) => x.label).firstOrNull ?? m.name;

/// 위력 글자 — 데이터에 없어 바탕 기술 값으로 보는 기술(다이맥스 · Z기술)은 「약 80」
String powerLabel(MzMove m) => m.guess ? trf('약 {n}', {'n': _num(m.ar)}) : _num(m.ar);

/// 태그 기술의 두 기술 · 두 위력 (「폭풍 + 사이코키네시스」)
String joinPlus(List<String> parts) => parts.join(' + ');

String _num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// 피해: 크게 = 깎인 HP, 아래 작게 = 가득 찬 HP 의 몇 % (주인 2026-12-12: 실제로 얼마 깎였는지 숫자로)
class DamageText extends StatelessWidget {
  const DamageText({super.key, required this.hp, required this.share, this.color, this.end = false});
  final double hp, share;
  final Color? color;

  /// 오른쪽 맞춤
  final bool end;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(
        hp.round() == 0 ? '0' : '-${hp.round()}',
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: Gp.t16,
          height: 1,
          fontWeight: FontWeight.w700,
          color: color ?? Gp.ink,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 2),
      Text(
        '${(share * 100).round()}%',
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: Gp.t11, height: 1, color: color ?? Gp.muted),
      ),
    ],
  );
}

// ── RB-22 이 턴에 쓰는 기술 ──────────────────────────────────────────────────────────

class MoveBar extends StatelessWidget {
  const MoveBar({super.key, required this.hits});

  /// 왼쪽부터: 친 카드 · 공격 · 편 색 · 누르면
  final List<({TagCard card, MzHit hit, Color color, VoidCallback onTap})> hits;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      children: [
        for (final (i, h) in hits.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: Color.alphaBlend(h.color.withValues(alpha: 0.14), Gp.bg),
              borderRadius: BorderRadius.circular(Gp.radius),
              child: InkWell(
                key: ValueKey('battle-move-$i'),
                borderRadius: BorderRadius.circular(Gp.radius),
                onTap: h.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      typeIcon(h.hit.move.type, size: 26),
                      if (h.hit.second case final m?) ...[const SizedBox(width: 4), typeIcon(m.type, size: 26)],
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              joinPlus([
                                moveLabel(h.card, h.hit.move),
                                if (h.hit.second case final m?) moveLabel(h.card, m),
                              ]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
                            ),
                            Text(
                              trf('위력 {n}', {
                                'n': joinPlus([powerLabel(h.hit.move), if (h.hit.second case final m?) powerLabel(m)]),
                              }),
                              maxLines: 1,
                              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

// ── RB-23 피해 풀이 ──────────────────────────────────────────────────────────────────

Future<void> showHitWhy(BuildContext context, List<HitView> hits) => showGpSheet<void>(
  context,
  tall: true,
  builder: (sheet) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.82),
    child: SingleChildScrollView(
      key: const Key('battle-hit-why'),
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, h) in hits.indexed) ...[
            if (i > 0) Divider(height: 32, thickness: 0.5, color: Gp.line),
            _HitWhy(h),
          ],
        ],
      ),
    ),
  ),
);

class _HitWhy extends StatelessWidget {
  const _HitWhy(this.hit);
  final HitView hit;

  @override
  Widget build(BuildContext context) {
    final s = hit.targets.firstOrNull?.strike;
    if (s == null) return const SizedBox.shrink();
    final mate = s.second;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(s),
        // 태그 기술: 짝의 기술을 한 줄 더 — 맞은 카드의 계산식도 두 줄이 된다
        if (mate != null) ...[const SizedBox(height: 14), _head(mate, mate: true)],
        const SizedBox(height: 10),
        TagWheels(hit.card, used: s, bonus: hit.bonus),
        const SizedBox(height: 8),
        for (final m in [s, ?mate]) MoveMatch(m.move.type),
        for (final t in hit.targets) _target(context, t),
      ],
    );
  }

  /// 기술 이름 + 위력 · 공격 · 룰렛 · 배율 칸. [mate] = 짝의 기술 (카드 그림은 한 번만)
  Widget _head(MzStrike s, {bool mate = false}) {
    final b = hit.card.battle;
    final base = s.off - s.extra;
    final special = s.move.category == 'Special' || (s.move.category.isEmpty && base != b?.atk && base == b?.spa);
    final gimmick = b == null || s.extra == 0 ? null : gimmickIcon(b.gimmick, size: 18);
    final cells = <(Widget, String)>[
      (_label(tr('위력')), powerLabel(s.move)),
      (_label(special ? tr('특공') : tr('공격')), _num(base)),
      if (s.extra > 0) (gimmick ?? _label(tr('공격')), '+${s.extra}'),
      if (s.roulette > hit.bonus) (_label(tr('룰렛')), '+${s.roulette - hit.bonus}'), // Z기술 · 태그 기술은 룰렛이 없다
      if (hit.bonus > 0) (_label(tr('서포트')), '+${hit.bonus}'),
      if (s.stab != 1) (_label(tr('같은 타입')), '×${_num(s.stab)}'),
      if ((hit.scale - 1).abs() > 0.005) (_label(tr('실제 기록')), '×${hit.scale.toStringAsFixed(2)}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (hit.lead.isNotEmpty) ...[
              Text(
                hit.lead,
                style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800, color: hit.color),
              ),
              const SizedBox(width: 10),
            ],
            if (!mate) ...[
              SizedBox(width: 84, height: 58, child: AppImage(hit.card.image, fit: BoxFit.contain)),
              const SizedBox(width: 12),
            ],
            typeIcon(s.move.type, size: 24),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                moveLabel(hit.card, s.move),
                style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
          child: LayoutBuilder(
            builder: (context, box) {
              final per = cells.length <= 5 ? cells.length : 4;
              return Wrap(
                runSpacing: 10,
                children: [
                  for (final (label, value) in cells)
                    SizedBox(
                      width: (box.maxWidth / per).floorToDouble(),
                      child: Column(
                        children: [
                          SizedBox(height: 18, child: Center(child: label)),
                          const SizedBox(height: 2),
                          Text(
                            value,
                            style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _label(String s) => Text(
    s,
    maxLines: 1,
    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
  );

  /// 맞은 카드: 그림 · 방어 · 타입 배율 · 피해/HP · -n%, 아래 계산식
  Widget _target(BuildContext context, HitTarget t) {
    final s = t.strike;
    final muted = TextStyle(fontSize: Gp.t12, color: Gp.muted);
    final strong = TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink);
    final left = t.before * t.hp;
    final damage = s.damage * hit.scale;
    final row = Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          SizedBox(width: 60, height: 44, child: AppImage(t.card.image, fit: BoxFit.contain)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final x in [s, ?s.second]) ...[
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${x.move.category == 'Special' ? tr('특방') : tr('방어')} ', style: muted),
                        TextSpan(text: _num(x.defStat), style: strong),
                        TextSpan(text: '   ${tr('타입')} ', style: muted),
                        TextSpan(
                          text: '×${multLabel(x.type)}',
                          style: strong.copyWith(color: multColor(x.type)),
                        ),
                        if (identical(x, s)) ...[
                          TextSpan(text: '   HP ', style: muted),
                          // -n% 는 가득 찬 HP 기준이라, 이미 깎였으면 남은 HP/가득 찬 HP
                          TextSpan(
                            text: t.before < 0.999 ? '${left.round()}/${t.hp.round()}' : '${t.hp.round()}',
                            style: strong,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${calcOf(x, scale: hit.scale, bonus: hit.bonus)} = ${(x.own * hit.scale).round()}',
                    style: muted,
                  ),
                ],
                if (s.luck == 1) ...[const SizedBox(height: 2), CritText(s, scale: hit.scale)],
              ],
            ),
          ),
          const SizedBox(width: 6),
          DamageText(hp: damage, share: t.hp <= 0 ? 0 : damage / t.hp, end: true),
          if (hit.onRecord case final record?)
            IconButton(
              tooltip: tr('실제 결과 입력'),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.track_changes, size: Gp.iM, color: Gp.muted),
              onPressed: () {
                Navigator.pop(context);
                record(t);
              },
            ),
        ],
      ),
    );
    return Column(children: [row, const SizedBox(height: 8), TypeMatch(t.card.types)]);
  }
}

// ── RB-24 이 턴의 계산 ───────────────────────────────────────────────────────────────

/// 대전 아래: 이 턴에 준 · 받은 피해마다 계산식 한 줄. 누르면 피해 풀이 (주인 2026-12-13: 피해 아래에는 늘 계산 과정)
class TurnCalc extends StatelessWidget {
  const TurnCalc({super.key, required this.hits});
  final List<({HitView view, Color color})> hits;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final h in hits)
        for (final t in h.view.targets)
          InkWell(
            onTap: () => showHitWhy(context, [h.view]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 5),
              child: Row(
                children: [
                  Container(width: 3, height: 32, color: h.color),
                  const SizedBox(width: 8),
                  SizedBox(width: 46, height: 34, child: AppImage(h.view.card.image, fit: BoxFit.contain)),
                  Icon(Icons.chevron_right, size: 16, color: Gp.muted),
                  SizedBox(width: 46, height: 34, child: AppImage(t.card.image, fit: BoxFit.contain)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      moveLabel(h.view.card, t.strike.move),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CalcTip(
                    calcLines(t.strike, scale: h.view.scale, bonus: h.view.bonus),
                    child: Text(
                      '${t.strike.missed ? '' : '-'}${(t.strike.damage * h.view.scale).round()}',
                      style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.danger),
                    ),
                  ),
                ],
              ),
            ),
          ),
    ],
  );
}
