// 화면 R-HT: 하트 모음 — 메자스타 태그에 단 하트(호감도 1 ~ 3) 단계마다 몇 장인지, 그 단계의 태그 그림 · 이름.
// 2026-12-26 주인: 하트 3단계 · 하트 1개 · 2개 · 3개가 각각 몇 장인지 보는 화면. 배틀 추천 「하트」 가 같은 하트를 쓴다.
// 2026-12-27 주인: 단계마다 여러 장을 한 번에 추가 · 고른 태그를 다른 단계로 · 단계 안 순서(배틀 추천이 이 순서로) ·
//   구매함이 아닌 태그에 장바구니 · 같이 쓰는 도감이면 나 · 상대 · 둘 (상대 하트는 보기만).
//
// ┌──────── 디자인 가이드 대응표: R-HT 하트 모음 ────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명            │ 비즈니스 명칭(한글)                     │ 원칙(P번호) │
// │ HT-1  │ _LevelTile × 3            │ 단계 밑줄 탭: ♥♥♥ n · ♥♥ n · ♥ n (누르면 그 단계) │ P02         │
// │ HT-2  │ SliverGrid TagCell        │ 그 단계 태그 그림 · 이름 (누르면 태그 상세)    │ P01         │
// │ HT-3  │ _AddTile                  │ 추가 — 여러 장 고르기 (HeartPickScreen)         │ P01         │
// │ HT-4  │ HeartBulkBar              │ 고른 태그 → 다른 단계 · 하트 삭제               │ P05         │
// │ HT-5  │ SliverReorderableList     │ 순서 — 끌어서 단계 안 차례                      │ P05         │
// │ HT-6  │ HeartWhoTabs              │ 나 · 상대 · 둘 다 (같이 쓰는 도감)              │ P02         │
// │ HT-7  │ AppBar 팔레트             │ 하트 모양 (R-HS, r_heart_style_screen.dart)     │ P05         │
// │ HT-8  │ UnderlineTab × 3          │ 하트 · 뽑기 추천 · 목표 (뒤 둘은 RankScreen.only)  │ P04         │
// └────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../marks.dart';
import '../models.dart' show CollectStatus;
import '../sync/books_service.dart' show SharedBook;
import '../theme.dart';
import '../widgets.dart';
import 'r_heart_parts.dart';
import 'r_heart_style_screen.dart' show openHeartStyle;
import 'r_mezastar_screen.dart' show TagCell, TagFilter, showTagFilter, showTagSheet;
import 'r_mezastar_tools.dart' show MzData, loadMzData;
import 'r_rank_screen.dart' show RankScreen, RankTab, rankActions;

/// 한 단계 안 차례: 정한 순서 → 번호
List<TagCard> heartOrdered(Iterable<TagCard> cards, UserStore store) {
  final list = cards.toList();
  int rank(TagCard c) => store.tagHeartRank[c.tagId] ?? 1 << 30;
  list.sort((a, b) {
    final d = rank(a).compareTo(rank(b));
    return d != 0 ? d : a.number.compareTo(b.number);
  });
  return list;
}

class HeartScreen extends StatefulWidget {
  const HeartScreen({super.key});

  @override
  State<HeartScreen> createState() => _HeartScreenState();
}

enum _Mode { view, select, order }

class _HeartScreenState extends State<HeartScreen> {
  late final Future<MzData> _data = loadMzData();

  /// 고른 단계 (3 · 2 · 1)
  int _level = maxTagHearts;
  HeartWho _who = HeartWho.me;
  _Mode _mode = _Mode.view;

  /// HT-8 위 탭: null = 하트, 뽑기 추천 · 목표
  RankTab? _tab;

  /// 여러 장 고르기 중 고른 태그 (인쇄 id)
  final Set<String> _picked = {};

