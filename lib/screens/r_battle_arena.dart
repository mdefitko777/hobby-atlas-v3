// 배틀 추천(r_battle_screen)의 대전 화면 조각 — 메자스타 기계 화면을 따라 위 = 상대(빨강), 아래 = 우리(파랑).
// 맞은 카드에 친 기술 타입 + 깎인 % 가 붙고, 가운데 꺾은줄 색이 먼저 치는 쪽이다 (파랑 = 우리, 빨강 = 상대).
//
// ┌──────── 디자인 가이드 대응표: R-B 대전 ───────────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명   │ 비즈니스 명칭(한글)                                        │ 원칙(P번호) │
// │ RB-9a │ TurnTabs        │ 턴 고르기: 그 턴에 치는 우리 태그 그림 + 「n턴」                │ P06 · P01 │
// │ RB-9b │ ArenaPager      │ 한 턴씩 (옆으로 밀기): HP 막대(빗금 = 이번에 깎임) · 깎인 % · ✕ 기절 · 달 쉼. 상대 막대 → 실제 결과, 깎인 HP(%) → 피해 풀이(RB-23), 카드 → 상세 │ P01 · P10 │
// │ RB-9d │ _DuoArena       │ 둘이서: 위 = 보스 크게, 아래 = 왼쪽 나(파랑) · 오른쪽 같이 하는 사람(금색) 반반 — 기계의 나뉜 화면처럼 │ P01 · P06 │
// │ RB-9c │ RouletteBar     │ 이 턴에 나온 룰렛 칸 · 서포트 확률 (둘이서는 높은 쪽 하나)        │ P07 · P01 │
// │ RB-20 │ PinBar          │ 내려 읽는 동안 맨 위: 상대 3장(누르면 맨 위로) · 고른 조합(누르면 고르기, 밀면 다음) │ P04 · P07 │
// │ RB-21 │ RecordBar       │ 「이 판 기록하기」 → 저장되면 ✓ + 상대 그림 + 「볼 적기 ›」        │ P01 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_play.dart' show MzBall, MzBallInfo;
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_why.dart';
import 'r_mezastar_screen.dart' show typeColor, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart' show spareColor;

/// 한 턴을 화면에 그릴 값 — 칸마다 턴 시작 HP → 우리가 친 뒤 → 같이 하는 사람이 친 뒤
class ArenaTurn {
  const ArenaTurn({
    required this.turn,
    required this.foeBefore,
    required this.foeMid,
    required this.foeAfter,
    required this.teamBefore,
    required this.teamAfter,
    required this.mateBefore,
    required this.mateAfter,
    required this.resting,
    required this.mateResting,
    this.spare = false,
  });

  /// 못 끝냈을 때의 턴
  final bool spare;
  final MzTurn turn;
  final List<double> foeBefore, foeMid, foeAfter, teamBefore, teamAfter, mateBefore, mateAfter;

  /// 앞 턴에 쳐서 이번에 쉬는 우리 칸 (없으면 null)
  final int? resting, mateResting;
}

/// 한 턴에서 [who] 가 친 공격의 피해 풀이 (그 턴에 안 쳤으면 null)
enum ArenaSide { ours, mate, theirs }

HitView? arenaHit(
  ArenaTurn t,
  ArenaSide who, {
  required List<TagCard> foes,
  required List<TagCard> team,
  List<TagCard> mates = const [],
  String lead = '',
  Color? color,
  void Function(TagCard foe, double before, double after)? onRecord,
}) {
  void record(HitTarget x) => onRecord!(x.card, x.before, x.after);
  switch (who) {
    case ArenaSide.ours:
      final h = t.turn.ours;
      if (h == null) return null;
      return HitView.of(
        h,
        team[h.attacker],
        foes,
        t.foeBefore,
        t.foeMid,
        lead: lead,
        color: color,
        onRecord: onRecord == null ? null : record,
      );
    case ArenaSide.mate:
      final h = t.turn.mate;
      if (h == null || h.attacker >= mates.length) return null;
      return HitView.of(h, mates[h.attacker], foes, t.foeMid, t.foeAfter, onRecord: onRecord == null ? null : record);
    case ArenaSide.theirs:
      final h = t.turn.theirs;
      if (h == null) return null;
      return HitView(
        card: foes[h.attacker],
        scale: h.scale,
        targets: [
          for (final (i, s) in h.strikes.indexed)
            if (s != null) (card: team[i], strike: s, before: t.teamBefore[i], after: t.teamAfter[i], hp: h.maxHp[i]),
          for (final (i, s) in h.mateStrikes.indexed)
            if (s != null && i < mates.length)
              (card: mates[i], strike: s, before: t.mateBefore[i], after: t.mateAfter[i], hp: h.maxHp[team.length + i]),
        ],
      );
  }
}

/// [spare] = 못 끝냈을 때 치는 턴도 뒤에 붙인다 ([MzPlan.spareTurns])
List<ArenaTurn> arenaTurns(MzPlan plan, int foes, {int mates = 0, bool spare = false, bool isSpare = false}) {
  var foe = List<double>.filled(foes, 1), team = List<double>.filled(plan.team.length, 1);
  var mate = List<double>.filled(mates, 1);
  int? last, lastMate;
  final out = <ArenaTurn>[];
  for (final t in plan.turns) {
    final mid = t.ours?.left ?? foe, after = t.mate?.left ?? mid, ours = t.theirs?.left ?? team;
    final left = t.theirs?.mateLeft ?? const <double>[], mateNow = left.length == mates ? left : mate;
    out.add(
      ArenaTurn(
        turn: t,
        foeBefore: foe,
        foeMid: mid,
        foeAfter: after,
        teamBefore: team,
        teamAfter: ours,
        mateBefore: mate,
        mateAfter: mateNow,
        resting: last == t.ours?.attacker ? null : last,
        mateResting: lastMate == t.mate?.attacker ? null : lastMate,
        spare: isSpare,
      ),
    );
    foe = after;
    team = ours;
    mate = mateNow;
    last = t.ours?.attacker;
    lastMate = t.mate?.attacker;
  }
  if (spare) {
    for (final (b, i) in plan.spareTurns) {
      out.add(arenaTurns(b, foes, mates: mates, isSpare: true)[i]);
    }
  }
  return out;
}

