// 순위(r_rank_screen) 의 조각 — 계산 돌리기 · 그림 칸 · 결과 표시 · 상대 상세 · 뽑기 상세. 시트 둘(공격 순서 · 한 방 풀이)은 r_rank_sheets.dart.
// 누르는 규칙(주인 2026-12-13): 목록의 줄 → 여기 상세, 상세 안의 그림 → 도감 상세(좋아요 · 구매함), 빨간 숫자 → 한 방 풀이.
//
// ┌──────── 디자인 가이드 대응표: R-K 순위 상세 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명     │ 비즈니스 명칭(한글)                                   │ 원칙(P번호) │
// │ RK-7  │ FoeDetail         │ 상대 상세: 약한 · 버티는 타입 · 계산(HP ÷ 3장 평균 = n번) · 카운터 / 리본 = 내 태그 조합들(배틀 추천과 같은 목록) · 추천 │ P10 · P06 │
// │ RK-10 │ PullDetail        │ 이 태그가 있으면 새로 이기는 상대                        │ P06 · P10 │
// └─────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../data/user_store.dart' show UserStore;
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_rank.dart';
import '../marks.dart';
import '../models.dart' show CollectStatus;
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_parts.dart' show BattlePic, RankNum, WinTag, turnsOf;
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter, showTagSheet, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart';
import 'r_rank_sheets.dart';

const rankHeadPad = EdgeInsets.fromLTRB(Gp.gutter, 16, 6, 8);

/// 계산 — 조합을 많이 해 봐서 다른 isolate 에서 돈다. 테스트는 같은 isolate 에서 바로
@visibleForTesting
bool rankInline = false;

Future<R> _run<M, R>(R Function(M) f, M m) => rankInline ? Future.value(f(m)) : compute(f, m);

typedef _Job = (List<MzFighter> foes, List<MzFighter> own, List<MzFighter> others, MzRules rules);

List<MzWall> _walls(_Job j) => wallRank(j.$1, j.$2, scale: j.$4.scale);
List<MzGoalPlan> _goals(_Job j) => goalPlans(j.$1, j.$2, j.$3, rules: j.$4);
List<MzPull> _pulls(_Job j) => pullRank(j.$1, j.$2, j.$3, rules: j.$4);
List<MzPlan> _plans(_Job j) => soloPlans(j.$2, j.$1.first, rules: j.$4);

/// 순위 화면과 상세가 같이 보는 것 — 켠 탄의 태그, 내 태그, 배틀 추천에 남긴 조건
class RankPool {
  RankPool(this.data, this.cards, UserStore store) : mine = data.mine(store.tagOwned) {
    final m = store.mzBattle;
    filter = TagFilter.fromJson(m['pool']);
    team = [
      for (final c in mine)
        if (filter.hit(c, store.tagStatus(c.id))) c,
    ];
    final same = m['same'];
    rules = MzRules(
      first: MzFirst.values.where((f) => f.name == m['first']).firstOrNull ?? MzFirst.speed,
      limit: MzLimit(maxSame: (same is int ? same : 1).clamp(1, 3), copies: mzCopiesOf(store), strict: true),
      scale: calibOf(m['calib']),
    );
    sig = _sigOf(cards, store);
  }
  final MzData data;

  /// 켠 탄의 태그 (배틀 수치가 있는 것만)
  final List<TagCard> cards;

  /// 내 태그 (어느 탄이든)
  final List<TagCard> mine;

  /// 싸움에 낼 내 태그 — 배틀 추천의 거르기([filter])를 같이 쓴다. 두 화면의 추천이 같아야 한다 (주인 2026-12-13)
  late final List<TagCard> team;
  late final TagFilter filter;
  late final MzRules rules;
  double get scale => rules.scale;