  void _setMode(_Mode m) => setState(() {
    _mode = m; // STATE: 보기 · 고르기 · 순서
    _picked.clear();
  });

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final book = heartBook(context);
    final who = book == null ? HeartWho.me : _who;
    final mine = who == HeartWho.me;
    return PopScope(
      canPop: _mode == _Mode.view,
      onPopInvokedWithResult: (did, _) {
        if (!did) _setMode(_Mode.view);
      },
      child: Scaffold(
        appBar: stageAppBar(
          leading: _mode == _Mode.view
              ? null
              : IconButton(
                  key: const ValueKey('heart-mode-close'),
                  tooltip: tr('닫기'),
                  icon: const Icon(Icons.close),
                  onPressed: () => _setMode(_Mode.view),
                ),
          title: BarTitle(switch (_mode) {
            _Mode.select => trf('{n}개', {'n': '${_picked.length}'}),
            _Mode.order => tr('순서'),
            _Mode.view => tr('하트'),
          }),
          actions: [
            if (_tab case final tab?)
              FutureBuilder(
                future: _data,
                builder: (context, s) => Row(children: rankActions(context, s.data, tab)),
              ),
            if (_mode == _Mode.view && _tab == null)
              IconButton(
                key: const ValueKey('heart-style'),
                tooltip: tr('하트 모양'),
                icon: const Icon(Icons.palette_outlined),
                onPressed: () => openHeartStyle(context),
              ),
            if (_mode == _Mode.view && _tab == null && mine) ...[
              IconButton(
                key: const ValueKey('heart-order'),
                tooltip: tr('순서'),
                icon: const Icon(Icons.swap_vert),
                onPressed: () => _setMode(_Mode.order),
              ),
              IconButton(
                key: const ValueKey('heart-select'),
                tooltip: tr('선택'),
                icon: const Icon(Icons.checklist),
                onPressed: () => _setMode(_Mode.select),
              ),
            ],
            const SizedBox(width: 6),
          ],
        ),
        bottomNavigationBar: _mode == _Mode.select
            ? HeartBulkBar(
                count: _picked.length,
                except: _level,
                onPick: (n) {
                  applyHearts(context, _picked, n);
                  _setMode(_Mode.view);
                },
              )
            : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_mode == _Mode.view)
              StageBand(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      for (final t in [null, RankTab.pull, RankTab.goal])
                        UnderlineTab(
                          key: ValueKey('heart-tab-${t?.name ?? 'heart'}'),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          label: tr(t?.label ?? '하트'),
                          selected: _tab == t,
                          onTap: () => setState(() => _tab = t), // STATE: 하트 · 뽑기 추천 · 목표
                        ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: _tab != null
                  ? RankScreen.only(_tab!, key: ValueKey('heart-rank-${_tab!.name}'))
                  : FutureBuilder<MzData>(
                      future: _data,
                      builder: (context, snap) {
                        final data = snap.data;
                        if (data == null) return Center(child: MiniSpinner());
                        return _body(context, data, store, book, who);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, MzData data, UserStore store, SharedBook? book, HeartWho who) {
    final hearts = heartsFor(store, book, who);
    final theirs = book?.friendHearts ?? const <String, int>{};
    final both = who == HeartWho.both;
    // 단계 → 태그 (둘 다는 단계 없이 합이 큰 순)
    final byLevel = <int, List<TagCard>>{};
    for (final MapEntry(key: tag, value: n) in hearts.entries) {
      if (data.byTag[tag] case final c?) (byLevel[both ? 0 : n] ??= []).add(c);
    }
    final List<TagCard> cards;
    if (both) {
      cards = (byLevel[0] ?? [])
        ..sort((a, b) {
          final d = (hearts[b.tagId] ?? 0).compareTo(hearts[a.tagId] ?? 0);
          return d != 0 ? d : a.number.compareTo(b.number);
        });
    } else {
      cards = heartOrdered(byLevel[_level] ?? const [], store);
    }
    final pad = const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24);
    return CustomScrollView(
      slivers: [
        if (book != null && _mode == _Mode.view)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
            sliver: SliverToBoxAdapter(
              child: HeartWhoTabs(
                book: book,
                who: who,
                labels: true,
                onPick: (w) => setState(() => _who = w), // STATE: 누구 하트
              ),
            ),
          ),
        if (!both)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter - 6, 8, Gp.gutter, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  for (var n = maxTagHearts; n >= 1; n--) ...[
                    Flexible(
                      child: _LevelTile(
                        key: ValueKey('heart-level-$n'),
                        level: n,
                        count: byLevel[n]?.length ?? 0,
                        selected: _level == n,
                        friend: who == HeartWho.friend,
                        onTap: () => setState(() {
                          _level = n; // STATE: 고른 하트 단계 · 고른 태그는 비움
                          _picked.clear();
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (_mode == _Mode.order)
          SliverPadding(
            padding: pad,
            sliver: SliverReorderableList(
              itemCount: cards.length,
              onReorderItem: (from, to) {
                final ids = [for (final c in cards) c.id];
                ids.insert(to, ids.removeAt(from));
                store.setTagHeartOrder(ids); // STATE: 단계 안 순서
              },
              itemBuilder: (context, i) => ThumbRow(
                key: ValueKey('heart-row-${cards[i].tagId}'),
                image: cards[i].image,
                title: cards[i].name,
                subtitle: cards[i].number,
                size: 48,
                padding: const EdgeInsets.symmetric(vertical: 4),
                onTap: () {},
                trailing: ReorderableDragStartListener(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle, color: Gp.muted),
                  ),
                ),
              ),
            ),
          )
        else ...[
          SliverPadding(
            padding: pad,
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 118,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.66,
              ),
              itemCount: cards.length + (who == HeartWho.me && _mode == _Mode.view ? 1 : 0),
              itemBuilder: (context, i) {
                if (who == HeartWho.me && _mode == _Mode.view) {
                  if (i == 0) return _AddTile(onTap: () => _add(context, data, store));
                  i--;
                }
                final c = cards[i];
                final picking = _mode == _Mode.select;
                return TagCell(
                  key: ValueKey('heart-tag-${c.tagId}'),
                  card: c,
                  status: store.tagStatus(c.id),
                  selected: picking ? _picked.contains(c.id) : null,
                  friendHeart: theirs[c.tagId] ?? 0,
                  unownedMark: true,
                  onTap: picking
                      ? () => setState(() => _picked.contains(c.id) ? _picked.remove(c.id) : _picked.add(c.id))
                      : () => showTagSheet(context, c, book: data.kr),
                  onLongPress: who == HeartWho.me && !picking
                      ? () => setState(() {
                          _mode = _Mode.select; // STATE: 길게 누르면 그 태그부터 고르기
                          _picked
                            ..clear()
                            ..add(c.id);
                        })
                      : null,
                );
              },
            ),
          ),
          if (cards.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
                child: Text(
                  who == HeartWho.me ? tr('추가를 누르거나 태그 상세에서 하트를 달면 여기에 모여요.') : tr('이 단계의 태그가 없어요'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _add(BuildContext context, MzData data, UserStore store) async {
    final level = _level;
    final ids = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => HeartPickScreen(level: level, data: data),
      ),
    );
    if (ids == null || ids.isEmpty || !context.mounted) return;
    applyHearts(context, ids, level);
  }
}

/// HT-1 단계 탭 — 하트 그림 + 장 수 + 고른 것만 밑줄
class _LevelTile extends StatelessWidget {
  const _LevelTile({
    super.key,
    required this.level,
    required this.count,
    required this.selected,
    required this.onTap,
    this.friend = false,
  });
  final int level, count;
  final bool selected, friend;
  final VoidCallback onTap;

  // 상자 대신 밑줄 탭 (♥♥♥ 5 · ♥♥ 0 · ♥ 0) — 도감 작은 탭 줄과 같은 모양 (2026-12-28 주인)
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: trf('하트 {n}', {'n': '$level'}),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: selected ? 1 : 0.45,
                    child: HeartLevel(level, size: 14, compact: true, friend: friend),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: Gp.t14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? Gp.ink : Gp.faint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              TabLine(on: selected, width: 28),
            ],
          ),
        ),
      ),
    ),
  );
}

/// HT-3 추가 칸 — 회색 + 칸 (앱 전체 빈 칸과 같은 모양)
class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('추가'),
    // 빈 칸은 앱 전체 한 모양: 회색 바탕 · 테두리 없음 · 회색 + · 글자 없음 (순위 상대 칸과 같게, 2026-12-28)
    child: AspectRatio(
      aspectRatio: 1 / 1.15,
      child: Material(
        color: Gp.soft,
        borderRadius: BorderRadius.circular(Gp.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('heart-add'),
          onTap: onTap,
          child: Icon(Icons.add, size: 28, color: Gp.muted),
        ),
      ),
    ),
  );
}