// ── RB-9a 턴 고르기 ────────────────────────────────────────────────────────────────

class TurnTabs extends StatelessWidget {
  const TurnTabs({
    super.key,
    required this.plan,
    required this.teamCards,
    required this.turn,
    required this.onPick,
    this.mateCards = const [],
    this.pics = true,
  });
  final MzPlan plan;
  final List<TagCard> teamCards, mateCards;

  /// 치는 태그 그림 — 바로 위에 같은 그림이 크게 있으면(폰 배틀 추천) 글자만
  final bool pics;

  /// 지금 보는 턴 (0부터)
  final int turn;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      children: [
        for (final (i, (t, spare)) in [
          for (final t in plan.turns) (t, false),
          for (final (b, k) in plan.spareTurns) (b.turns[k], true),
        ].indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: _tab(i, t, spare))],
      ],
    ),
  );

  /// [spare] = 앞 턴에 못 끝냈을 때 치는 턴 — 주황
  Widget _tab(int i, MzTurn t, bool spare) {
    final on = i == turn;
    final color = spare ? spareColor : Gp.accent;
    final who = [
      if (t.ours case final h?) teamCards[h.attacker],
      if (t.mate case final h?) ?mateCards.elementAtOrNull(h.attacker),
    ];
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: ValueKey('battle-turn-${t.turn}'),
        borderRadius: BorderRadius.circular(Gp.rSmall),
        onTap: () => onPick(i),
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: on ? color : Gp.line, width: 2)),
          ),
          child: Column(
            children: [
              if (pics)
                SizedBox(
                  height: 38,
                  child: Opacity(
                    opacity: on ? 1 : 0.45,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [for (final c in who) Flexible(child: AppImage(c.image, fit: BoxFit.contain))],
                    ),
                  ),
                ),
              SizedBox(height: pics ? 4 : 8),
              Text(
                trf('{n}턴', {'n': '${t.turn}'}),
                style: TextStyle(
                  fontSize: Gp.t14,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                  color: on || spare ? color : Gp.muted,
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

// ── RB-9b 대전 ────────────────────────────────────────────────────────────────────

class ArenaPager extends StatefulWidget {
  const ArenaPager({
    super.key,
    required this.plan,
    required this.foeCards,
    required this.teamCards,
    required this.mateCards,
    required this.turn,
    required this.onTurn,
    required this.onRecord,
    required this.onCard,
    this.duo = false,
  });
  final MzPlan plan;

  /// 둘이서 (보스 하나 vs 두 사람)
  final bool duo;

  /// 엔진 칸 순서의 상대 · 우리 · 같이 하는 사람
  final List<TagCard> foeCards, teamCards, mateCards;
  final int turn;
  final ValueChanged<int> onTurn;

  /// 상대 HP 막대 누르기 → 실제 결과 적기
  final void Function(TagCard foe, double before, double after) onRecord;

  /// 카드 누르기 (상대 카드인가)
  final void Function(TagCard card, bool foe) onCard;

  /// 피해 풀이 열기 (깎인 % 누르기)
  void why(BuildContext context, ArenaTurn t, ArenaSide who) {
    final h = arenaHit(t, who, foes: foeCards, team: teamCards, mates: mateCards, onRecord: onRecord);
    if (h != null) showHitWhy(context, [h]);
  }

  @override
  State<ArenaPager> createState() => _ArenaPagerState();
}

class _ArenaPagerState extends State<ArenaPager> {
  late final PageController _pages = PageController(initialPage: widget.turn);

  /// 손으로 넘기는 중이 아니라 탭으로 옮기는 중 (지나가는 턴을 고른 것으로 치지 않게)
  bool _moving = false;

  @override
  void didUpdateWidget(ArenaPager old) {
    super.didUpdateWidget(old);
    if (old.turn == widget.turn || !_pages.hasClients || widget.turn == _pages.page?.round()) return;
    _moving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      _pages
          .animateToPage(widget.turn, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic)
          .whenComplete(() => _moving = false);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final turns = arenaTurns(widget.plan, widget.foeCards.length, mates: widget.mateCards.length, spare: true);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: LayoutBuilder(
        builder: (context, box) {
          final d = _Dims.of(box, foes: widget.foeCards, ours: widget.teamCards);
          final duo = widget.duo ? _DuoDims.of(box, widget) : null;
          return SizedBox(
            height: duo?.height ?? d.height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Gp.radius),
              child: PageView.builder(
                key: const Key('battle-arena'),
                controller: _pages,
                itemCount: turns.length,
                onPageChanged: (i) {
                  if (!_moving) widget.onTurn(i);
                },
                itemBuilder: (context, i) => duo == null
                    ? _Arena(data: turns[i], dims: d, widget: widget)
                    : _DuoArena(data: turns[i], dims: duo, widget: widget),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 칸 크기 — 너비(와 정해진 높이)에 맞춰 한 번 정해 모든 턴이 같은 높이가 되게
class _Dims {
  const _Dims({required this.foe, required this.us, required this.foeRow, required this.usRow});

  /// 보통 카드 너비 · 줄 높이 (위 · 아래)
  final double foe, us, foeRow, usRow;

  static const pad = 12.0, gap = 8.0, big = 1.45, bar = 22.0, inner = 42.0;
  static const _ratio = 169 / 300; // 태그 사진 한 벌: 가로 300×169 · 세로 169×300

  static bool wide(TagCard c) => (c.grade ?? 0) >= 5; // ★5 · ★6 은 가로 태그

  /// 카드 그림 크기 — 세로 태그는 폭이 좁으니 조금 크게
  static Size pic(TagCard c, double unit, {required bool at}) {
    if (wide(c)) {
      final w = unit * (at ? big : 1);
      return Size(w, w * _ratio);
    }
    final h = unit * (at ? 1.12 : 0.88);
    return Size(h * _ratio, h);
  }

  static double _row(List<TagCard> cards) => cards.any((c) => !wide(c)) ? 1.12 : big * _ratio;

  static _Dims of(BoxConstraints box, {required List<TagCard> foes, required List<TagCard> ours}) {
    double byWidth(int n) => (box.maxWidth - pad * 2 - gap * (n - 1)) / (n - 1 + big);
    final fr = _row(foes), ur = _row(ours);
    final cap = box.hasBoundedHeight ? 200.0 : 120.0; // 높이가 정해진 자리는 아래에서 높이로 줄인다
    var f = math.min(cap, byWidth(foes.length)), u = math.min(cap, byWidth(ours.length));
    if (box.hasBoundedHeight) {
      // 반쯤 접은 화면의 위 절반 — 높이에도 맞춘다
      final room = math.max(40.0, (box.maxHeight - 2 * (pad + bar + inner)) / 2);
      f = math.min(f, room / fr);
      u = math.min(u, room / ur);
    }
    return _Dims(foe: f, us: u, foeRow: f * fr, usRow: u * ur);
  }

  double get foeSide => pad + bar + foeRow + inner;
  double get usSide => pad + bar + usRow + inner;
  double get height => foeSide + usSide;
}

/// 한쪽 바탕 — 그 편 색이 위 → 아래로 옅어지거나 짙어진다
class _Field extends StatelessWidget {
  const _Field(this.height, this.color, this.top, this.bottom);
  final double height, top, bottom;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Color tint(double a) => Color.alphaBlend(color.withValues(alpha: a), Gp.bg);
    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint(top), tint(bottom)],
        ),
      ),
    );
  }
}

class _Arena extends StatelessWidget {
  const _Arena({required this.data, required this.dims, required this.widget});
  final ArenaTurn data;
  final _Dims dims;
  final ArenaPager widget;

  @override
  Widget build(BuildContext context) {
    final t = data.turn;
    final ours = t.ours, theirs = t.theirs;
    return Semantics(
      container: true,
      label: joinDot([
        trf('{n}턴', {'n': '${t.turn}'}),
        t.usFirst ? tr('우리 선공') : tr('상대 선공'),
      ]),
      child: Stack(
        key: ValueKey('battle-arena-${t.turn}'),
        children: [
          Column(children: [_Field(dims.foeSide, Gp.sideFoe, 0.45, 0.14), _Field(dims.usSide, Gp.sideUs, 0.15, 0.5)]),
          Positioned(
            left: 0,
            right: 0,
            top: dims.foeSide - 20,
            height: 40,
            child: CustomPaint(painter: _ZigPainter(t.usFirst ? Gp.sideUs : Gp.sideFoe)),
          ),
          Positioned(
            left: _Dims.pad,
            right: _Dims.pad,
            top: _Dims.pad,
            child: _row([
              for (final (i, c) in widget.foeCards.indexed)
                _ArenaCard(
                  key: theirs?.attacker == i ? ValueKey('battle-turn-${t.turn}-theirs') : null,
                  card: c,
                  unit: dims.foe,
                  rowHeight: dims.foeRow,
                  foe: true,
                  glow: theirs?.attacker == i ? Gp.sideFoe : null,
                  before: data.foeBefore[i],
                  after: data.foeAfter[i],
                  barKey: ValueKey('battle-turn-${t.turn}-ours-hit-$i'),
                  onCard: () => widget.onCard(c, true),
                  onBar: ours == null ? null : () => widget.onRecord(c, data.foeBefore[i], data.foeMid[i]),
                  hits: [
                    if (ours != null)
                      _HitBadge(
                        type: ours.move.type,
                        missed: ours.missed,
                        lost: ours.raw(i),
                        hp: ours.maxHp[i],
                        onTap: () => widget.why(context, data, ArenaSide.ours),
                      ),
                  ],
                ),
            ]),
          ),
          Positioned(
            left: _Dims.pad,
            right: _Dims.pad,
            bottom: _Dims.pad,
            child: _row([
              for (final (i, c) in widget.teamCards.indexed)
                _ArenaCard(
                  key: ours?.attacker == i ? ValueKey('battle-turn-${t.turn}-ours') : null,
                  card: c,
                  unit: dims.us,
                  rowHeight: dims.usRow,
                  foe: false,
                  glow: ours?.attacker == i ? Gp.sideUs : null,
                  gimmick: ours?.attacker == i && ours?.gimmick != null ? c.battle?.gimmick : null,
                  resting: data.resting == i,
                  before: data.teamBefore[i],
                  after: data.teamAfter[i],
                  onCard: () => widget.onCard(c, false),
                  hits: [
                    if (theirs != null)
                      _HitBadge(
                        type: theirs.move.type,
                        missed: theirs.missed,
                        lost: theirs.raw(i),
                        hp: theirs.maxHp[i],
                        onTap: () => widget.why(context, data, ArenaSide.theirs),
                      ),
                  ],
                ),
            ]),
          ),
        ],
      ),
    );
  }

  static Widget _row(List<Widget> cards) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, c) in cards.indexed) ...[if (i > 0) const SizedBox(width: _Dims.gap), c],
    ],
  );
}