  late final List<MzFighter> fighters = [for (final c in cards) fighterOf(c)!];
  late final List<MzFighter> own = [for (final c in team) fighterOf(c)!];
  late final Set<String> ownIds = {for (final c in mine) c.tagId};
  late final List<MzFighter> others = [
    for (final f in fighters)
      if (!ownIds.contains(f.id)) f,
  ];

  TagCard cardOf(MzFighter f) => data.byTag[f.id]!;

  /// 구매함 · 장 수 · 거르기가 바뀌었으면 새로 — 상세를 열어 둔 채 도감 시트에서 구매함을 눌러도 추천이 따라오게
  RankPool fresh(UserStore store) => _sigOf(cards, store) == sig ? this : RankPool(data, cards, store);

  /// 이 값이 같으면 다시 계산하지 않는다
  late final String sig;

  static String _sigOf(List<TagCard> cards, UserStore store) {
    final m = store.mzBattle;
    final copies = mzCopiesOf(store).entries.map((e) => '${e.key}*${e.value}').toList()..sort();
    return [
      [for (final c in cards) c.tagId].join(',').hashCode,
      copies.join(','),
      m['first'],
      m['same'],
      m['pool'],
      calibOf(m['calib']).toStringAsFixed(3),
    ].join('|');
  }

  Future<List<MzWall>> walls() => _run(_walls, (fighters, fighters, const <MzFighter>[], rules));

  /// [foes] 마다 내 태그로 싸운 계획. [extra] = 없는 태그도 하나씩 더해 본다
  Future<List<MzGoalPlan>> goals(List<MzFighter> foes, {bool extra = true}) =>
      _run(_goals, (foes, own, extra ? others : const <MzFighter>[], rules));

  Future<List<MzPull>> pulls() => _run(_pulls, (
    [
      for (final f in fighters)
        if (f.grade >= 5) f,
    ],
    own,
    others,
    rules,
  ));

  /// 내 태그로 [foe] 하나와 싸우는 조합들 — 배틀 추천의 목록과 같다
  Future<List<MzPlan>> plans(MzFighter foe) => _run(_plans, ([foe], own, const <MzFighter>[], rules));
}

/// [sig] 가 바뀌면 다시 계산한다. 새 값이 올 때까지 앞 값을 그대로 보여 준다
class RankCalc<T> extends StatefulWidget {
  const RankCalc({super.key, required this.sig, required this.run, required this.builder});
  final String sig;
  final Future<T> Function() run;

  /// 값이 아직 없으면 null
  final Widget Function(BuildContext context, T? value) builder;

  @override
  State<RankCalc<T>> createState() => _RankCalcState<T>();
}

class _RankCalcState<T> extends State<RankCalc<T>> {
  T? _value;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(RankCalc<T> old) {
    super.didUpdateWidget(old);
    if (old.sig != widget.sig) _start();
  }

  Future<void> _start() async {
    final sig = widget.sig;
    final v = await widget.run();
    if (mounted && sig == widget.sig) setState(() => _value = v); // STATE: 계산 끝
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

// ── 작은 조각 ──────────────────────────────────────────────────────────────────────

/// 태그 그림 칸. [number] = 왼쪽 위 순위, [corner] = 오른쪽 위 표시, [missing] = 「없음」
class RankPic extends StatelessWidget {
  const RankPic(
    this.card, {
    super.key,
    this.width,
    required this.height,
    this.number,
    this.corner,
    this.missing = false,
    this.onTap,
  });
  final TagCard card;
  final double? width;
  final double height;
  final int? number;
  final Widget? corner;
  final bool missing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Gp.radius),
              child: ColoredBox(
                color: Gp.soft,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: AppImage(card.image, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
          if (number case final n?) Positioned(left: 0, top: 0, child: _RankNo(n)),
          if (corner != null) Positioned(right: 2, top: 2, child: corner!),
          if (missing)
            Positioned(
              left: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: Gp.danger, borderRadius: BorderRadius.circular(Gp.rSmall)),
                child: Text(
                  tr('없음'),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(fontSize: Gp.t11 - 1, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ),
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

/// 그림 왼쪽 위 순위 (1위 = 금색)
class _RankNo extends StatelessWidget {
  const _RankNo(this.n);
  final int n;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 22),
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: n == 1 ? Gp.star : Gp.accent,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(Gp.radius),
        bottomRight: Radius.circular(Gp.radius),
      ),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(
        '$n',
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: Gp.t12, height: 1, fontWeight: FontWeight.w800, color: Colors.white),
      ),
    ),
  );
}