/// R-HT2 하트 추가 — 여러 장 고르기. 처음엔 구매함만 (배틀 추천 「하트」 가 구매함에서 고른다).
/// 이미 이 단계인 태그는 빼고, 다른 단계 태그는 지금 하트를 보여 준다 (고르면 이 단계로 옮겨진다).
class HeartPickScreen extends StatefulWidget {
  const HeartPickScreen({super.key, required this.level, required this.data});
  final int level;
  final MzData data;

  @override
  State<HeartPickScreen> createState() => _HeartPickScreenState();
}

class _HeartPickScreenState extends State<HeartPickScreen> {
  final Set<String> _picked = {};
  String _query = '';
  bool _ownedOnly = true;
  TagFilter _filter = TagFilter();

  /// 태그마다 한 장 (한국 인쇄 먼저 · 도감 차례)
  late final List<TagCard> _all = () {
    final seen = <String>{};
    return [
      for (final b in [widget.data.kr, ...widget.data.others])
        for (final c in b.cards)
          if (seen.add(c.tagId)) c,
    ];
  }();

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final cards = [
      for (final c in _all)
        if (store.tagHeart(c.id) != widget.level &&
            (!_ownedOnly || store.tagStatus(c.id) == CollectStatus.owned) &&
            c.matches(_query) &&
            _filter.hit(c, store.tagStatus(c.id)))
          c,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [HeartLevel(widget.level, size: 18, compact: true), const SizedBox(width: 6), BarTitle(tr('추가'))],
        ),
      ),
      bottomNavigationBar: Material(
        color: Gp.panel,
        child: SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Gp.line)),
            ),
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 8),
            child: Row(
              children: [
                Text(
                  trf('{n}개', {'n': '${_picked.length}'}),
                  style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
                ),
                const Spacer(),
                FilledButton(
                  key: const ValueKey('heart-pick-done'),
                  onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, {..._picked}),
                  child: Text(tr('추가')),
                ),
              ],
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
              child: GpSearchBar(
                hint: tr('이름 · 번호 검색'),
                onChanged: (v) => setState(() => _query = v.trim()), // STATE: 찾기
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter - 8, 4, Gp.gutter - 4, 4),
              child: Row(
                children: [
                  TextButton.icon(
                    key: const ValueKey('heart-pick-owned'),
                    onPressed: () => setState(() => _ownedOnly = !_ownedOnly), // STATE: 구매함만
                    icon: OwnedIcon(filled: _ownedOnly, color: _ownedOnly ? Gp.own : Gp.muted),
                    label: Text(
                      tr('구매함'),
                      style: TextStyle(
                        color: _ownedOnly ? Gp.own : Gp.muted,
                        fontWeight: _ownedOnly ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilterButton(
                    count: _filter.count,
                    onTap: () async {
                      final f = await showTagFilter(
                        context,
                        cards: _all,
                        status: store.tagStatus,
                        initial: _filter,
                        sets: widget.data.kr.sets,
                      );
                      if (f != null) setState(() => _filter = f); // STATE: 필터
                    },
                  ),
                ],
              ),
            ),
          ),
          if (cards.isEmpty)
            SliverToBoxAdapter(
              child: EmptyView(icon: Icons.search_off, message: tr('이 조건의 태그가 없어요')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 24),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 118,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.66,
                ),
                itemCount: cards.length,
                itemBuilder: (context, i) {
                  final c = cards[i];
                  return TagCell(
                    key: ValueKey('heart-pick-${c.tagId}'),
                    card: c,
                    status: store.tagStatus(c.id),
                    selected: _picked.contains(c.id),
                    onTap: () => setState(() => _picked.contains(c.id) ? _picked.remove(c.id) : _picked.add(c.id)),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