/// 카드 하나 — 바깥쪽에 HP 막대, 가운데 줄 쪽에 맞은 표시. 치는 카드는 크게 + 그 편 색으로 번진다
class _ArenaCard extends StatelessWidget {
  const _ArenaCard({
    super.key,
    required this.card,
    required this.unit,
    required this.rowHeight,
    required this.foe,
    required this.onCard,
    this.glow,
    this.gimmick,
    this.resting = false,
    required this.before,
    required this.after,
    this.hits = const [],
    this.barKey,
    this.onBar,
  });
  final TagCard card;
  final double unit, rowHeight;
  final bool foe, resting;
  final Color? glow;
  final String? gimmick;

  /// 남은 HP 0–1 (턴 시작 → 끝)
  final double before, after;
  final List<_HitBadge> hits;
  final Key? barKey;
  final VoidCallback onCard;
  final VoidCallback? onBar;

  @override
  Widget build(BuildContext context) {
    final at = glow != null;
    final width = unit * (at ? _Dims.big : 1);
    final size = _Dims.pic(card, unit, at: at);
    final shown = [
      for (final h in hits)
        if (h.lost > 0.005 || h.missed) h,
    ];
    final pic = SizedBox(
      width: width,
      // 상대 쪽은 맞은 표시까지 눌리게 가운데 줄까지 자리를 함께 잡는다
      height: rowHeight + (foe ? _Dims.inner : 0),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: foe ? Alignment.topCenter : Alignment.bottomCenter,
        children: [
          _Pic(
            card,
            size: size,
            onTap: onCard,
            before: before,
            after: after,
            glow: glow,
            gimmick: gimmick,
            resting: resting,
          ),
          if (shown.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              top: foe ? size.height - 10 : null,
              bottom: foe ? null : size.height - 10,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, h) in shown.indexed) ...[if (i > 0) const SizedBox(width: 4), h],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    final bar = _HpBar(
      key: barKey,
      name: card.name,
      before: before,
      after: after,
      width: width,
      outside: foe ? Alignment.topCenter : Alignment.bottomCenter,
      onTap: onBar,
    );
    return SizedBox(
      width: width,
      child: Column(mainAxisSize: MainAxisSize.min, children: foe ? [bar, pic] : [pic, bar]),
    );
  }
}

/// HP 막대 + 누르는 자리 ([outside] = 막대를 자리의 어느 끝에 붙일까)
class _HpBar extends StatelessWidget {
  const _HpBar({
    super.key,
    required this.name,
    required this.before,
    required this.after,
    required this.width,
    this.height = 12,
    this.space = _Dims.bar,
    this.outside = Alignment.bottomCenter,
    this.onTap,
  });
  final String name;
  final double before, after, width, height, space;
  final Alignment outside;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: '$name HP ${(after * 100).round()}%',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: space,
        width: width,
        child: Align(
          alignment: outside,
          child: CustomPaint(
            size: Size(width, height),
            painter: HpBarPainter(before: before, after: after),
          ),
        ),
      ),
    ),
  );
}