/// 그림 위 둥근 표시 — ✓ 지금 내 태그로 이긴다 · ＋ 없는 태그
class RankDot extends StatelessWidget {
  const RankDot.ready({super.key}) : ready = true;
  const RankDot.plus({super.key}) : ready = false;
  final bool ready;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: ready ? tr('지금 내 태그로 이겨요') : tr('없는 태그'),
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(color: ready ? Gp.own : Gp.accent, shape: BoxShape.circle),
      child: Icon(ready ? Icons.check : Icons.add, size: 13, color: Colors.white),
    ),
  );
}

/// 화면에 쓰는 남은 HP — 올림 (조금이라도 남았으면 0 이 아니고, 배틀 추천의 ♥ 와 같은 값)
int rankHp(double v) => v <= 0 ? 0 : v.ceil();

/// 상대가 쓰러지면 깃발, 아니면 남은 HP
class RankLeft extends StatelessWidget {
  const RankLeft(this.left, {super.key, this.size = Gp.t19});
  final double left;
  final double size;

  @override
  Widget build(BuildContext context) => left <= 0
      ? Icon(Icons.flag_outlined, size: size + 6, color: Gp.own, semanticLabel: tr('이겨요'))
      : Text(
          '♥ ${rankHp(left)}',
          maxLines: 1,
          semanticsLabel: '${tr('남은 HP')} ${rankHp(left)}',
          style: TextStyle(fontSize: size, height: 1.1, fontWeight: FontWeight.w800, color: Gp.muted),
        );
}

/// 빨간 피해 숫자 — 누르면 한 방 풀이
class RankHit extends StatelessWidget {
  const RankHit(this.damage, {super.key, this.size = Gp.t19, this.onTap});
  final double damage;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '-${damage.round()}',
      maxLines: 1,
      style: TextStyle(
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w800,
        color: Gp.danger,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (onTap == null) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(Gp.rSmall),
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6), child: text),
    );
  }
}

/// 「8.4번」 — 큰 숫자 + 작은 말
class RankTimes extends StatelessWidget {
  const RankTimes(this.times, {super.key, this.size = Gp.t19});
  final double times;
  final double size;

  @override
  Widget build(BuildContext context) {
    final parts = tr('{times}번').split('{times}');
    final small = TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.accent);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: parts.first, style: small),
          TextSpan(
            text: times.toStringAsFixed(1),
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: Gp.accent),
          ),
          TextSpan(text: parts.last, style: small),
        ],
      ),
      maxLines: 1,
    );
  }
}

Widget rankStar(TagCard c) => Text(
  '★${c.grade ?? '?'}',
  style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.star),
);

Widget rankName(TagCard c) => Text(
  c.name,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
);

List<Widget> rankTypes(TagCard c, {double size = 20}) => [
  for (final t in c.types)
    Padding(
      padding: const EdgeInsets.only(right: 4),
      child: typeIcon(t, size: size),
    ),
];

/// 줄 사이 가는 선
Widget rankLine(Widget child) => DecoratedBox(
  decoration: BoxDecoration(
    border: Border(top: BorderSide(color: Gp.line, width: 0.5)),
  ),
  child: child,
);

TextStyle get rankSmall => TextStyle(fontSize: Gp.t12, color: Gp.muted);

Widget rankNum(String s, {Color? color, double size = Gp.t19}) => Text(
  s,
  maxLines: 1,
  style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color ?? Gp.ink),
);