/// 태그 그림 — 치는 카드는 편 색으로 번지고, 쓰러지면 ✕, 쉬면 달, 켠 기믹은 왼쪽 아래
class _Pic extends StatelessWidget {
  const _Pic(
    this.card, {
    required this.size,
    required this.onTap,
    required this.before,
    required this.after,
    this.glow,
    this.gimmick,
    this.resting = false,
  });
  final TagCard card;
  final Size size;
  final VoidCallback onTap;
  final double before, after;
  final Color? glow;
  final String? gimmick;
  final bool resting;

  static const _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final gone = before <= 0; // 앞 턴에 이미 쓰러짐
    final image = AppImage(card.image, fit: BoxFit.contain);
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          if (glow case final c?)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7, tileMode: TileMode.decal),
              child: ColorFiltered(colorFilter: ColorFilter.mode(c, BlendMode.srcIn), child: image),
            ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Semantics(
              button: true,
              label: card.name,
              child: gone
                  ? Opacity(
                      opacity: 0.3,
                      child: ColorFiltered(colorFilter: _grey, child: image),
                    )
                  : Opacity(opacity: resting ? 0.55 : 1, child: image),
            ),
          ),
          if (after <= 0)
            IgnorePointer(
              child: Center(
                child: Icon(
                  Icons.close,
                  size: math.min(size.shortestSide, 56),
                  color: Gp.hpLow,
                  semanticLabel: tr('기절'),
                ),
              ),
            ),
          if (resting && !gone)
            Positioned(
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Gp.scrim,
                    borderRadius: BorderRadius.circular(Gp.rSmall),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.bedtime, size: Gp.iXS, color: Colors.white),
                ),
              ),
            ),
          if (gimmick case final g?)
            if (gimmickIcon(g, size: 26) case final icon?) Positioned(left: -4, bottom: -4, child: icon),
        ],
      ),
    );
  }
}

// ── RB-9d 둘이서 ──────────────────────────────────────────────────────────────────

/// 둘이서 화면 크기 — 모든 턴이 같은 높이. 높이가 정해진 자리(반쯤 접은 화면)면 통째로 줄인다
class _DuoDims {
  const _DuoDims({required this.width, required this.boss, required this.unit, required this.row, required this.scale});