/// 계산 칸 하나: 위 작은 이름 · 아래 값
Widget rankCell(Widget label, Widget value) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    SizedBox(height: 20, child: Center(child: label)),
    const SizedBox(height: 2),
    value,
  ],
);

Widget rankSign(String s) => Text(
  s,
  style: TextStyle(fontSize: Gp.t16, color: Gp.muted),
);

/// 구석 리본 단추 — 켜면 내 태그로
class RankMineButton extends StatelessWidget {
  const RankMineButton({super.key, required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ToolIcon(
    icon: on ? Icons.bookmark : Icons.bookmark_border,
    tip: tr('내 태그만'),
    color: on ? Gp.own : null,
    onTap: onTap,
  );
}

/// 상세를 시트로 (폰). 넓은 화면은 오른쪽 칸에 그대로 놓는다
Future<void> showRankSheet(BuildContext context, Widget child) => showGpSheet<void>(
  context,
  tall: true,
  builder: (sheet) => SizedBox(height: MediaQuery.sizeOf(sheet).height * 0.9, child: child),
);

void openRankTag(BuildContext context, RankPool pool, TagCard c) => showTagSheet(context, c, book: pool.data.kr);

/// 상세 맨 위: 큰 그림(누르면 도감) · 이름 · 타입 · HP · 방어 · 특방
class _DetailHead extends StatelessWidget {
  const _DetailHead({required this.pool, required this.card, this.trailing, this.corner});
  final RankPool pool;
  final TagCard card;
  final Widget? trailing, corner;

  @override
  Widget build(BuildContext context) {
    final b = card.battle!;
    final liked = Marks.of(context).store.tagStatus(card.id) == CollectStatus.wanted;
    Widget stat(String label, int v) => Padding(
      padding: const EdgeInsets.only(right: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: rankSmall),
          rankNum('$v'),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, 6, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RankPic(
            card,
            key: const Key('rank-detail-pic'),
            width: 138,
            height: 112,
            corner: corner,
            onTap: () => openRankTag(context, pool, card),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        card.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w700, color: Gp.ink),
                      ),
                    ),
                    if (liked) ...[const SizedBox(width: 6), LikedIcon()],
                  ],
                ),
                const SizedBox(height: 6),
                Row(children: [rankStar(card), const SizedBox(width: 6), ...rankTypes(card)]),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [stat('HP', b.hp), stat(tr('방어'), b.def), stat(tr('특방'), b.spd)]),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

// ── RK-7 상대 상세 ─────────────────────────────────────────────────────────────────

class FoeDetail extends StatefulWidget {
  const FoeDetail({super.key, required this.pool, required this.card, this.mine = false});
  final RankPool pool;
  final TagCard card;

  /// 처음부터 내 태그로 볼까 (목표 · 리본을 켠 방어 순위)
  final bool mine;

  @override
  State<FoeDetail> createState() => _FoeDetailState();
}

class _FoeDetailState extends State<FoeDetail> {
  late bool _mine = widget.mine;
  TagFilter _filter = TagFilter();

  late RankPool pool = widget.pool;
  late final MzFighter _foe = fighterOf(widget.card)!;

  @override
  Widget build(BuildContext context) {
    pool = widget.pool.fresh(Marks.of(context).store);
    return CustomScrollView(
      key: const Key('rank-foe-detail'),
      slivers: [
        SliverToBoxAdapter(
          child: _DetailHead(
            pool: pool,
            card: widget.card,
            trailing: RankMineButton(
              key: const Key('rank-detail-mine'),
              on: _mine,
              onTap: () => setState(() => _mine = !_mine), // STATE: 모든 태그 ↔ 내 태그로
            ),
          ),
        ),
        SliverToBoxAdapter(child: _types()),
        if (_mine) _mineSliver() else ..._allSlivers(context),
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 28)),
      ],
    );
  }

  /// 약한 타입 · 버티는 타입
  Widget _types() => Column(
    children: [
      SectionHeader(tr('타입'), padding: rankHeadPad),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: TypeMatch(_foe.types),
      ),
    ],
  );

  /// 모든 태그로: 계산(가장 센 3장) + 카운터
  List<Widget> _allSlivers(BuildContext context) {
    final blows = blowRank(
      [
        for (final f in pool.fighters)
          if (f.id != _foe.id) f,
      ],
      _foe,
      scale: pool.scale,
    );
    if (blows.isEmpty) return const [];
    final store = Marks.of(context).store;
    final wall = MzWall(_foe, blows.take(3).toList());
    final shown = [
      for (final b in blows)
        if (_filter.hit(pool.cardOf(b.by), store.tagStatus(pool.cardOf(b.by).id))) b,
    ];
    return [
      SliverToBoxAdapter(
        child: Column(
          children: [
            SectionHeader(tr('계산'), padding: rankHeadPad),
            _threePics([for (final b in wall.top) (pool.cardOf(b.by), b, () => _openBlow(context, b))]),
            Container(
              margin: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  rankCell(Text('HP', style: rankSmall), rankNum('${_foe.hp}')),
                  rankSign('÷'),
                  rankCell(Text(tr('3장 평균'), style: rankSmall), RankHit(wall.average)),
                  rankSign('='),
                  RankTimes(wall.times, size: 26),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
              child: SizedBox(
                width: double.infinity,
                height: 16,
                child: CustomPaint(painter: _ChopPainter(wall.times)),
              ),
            ),
          ],
        ),
      ),
      SliverToBoxAdapter(
        child: SectionHeader(
          tr('카운터'),
          padding: rankHeadPad,
          trailing: FilterButton(
            key: const Key('rank-counter-filter'),
            count: _filter.count,
            onTap: () async {
              final f = await showTagFilter(context, cards: pool.cards, status: store.tagStatus, initial: _filter);
              if (f != null && mounted) setState(() => _filter = f); // STATE: 카운터 거르기
            },
          ),
        ),
      ),
      if (shown.isEmpty) SliverToBoxAdapter(child: EmptyView(message: tr('맞는 태그 없음'))),
      SliverList.builder(itemCount: shown.length, itemBuilder: (context, i) => _counter(context, shown[i])),
    ];
  }

  Widget _counter(BuildContext context, MzBlow b) {
    final c = pool.cardOf(b.by);
    return rankLine(
      InkWell(
        key: ValueKey('rank-counter-${c.tagId}'),
        onTap: () => _openBlow(context, b),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 8),
          child: Row(
            children: [
              RankPic(
                c,
                width: 66,
                height: 50,
                missing: !pool.ownIds.contains(c.tagId),
                onTap: () => openRankTag(context, pool, c),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        rankStar(c),
                        const SizedBox(width: 6),
                        typeIcon(b.strike.move.type, size: 20),
                        const SizedBox(width: 6),
                        Expanded(child: rankName(c)),
                        RankHit(b.damage),
                      ],
                    ),
                    const SizedBox(height: 4),
                    CalcText(b.strike, scale: b.scale),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBlow(BuildContext context, MzBlow b) => showStrikeSheet(
    context,
    pool,
    by: pool.cardOf(b.by),
    foe: widget.card,
    strike: b.strike,
    scale: pool.scale,
    hp: _foe.hp.toDouble(),
  );

  /// 내 태그로: 싸우는 조합들(배틀 추천과 같은 목록) + 못 이기면 더하면 좋은 태그
  Widget _mineSliver() => RankCalc<(List<MzPlan>, MzGoalPlan)>(
    sig: pool.sig,
    run: () async => (await pool.plans(_foe), (await pool.goals([_foe])).first),
    builder: (context, v) {
      if (v == null) return SliverToBoxAdapter(child: rankBusy());
      final (plans, g) = v;
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: SectionHeader(tr('내 태그'), padding: rankHeadPad, trailing: _teamFilter(context)),
          ),
          if (plans.isEmpty)
            SliverToBoxAdapter(
              child: EmptyView(message: pool.mine.isEmpty ? tr('구매함에 메자스타 태그를 넣으면 추천해 드려요') : tr('맞는 태그 없음')),
            ),
          SliverList.builder(
            itemCount: plans.length,
            itemBuilder: (context, i) => RankPlanRow(
              key: ValueKey('rank-plan-$i'),
              pool: pool,
              rank: i + 1,
              plan: plans[i],
              onTap: () => showOrderSheet(context, pool, foe: widget.card, plan: plans[i]),
            ),
          ),
          if (g.more.isNotEmpty) SliverToBoxAdapter(child: SectionHeader(tr('추천'), padding: rankHeadPad)),
          SliverList.builder(
            itemCount: g.more.length,
            itemBuilder: (context, i) {
              final x = g.more[i], c = pool.cardOf(x.tag);
              return RankExtraRow(
                key: ValueKey('rank-more-${c.tagId}'),
                pool: pool,
                card: c,
                ready: x.ready,
                left: x.wins ? 0 : x.plan.topHp,
                below: _planSum(x.plan),
                onTap: () => showOrderSheet(context, pool, foe: widget.card, plan: x.plan, plus: c),
              );
            },
          ),
        ],
      );
    },
  );

  /// 배틀 추천과 같이 쓰는 태그 거르기 — 여기서 바꾸면 거기서도 바뀐다
  Widget _teamFilter(BuildContext context) {
    final store = Marks.read(context).store;
    return FilterButton(
      key: const Key('rank-team-filter'),
      count: pool.filter.count,
      onTap: () async {
        final f = await showTagFilter(
          context,
          cards: pool.mine,
          status: store.tagStatus,
          initial: pool.filter,
          sets: pool.data.kr.sets,
          gens: true,
        );
        if (f == null) return;
        store.setMzBattle({...store.mzBattle}..['pool'] = f.count > 0 ? f.toJson() : null);
      },
    );
  }

  /// 그림 3장 나란히 + 피해 + 계산식 — (그림, 한 방, 피해를 누르면)
  Widget _threePics(List<(TagCard, MzBlow, VoidCallback)> items) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: i >= items.length
                ? const SizedBox.shrink()
                : Column(
                    children: [
                      RankPic(items[i].$1, height: 78, onTap: () => openRankTag(context, pool, items[i].$1)),
                      const SizedBox(height: 2),
                      RankHit(items[i].$2.damage, onTap: items[i].$3),
                      CalcText(items[i].$2.strike, scale: items[i].$2.scale, align: TextAlign.center, size: Gp.t11),
                    ],
                  ),
          ),
        ],
      ],
    ),
  );
}