  /// 그림을 그리는 너비 · 보스 그림 · 치는 카드 너비 · 치는 카드 줄 높이 · 줄이는 배율
  final double width, unit, row, scale;
  final Size boss;

  static const small = 0.42; // 안 치는 카드 = 치는 카드의 이만큼

  static _DuoDims of(BoxConstraints box, ArenaPager w) {
    final width = math.min(box.maxWidth, 520.0);
    final unit = math.min(150.0, width / 2 - 34);
    final cards = [...w.teamCards, ...w.mateCards];
    final row = cards.any((c) => !_Dims.wide(c)) ? unit * 0.78 : unit * _Dims._ratio;
    final boss = w.foeCards.firstOrNull;
    final size = boss == null || _Dims.wide(boss)
        ? Size(math.min(190, width * 0.5), math.min(190, width * 0.5) * _Dims._ratio)
        : const Size(120 * _Dims._ratio, 120);
    final d = _DuoDims(width: width, boss: size, unit: unit, row: row, scale: 1);
    final k = box.hasBoundedHeight ? math.min(1.0, box.maxHeight / d.height) : 1.0;
    return _DuoDims(width: width, boss: size, unit: unit, row: row, scale: k);
  }

  /// 안 치는 카드 줄 높이 (그림 + 막대)
  double get smallRow => row * small / 0.78 + 14;
  double get top => 12 + 24 + boss.height + 72;
  double get bottom => 40 + row + 20 + 10 + smallRow + 12;
  double get full => top + bottom;
  double get height => full * scale;

  /// 카드 그림 크기 ([k] = 치는 카드의 몇 배)
  Size pic(TagCard c, double k) {
    if (_Dims.wide(c)) return Size(unit * k, unit * k * _Dims._ratio);
    final h = unit * 0.78 * k;
    return Size(h * _Dims._ratio, h);
  }
}

class _DuoArena extends StatelessWidget {
  const _DuoArena({required this.data, required this.dims, required this.widget});
  final ArenaTurn data;
  final _DuoDims dims;
  final ArenaPager widget;