/// 총피해 + 턴마다 나눈 것
Widget _planSum(MzPlan p) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    TotalHit(p, size: Gp.t16),
    totalCalcText(p),
  ],
);

/// 조합 한 줄 (배틀 추천의 순위 줄과 같은 모양) — 순위 · 깃발 · 총피해, 태그 3장과 치는 턴, 턴마다 계산식. 누르면 순서
class RankPlanRow extends StatelessWidget {
  const RankPlanRow({super.key, required this.pool, required this.rank, required this.plan, required this.onTap});
  final RankPool pool;
  final int rank;
  final MzPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final turns = turnsOf(plan);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 3, Gp.gutter, 3),
      child: Material(
        color: Gp.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gp.radius),
          side: BorderSide(color: rank == 1 ? Gp.accent : Gp.line, width: rank == 1 ? 1.5 : 0.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Gp.radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [RankNum(rank), const SizedBox(width: 6), WinTag(plan), const Spacer(), TotalHit(plan)]),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final (i, f) in plan.team.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      BattlePic(
                        pool.cardOf(f),
                        size: 64,
                        turns: turns[i],
                        onTap: () => openRankTag(context, pool, pool.cardOf(f)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                for (final t in plan.turns)
                  if (t.ours case final h?)
                    if (h.strikes.first case final s?)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            SizedBox(width: 36, child: Text(trf('{n}턴', {'n': '${t.turn}'}), style: rankSmall)),
                            typeIcon(h.move.type, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: CalcText(s, scale: h.scale, bonus: h.bonus),
                            ),
                            RankHit(h.raw(0), size: Gp.t14),
                          ],
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 계산하는 동안
Widget rankBusy() => Padding(
  padding: const EdgeInsets.all(36),
  child: Center(child: MiniSpinner()),
);

/// HP 막대를 한 번 맞는 만큼씩 나눈 것 — 마지막 조각(모자란 한 번)은 노랑
class _ChopPainter extends CustomPainter {
  _ChopPainter(this.times);
  final double times;

  @override
  void paint(Canvas canvas, Size size) {
    if (!times.isFinite || times <= 0) return;
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)));
    final w = size.width / times;
    final n = times.ceil();
    for (var i = 0; i < n; i++) {
      final last = i == n - 1;
      final right = math.min(size.width, w * (i + 1)) - (last ? 0 : 2);
      canvas.drawRect(
        Rect.fromLTRB(w * i, 0, right, size.height),
        Paint()..color = last && times % 1 > 0.001 ? Gp.hpMid : Gp.hpHigh,
      );
    }
  }

  @override
  bool shouldRepaint(_ChopPainter old) => old.times != times;
}