  @override
  Widget build(BuildContext context) {
    final t = data.turn;
    final boss = widget.foeCards.firstOrNull;
    if (boss == null) return const SizedBox.shrink();
    final hits = [(t.ours, data.foeBefore[0], data.foeMid[0]), (t.mate, data.foeMid[0], data.foeAfter[0])];
    final body = SizedBox(
      width: dims.width,
      height: dims.full,
      child: Stack(
        key: ValueKey('battle-arena-${t.turn}'),
        children: [
          Column(
            children: [
              _Field(dims.top, Gp.sideFoe, 0.45, 0.14),
              Row(
                children: [
                  Expanded(child: _Field(dims.bottom, Gp.sideUs, 0.15, 0.5)),
                  Container(width: 3, height: dims.bottom, color: Gp.hpTrack),
                  Expanded(child: _Field(dims.bottom, Gp.star, 0.12, 0.45)),
                ],
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: dims.top - 20,
            height: 40,
            child: CustomPaint(painter: _ZigPainter(t.usFirst ? Gp.sideUs : Gp.sideFoe)),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Column(
              children: [
                _HpBar(
                  key: ValueKey('battle-turn-${t.turn}-ours-hit-0'),
                  name: boss.name,
                  before: data.foeBefore[0],
                  after: data.foeAfter[0],
                  width: dims.width - 24,
                  height: 15,
                  space: 24,
                  outside: Alignment.topCenter,
                  onTap: t.ours == null ? null : () => widget.onRecord(boss, data.foeBefore[0], data.foeMid[0]),
                ),
                _Pic(
                  boss,
                  size: dims.boss,
                  onTap: () => widget.onCard(boss, true),
                  before: data.foeBefore[0],
                  after: data.foeAfter[0],
                  glow: t.theirs == null ? null : Gp.sideFoe,
                ),
                const SizedBox(height: 4),
                // 왼쪽 = 내가 깎은 것, 오른쪽 = 같이 하는 사람이 깎은 것
                Row(
                  children: [
                    for (final (i, (h, before, after)) in hits.indexed)
                      Expanded(
                        child: Center(
                          child: h == null || before - after <= 0.005
                              ? const SizedBox(height: 28)
                              : _HitBadge(
                                  key: ValueKey('battle-turn-${t.turn}-${i == 0 ? 'ours' : 'mate'}-badge'),
                                  type: h.move.type,
                                  missed: h.missed,
                                  lost: h.raw(0),
                                  hp: h.maxHp[0],
                                  onTap: () => widget.why(context, data, i == 0 ? ArenaSide.ours : ArenaSide.mate),
                                ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: Row(
              children: [
                Expanded(
                  child: _side(
                    context,
                    widget.teamCards,
                    t.ours,
                    data.teamBefore,
                    data.teamAfter,
                    data.resting,
                    Gp.sideUs,
                    'ours',
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: widget.mateCards.isEmpty
                      ? Icon(Icons.person_add_alt, size: Gp.iXL, color: Gp.star, semanticLabel: tr('파트너'))
                      : _side(
                          context,
                          widget.mateCards,
                          t.mate,
                          data.mateBefore,
                          data.mateAfter,
                          data.mateResting,
                          Gp.star,
                          'mate',
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: joinDot([
        trf('{n}턴', {'n': '${t.turn}'}),
        t.usFirst ? tr('우리 선공') : tr('상대 선공'),
      ]),
      child: ColoredBox(
        color: Gp.bg,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            // 화면보다 좁게 그려질 때도 제 모서리로 (꺾은줄이 밖으로 나오지 않게)
            child: ClipRRect(borderRadius: BorderRadius.circular(Gp.radius), child: body),
          ),
        ),
      ),
    );
  }

  /// 한 사람 쪽 — 이번에 치는 카드 크게, 나머지는 아래에 작게
  Widget _side(
    BuildContext context,
    List<TagCard> cards,
    MzHit? hit,
    List<double> before,
    List<double> after,
    int? resting,
    Color glow,
    String who,
  ) {
    final t = data.turn;
    final foeType = t.theirs?.move.type;
    final at = hit?.attacker;
    _Pic pic(int i, double k) => _Pic(
      cards[i],
      size: dims.pic(cards[i], k),
      onTap: () => widget.onCard(cards[i], false),
      before: before[i],
      after: after[i],
      glow: at == i ? glow : null,
      gimmick: at == i && hit?.gimmick != null ? cards[i].battle?.gimmick : null,
      resting: resting == i,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: dims.row + 20,
          child: at == null
              ? null
              : Column(
                  key: ValueKey('battle-turn-${t.turn}-$who'),
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        pic(at, 1),
                        if (foeType != null && before[at] - after[at] > 0.005)
                          Positioned(
                            bottom: dims.pic(cards[at], 1).height - 8,
                            child: _HitBadge(
                              type: foeType,
                              lost: who == 'mate'
                                  ? (t.theirs!.mateStrikes[at]?.damage ?? 0) * t.theirs!.scale
                                  : t.theirs!.raw(at),
                              hp: t.theirs!.maxHp[who == 'mate' ? widget.teamCards.length + at : at],
                              onTap: () => widget.why(context, data, ArenaSide.theirs),
                            ),
                          ),
                      ],
                    ),
                    _HpBar(name: cards[at].name, before: before[at], after: after[at], width: dims.unit, space: 18),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: dims.smallRow,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < cards.length; i++)
                if (i != at)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        pic(i, _DuoDims.small),
                        _HpBar(
                          name: cards[i].name,
                          before: before[i],
                          after: after[i],
                          width: dims.unit * _DuoDims.small,
                          height: 8,
                          space: 13,
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 맞은 표시 — 친 기술의 타입 그림 + 깎인 HP · % (바탕 = 그 타입 색)
class _HitBadge extends StatelessWidget {
  const _HitBadge({
    super.key,
    required this.type,
    required this.lost,
    required this.hp,
    this.missed = false,
    this.onTap,
  });
  final bool missed;
  final String type;

  /// 준 피해(남은 HP 로 자르지 않음) · 가득 찬 HP → 크게 = 피해, 작게 = %
  final double lost, hp;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 32,
      padding: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(
        color: typeColor(type, onWhiteText: true),
        borderRadius: BorderRadius.circular(Gp.rSmall),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(Gp.rSmall), child: typeIcon(type, size: 32)),
          const SizedBox(width: 6),
          if (missed)
            Text(
              tr('명중 실패'),
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Colors.white),
            )
          else
            DamageText(hp: lost, share: hp <= 0 ? 0 : lost / hp, color: Colors.white),
        ],
      ),
    ),
  );
}

/// HP 막대 — 검은 틀, 남은 HP 색 · 이번에 깎인 만큼 흰 빗금 · 그 앞에 깎인 만큼은 검정
class HpBarPainter extends CustomPainter {
  HpBarPainter({required this.before, required this.after});
  final double before, after;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      Paint()..color = Gp.hpTrack,
    );
    final inner = (Offset.zero & size).deflate(2);
    final a = inner.left + inner.width * after.clamp(0.0, 1.0), b = inner.left + inner.width * before.clamp(0.0, 1.0);
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(inner, const Radius.circular(2)))
      ..drawRect(Rect.fromLTRB(inner.left, inner.top, a, inner.bottom), Paint()..color = HpRing.colorOf(after));
    if (b > a) {
      final lost = Rect.fromLTRB(a, inner.top, b, inner.bottom);
      canvas
        ..clipRect(lost)
        ..drawRect(lost, Paint()..color = const Color(0xFF9A9A9A));
      final line = Paint()
        ..color = Colors.white
        ..strokeWidth = 3;
      for (var x = a - inner.height; x < b + inner.height; x += 6) {
        canvas.drawLine(Offset(x, inner.bottom + 1), Offset(x + inner.height * 0.6, inner.top - 1), line);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(HpBarPainter old) => old.before != before || old.after != after;
}

/// 가운데 꺾은줄 (먼저 치는 쪽 색)
class _ZigPainter extends CustomPainter {
  _ZigPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(-8, h * 0.8)
      ..lineTo(w * 0.34, h * 0.2)
      ..lineTo(w * 0.66, h * 0.8)
      ..lineTo(w + 8, h * 0.2);
    Paint p(Color c, double s) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s
      ..color = c;
    canvas
      ..drawPath(path, p(Gp.hpTrack, 11))
      ..drawPath(path, p(color, 7));
  }

  @override
  bool shouldRepaint(_ZigPainter old) => old.color != color;
}

/// 몇 번째 턴을 보고 있나 (점)
class TurnDots extends StatelessWidget {
  const TurnDots({super.key, required this.count, required this.at});
  final int count, at;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == at ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == at ? Gp.accent : Gp.ghost, borderRadius: BorderRadius.circular(3)),
          ),
      ],
    ),
  );
}

// ── RB-9c 룰렛 ────────────────────────────────────────────────────────────────────

/// 이 턴에 나온 공격 룰렛 칸 — 기계의 룰렛 칸 모양 그대로: 가장 작은 칸 = 하늘색 원, 사이 = 주황 원,
/// 가장 큰 칸 = 빨간 별 (공식 플레이 방법 「공격 룰렛」 그림). 바탕 · 고른 표시는 앱의 다른 칸과 같다.
/// 오른쪽 끝 = 서포트 포켓몬 그림을 두른 확률 고리 + 「1/3」 (누르면 무슨 뜻인지).
/// [big] = 반쯤 접은 화면의 아래 절반
class RouletteBar extends StatelessWidget {
  const RouletteBar({
    super.key,
    required this.turn,
    required this.values,
    required this.picked,
    required this.support,
    required this.onPick,
    this.supportImage = '',
    this.chance = 0,
    this.big = false,
  });

  /// 턴 (1부터)
  final int turn;

  /// 작은 칸부터
  final List<int> values;
  final int? picked;

  /// 서포트 확률 글 (1/3) · 서포트 티켓 그림 · 확률
  final String support, supportImage;
  final double chance;
  final ValueChanged<int> onPick;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final height = big ? 84.0 : 60.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Gp.radius),
              child: ColoredBox(
                color: Gp.soft,
                child: SizedBox(
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Row(children: [for (final (i, v) in values.indexed) Expanded(child: _cell(i, v, height))]),
                  ),
                ),
              ),
            ),
          ),
          if (support.isNotEmpty) ...[
            const SizedBox(width: 10),
            Tooltip(
              message: trf('서포트 출현 확률 {p}', {'p': support}),
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 3),
              child: SizedBox(
                height: height,
                child: Column(
                  children: [
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(
                          foregroundPainter: _SupportPainter(chance),
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: ClipOval(
                              child: supportImage.isEmpty
                                  ? Icon(Icons.support_outlined, size: Gp.iM, color: Gp.muted)
                                  // 티켓 왼쪽의 포켓몬 얼굴만 크게 (오른쪽은 QR · 글자)
                                  : FittedBox(
                                      fit: BoxFit.cover,
                                      clipBehavior: Clip.hardEdge,
                                      child: ClipRect(
                                        child: Align(
                                          alignment: const Alignment(-0.62, 0),
                                          widthFactor: 0.5,
                                          heightFactor: 0.5,
                                          child: SizedBox.square(
                                            dimension: 120,
                                            child: AppImage(supportImage, fit: BoxFit.cover),
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      key: ValueKey('battle-support-chance-$turn'),
                      support,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: big ? Gp.t16 : Gp.t12,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: Gp.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cell(int i, int v, double height) {
    final on = picked == v;
    final top = i == values.length - 1 && values.length > 1;
    return Semantics(
      button: true,
      selected: on,
      label: '+$v',
      child: GestureDetector(
        key: ValueKey('battle-roulette-$turn-$v'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onPick(v),
        child: Opacity(
          opacity: picked == null || on ? 1 : 0.45,
          child: Container(
            decoration: on
                ? BoxDecoration(
                    color: Gp.bg,
                    borderRadius: BorderRadius.circular(Gp.radius - 2),
                    border: Border.all(color: Gp.accent, width: 2),
                  )
                : null,
            child: CustomPaint(
              painter: _PipPainter(
                value: v,
                color: top
                    ? Gp.wheelHigh
                    : i == 0
                    ? Gp.wheelLow
                    : Gp.wheelMid,
                burst: top,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 이 턴 우리 공격이 빗나갔나 · 급소에 맞았나 — 룰렛 아래 두 칸. 켜면 남은 턴을 다시 짠다
class LuckBar extends StatelessWidget {
  const LuckBar({super.key, required this.turn, required this.missed, required this.crit, required this.onPick});

  /// 턴 (1부터)
  final int turn;
  final bool missed, crit;

  /// 0 = 빗나감 · [mzCrit] = 급소 (켠 칸을 다시 누르면 꺼진다)
  final ValueChanged<double> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
    child: Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
      child: Row(
        children: [
          Expanded(child: _cell('miss', tr('명중 실패'), missed, 0)),
          Expanded(child: _cell('crit', '${tr('급소')} ×${mzCrit.round()}', crit, mzCrit)),
        ],
      ),
    ),
  );

  Widget _cell(String key, String label, bool on, double value) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      key: ValueKey('battle-$key-$turn'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(value),
      child: Container(
        alignment: Alignment.center,
        decoration: on
            ? BoxDecoration(
                color: Gp.bg,
                borderRadius: BorderRadius.circular(Gp.radius - 2),
                border: Border.all(color: Gp.accent, width: 2),
              )
            : null,
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: Gp.t14,
            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            color: on ? Gp.accent : Gp.ink,
          ),
        ),
      ),
    ),
  );
}

/// 룰렛 칸 하나 (순위 줄 · 고르는 줄) — 10 까지 작은 칸, 70 은 별 모양
class RouletteCoin extends StatelessWidget {
  const RouletteCoin(this.value, {super.key, this.size = 24});
  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '+$value',
    child: CustomPaint(
      size: Size.square(size),
      painter: _PipPainter(
        value: value,
        color: value >= 70 ? Gp.wheelHigh : (value <= 10 ? Gp.wheelLow : Gp.wheelMid),
        burst: value >= 70,
        inset: const Offset(2, 2),
      ),
    ),
  );
}

/// 룰렛 칸 하나 — 색 원(또는 별) 위에 흰 숫자 · 검은 테두리
class _PipPainter extends CustomPainter {
  const _PipPainter({required this.value, required this.color, required this.burst, this.inset = const Offset(4, 12)});
  final int value;
  final Color color;
  final bool burst;

  /// 칸 둘레에 비워 두는 만큼 (가로 · 세로)
  final Offset inset;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width - inset.dx, size.height - inset.dy) / 2;
    final fill = Paint()..color = color;
    if (burst) {
      const points = 12;
      final path = Path();
      for (var i = 0; i < points * 2; i++) {
        final a = -math.pi / 2 + i * math.pi / points;
        final p = c + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r * 1.1 : r * 0.88);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path..close(), fill);
    } else {
      canvas.drawCircle(c, r * 0.94, fill);
    }
    for (final stroke in [true, false]) {
      final text = TextPainter(
        text: TextSpan(
          text: '$value',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: r * 1.02,
            height: 1,
            fontWeight: FontWeight.w900,
            foreground: Paint()
              ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
              ..strokeWidth = r * 0.24
              ..strokeJoin = StrokeJoin.round
              ..color = stroke ? Gp.hpTrack : Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_PipPainter old) => old.value != value || old.color != color || old.burst != burst;
}

/// 서포트 룰렛 — 검은 고리에서 서포트가 걸리는 만큼 노랑 (공식 「서포트 룰렛」 그림)
class _SupportPainter extends CustomPainter {
  const _SupportPainter(this.chance);
  final double chance;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const w = 5.0;
    final r = size.width / 2 - w / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = Colors.black;
    canvas.drawCircle(c, r, ring);
    final sweep = 2 * math.pi * chance.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2 - sweep / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w - 2
        ..color = Gp.wheelSupport,
    );
  }

  @override
  bool shouldRepaint(_SupportPainter old) => old.chance != chance;
}

// ── RB-20 맨 위 줄 ─────────────────────────────────────────────────────────────────

/// 내려 읽는 동안 맨 위에 붙는 줄 — 왼쪽 상대, 오른쪽 고른 조합
class PinBar extends StatelessWidget {
  const PinBar({
    super.key,
    required this.foes,
    required this.team,
    required this.lead,
    required this.onFoes,
    required this.onTeam,
    required this.onStep,
  });
  final List<TagCard> foes, team;

  /// 순위 숫자 · 내 3장 사람 그림
  final Widget lead;
  final VoidCallback onFoes, onTeam;

  /// 옆으로 밀기 → 다음(1) · 앞(-1) 조합
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
    decoration: BoxDecoration(
      color: Gp.bg,
      border: Border(bottom: BorderSide(color: Gp.line, width: 0.5)),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 10,
          child: _box(key: const Key('battle-pin-foes'), tip: tr('상대'), color: Gp.sideFoe, onTap: onFoes, cards: foes),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 13,
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 120) onStep(v < 0 ? 1 : -1);
            },
            child: _box(
              key: const Key('battle-pin-team'),
              tip: tr('추천'),
              color: Gp.sideUs,
              onTap: onTeam,
              cards: team,
              lead: lead,
              trail: Icon(Icons.expand_more, size: Gp.iM, color: Gp.accent),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _box({
    required Key key,
    required String tip,
    required Color color,
    required VoidCallback onTap,
    required List<TagCard> cards,
    Widget? lead,
    Widget? trail,
  }) => Semantics(
    button: true,
    label: tip,
    child: Material(
      color: Color.alphaBlend(color.withValues(alpha: 0.13), Gp.bg),
      borderRadius: BorderRadius.circular(Gp.radius),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Row(
            children: [
              ?lead,
              for (final c in cards)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: SizedBox(height: 34, child: AppImage(c.image, fit: BoxFit.contain)),
                  ),
                ),
              ?trail,
            ],
          ),
        ),
      ),
    ),
  );
}

// ── RB-21 기록 버튼 ────────────────────────────────────────────────────────────────

/// 화면 아래 붙박이 — 아직이면 「이 판 기록」(주 버튼), 저장했으면 초록 테두리 ✓ + 상대 + 「볼 적기 ›」
class RecordBar extends StatelessWidget {
  const RecordBar({super.key, required this.saved, required this.foes, required this.onSave, required this.onBall});
  final bool saved;
  final List<TagCard> foes;
  final VoidCallback onSave, onBall;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, MediaQuery.paddingOf(context).bottom + 10),
    decoration: BoxDecoration(
      color: Gp.bg,
      border: Border(top: BorderSide(color: Gp.line, width: 0.5)),
    ),
    child: !saved
        ? GradientButton(
            key: const Key('battle-save'),
            height: 52,
            label: tr('이 판 기록'),
            icon: SizedBox.square(dimension: 24, child: AppImage(MzBall.monster.icon, fit: BoxFit.contain)),
            onPressed: onSave,
          )
        : Material(
            color: Gp.bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Gp.radius),
              side: BorderSide(color: Gp.own, width: 1.5),
            ),
            child: InkWell(
              key: const Key('battle-log'),
              borderRadius: BorderRadius.circular(Gp.radius),
              onTap: onBall,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: _done()),
                ),
              ),
            ),
          ),
  );

  List<Widget> _done() => [
    Icon(Icons.check, color: Gp.own, semanticLabel: tr('배틀 기록에 저장했어요')),
    const SizedBox(width: 8),
    for (final c in foes)
      Padding(
        padding: const EdgeInsets.only(right: 4),
        child: SizedBox(width: 44, height: 34, child: AppImage(c.image, fit: BoxFit.contain)),
      ),
    Expanded(
      child: Text(
        tr('볼 기록'),
        textAlign: TextAlign.end,
        style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.own),
      ),
    ),
    Icon(Icons.chevron_right, color: Gp.own),
  ];
}