/// 태그 하나 + 결과 — 그림(✓ = 지금 잡을 수 있음) · ★ 이름 · 총피해 · 깃발 또는 남은 HP
class RankExtraRow extends StatelessWidget {
  const RankExtraRow({
    super.key,
    required this.pool,
    required this.card,
    required this.ready,
    required this.left,
    required this.onTap,
    required this.below,
  });
  final RankPool pool;
  final TagCard card;

  /// 이름 아래 — 총피해 계산 또는 타입
  final Widget below;
  final bool ready;
  final double left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => rankLine(
    InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 8),
        child: Row(
          children: [
            RankPic(
              card,
              width: 70,
              height: 54,
              corner: ready ? const RankDot.ready() : null,
              onTap: () => openRankTag(context, pool, card),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      rankStar(card),
                      const SizedBox(width: 6),
                      Expanded(child: rankName(card)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  below,
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 62,
              child: Align(
                alignment: Alignment.centerRight,
                child: RankLeft(left, size: Gp.t16),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── RK-10 뽑기 추천 상세 ────────────────────────────────────────────────────────────

class PullDetail extends StatelessWidget {
  const PullDetail({super.key, required this.pool, required this.pull});
  final RankPool pool;
  final MzPull pull;

  @override
  Widget build(BuildContext context) {
    final card = pool.cardOf(pull.tag);
    return ListView.builder(
      key: const Key('rank-pull-detail'),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 28),
      itemCount: pull.beats.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) return _DetailHead(pool: pool, card: card, corner: pull.ready ? const RankDot.ready() : null);
        if (i == 1) {
          return SectionHeader(
            tr('상대'),
            padding: rankHeadPad.copyWith(right: Gp.gutter),
            trailing: rankNum('+${pull.beats.length}', color: Gp.own, size: 22),
          );
        }
        final foe = pull.beats[i - 2], c = pool.cardOf(foe);
        return RankExtraRow(
          key: ValueKey('rank-beat-${c.tagId}'),
          pool: pool,
          card: c,
          ready: false,
          below: Row(children: rankTypes(c)),
          left: 0,
          onTap: () {
            final p = plusPlan(pool.own, foe, pull.tag, rules: pool.rules);
            if (p != null) showOrderSheet(context, pool, foe: c, plan: p, plus: card);
          },
        );
      },
    );
  }
}
