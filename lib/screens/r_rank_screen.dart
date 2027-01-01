// 화면 R-K: 메자스타 순위 — 누가 가장 아프게 때리나(공격) · 누가 가장 안 쓰러지고 무엇으로 잡나(방어) ·
// 무엇을 먼저 뽑나(뽑기 추천) · 좋아요한 태그를 잡으려면 무엇이 있어야 하나(목표).
// 계산은 lib/logic/mezastar_rank.dart (배틀 추천과 같은 엔진, 비공식 추정), 상세 · 시트는 r_rank_parts.dart · r_rank_sheets.dart.
// 화면 상태(탭 · 끈 탄 · 룰렛 · 기믹 · 상대 · 리본)는 기기에 남긴다 (UserStore.mzRank).
// 폰 = 한 줄로, 넓은 화면 = 공격은 왼쪽 고르기 · 오른쪽 순위, 나머지는 왼쪽 목록 · 오른쪽 상세.
//
// ┌──────── 디자인 가이드 대응표: R-K 순위 ─────────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명     │ 비즈니스 명칭(한글)                                   │ 원칙(P번호) │
// │ RK-1  │ UnderlineTab ×4   │ 공격 · 방어 · 뽑기 추천 · 목표                          │ P04 │
// │ RK-2  │ _SetLogos         │ 탄 고르기: 공식 로고, 여러 개 (끈 탄은 흐리게)              │ P01 · P04 │
// │ RK-3  │ _AttackOptions    │ 상대(포켓몬 · 타입 · 상성 없음) · 룰렛(최소–최대) · 기믹 켜고 끄기  │ P04 · P01 │
// │ RK-4  │ _Podium · _BlowRow │ 공격 순위: 1–3위 크게, 그 아래 끝까지. 내려 읽으면 고른 것이 한 줄로 │ P06 · P10 │
// │ RK-5  │ _WallRow          │ 방어 순위: 3턴을 가장 잘 싸워도 많이 남는 상대부터 — 치는 순서 · 총피해 · 남은 HP / 리본 = 내 태그로 │ P06 · P10 │
// │ RK-11 │ IconButton ⚙      │ 배틀 추천과 같이 쓰는 싸움 조건 (r_battle_rules.dart)          │ P04 │
// │ RK-6  │ _PullRow · _GoalRow │ +n = 새로 이기는 상대 수 · 그 상대들, 그 아래 57 → 29 = 못 이겨도 크게 깎는 태그 / 목표마다 지금 남는 HP ＋ 한 장 → │ P06 · P10 │
// └────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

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
import 'r_battle_arena.dart' show RouletteCoin;
import 'r_battle_parts.dart' show WinTag, showWhySheet;
import 'r_battle_why.dart' show moveLabel;
import 'r_battle_rules.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_tag_facts.dart';
import 'r_rank_parts.dart';
import 'r_rank_sheets.dart';

enum RankTab {
  attack('공격'),
  defense('방어'),
  pull('뽑기 추천'),
  goal('목표');

  const RankTab(this.label);
  final String label;
}

class RankScreen extends StatefulWidget {
  const RankScreen({super.key});

  @override
  State<RankScreen> createState() => _RankScreenState();
}

class _RankScreenState extends State<RankScreen> {
  MzData? _data;
  RankTab _tab = RankTab.attack;

  /// 끈 탄 (켠 탄을 남기면 새 탄이 나왔을 때 꺼진 채로 보인다)
  final Set<String> _off = {};

  // 공격: 상대(포켓몬 또는 타입 둘까지) · 룰렛 · 켠 기믹
  TagCard? _foe;
  final List<String> _types = [];
  int _roll = mzRollMax;
  final Set<MzGimmick> _gims = {...mzGimmicks};

  /// 리본: 공격 = 내 태그만 보기, 방어 = 내 태그로 쳐 보기
  bool _mineAttack = false, _mineDefense = false;

  TagFilter _filter = TagFilter();
  bool _searching = false;
  String _q = '';
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  /// 뽑기 추천에서 새로 이기는 태그를 다 펼쳤나 (처음엔 [_fewWins] 줄)
  bool _moreWins = false;
  static const _fewWins = 8;

  /// 넓은 화면에서 고른 줄 (탭마다)
  final Map<RankTab, String> _sel = {};

  final _scroll = ScrollController();
  final _optionsKey = GlobalKey();

  /// 고르는 칸이 위로 다 지나갔나 → 한 줄로 붙인다
  final _pinned = ValueNotifier(false);

  RankPool? _pool;
  String _poolKey = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    loadMzData().then((d) {
      if (!mounted) return;
      setState(() {
        _data = d; // STATE: 도감 데이터 옴 → 지난번 상태 되살리기
        _restore(d);
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _scroll.dispose();
    _pinned.dispose();
    super.dispose();
  }

  void _onScroll() {
    final h = _optionsKey.currentContext?.size?.height;
    if (h != null) _pinned.value = _scroll.offset > h;
  }

  // ── 상태 남기기 · 되살리기 ──

  void _restore(MzData d) {
    final m = Marks.read(context).store.mzRank;
    List<String> strs(Object? v) => [if (v is List) ...v.whereType<String>()];
    _tab = RankTab.values.where((t) => t.name == m['tab']).firstOrNull ?? RankTab.attack;
    _off
      ..clear()
      ..addAll(strs(m['off']));
    _foe = d.byTag[m['foe']];
    if (_foe?.battle == null) _foe = null;
    _types
      ..clear()
      ..addAll(strs(m['types']).where(mzTypes.contains).take(2));
    final roll = m['roll'];
    _roll = roll is int && mzRolls.contains(roll) ? roll : mzRollMax;
    if (m['gims'] is List) {
      final on = strs(m['gims']);
      _gims.retainWhere((g) => on.contains(g.name));
    }
    _mineAttack = m['mine_attack'] == true;
    _mineDefense = m['mine_defense'] == true;
  }

  void _change(VoidCallback f) {
    setState(f); // STATE: 고른 것 바뀜 → 순위 다시
    Marks.read(context).store.setMzRank({
      if (_tab != RankTab.attack) 'tab': _tab.name,
      if (_off.isNotEmpty) 'off': [..._off],
      'foe': ?_foe?.tagId,
      if (_types.isNotEmpty) 'types': [..._types],
      if (_roll != mzRollMax) 'roll': _roll,
      if (_gims.length != mzGimmicks.length) 'gims': [for (final g in _gims) g.name],
      if (_mineAttack) 'mine_attack': true,
      if (_mineDefense) 'mine_defense': true,
    });
  }

  // ── 데이터 ──

  /// 고를 수 있는 탄 — 배틀 수치가 있는 태그가 든 것
  List<TagSet> _sets(MzData d) => [
    for (final s in d.kr.sets)
      if (!s.extra && d.battleFoes.any((c) => c.setIds.contains(s.id))) s,
  ];

  List<TagCard> _cardsIn(MzData d, Iterable<TagSet> sets) {
    final ids = {for (final s in sets) s.id};
    return [
      for (final c in d.battleFoes)
        if (c.setIds.any(ids.contains)) c,
    ];
  }

  List<TagSet> _onSets(MzData d) {
    final all = _sets(d);
    final on = [
      for (final s in all)
        if (!_off.contains(s.id)) s,
    ];
    return on.isEmpty ? all : on;
  }

  RankPool _poolOf(MzData d, UserStore store) {
    final on = _onSets(d), key = [for (final s in on) s.id].join(',');
    if (_pool == null || key != _poolKey) {
      _poolKey = key;
      return _pool = RankPool(d, _cardsIn(d, on), store);
    }
    return _pool = _pool!.fresh(store);
  }

  bool _shows(TagCard c, UserStore store) => c.matches(_q) && _filter.hit(c, store.tagStatus(c.id));

  // ── 화면 ──

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final store = Marks.of(context).store;
    final plain =
        MzShared.of(store.mzBattle).isDefault &&
        !store.tagGoneHidden &&
        TagFilter.fromJson(store.mzBattle['pool']).count == 0;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(tr('순위')),
        actions: [
          // RK-11 배틀 추천과 같이 쓰는 조건 — 처음 값이 아니면 파랑
          if (d != null)
            IconButton(
              key: const Key('rank-settings'),
              tooltip: tr('설정'),
              icon: Icon(Icons.settings_outlined, color: plain ? Gp.muted : Gp.accent),
              onPressed: () => openSharedRules(context, d),
            ),
          IconButton(
            key: const Key('rank-help'),
            tooltip: tr('도움말'),
            icon: Icon(Icons.help_outline, color: Gp.muted),
            onPressed: () => showWhySheet(context, _help(), title: tr(_tab.label)),
          ),
        ],
      ),
      body: d == null
          ? rankBusy()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final t in RankTab.values)
                          UnderlineTab(
                            key: ValueKey('rank-tab-${t.name}'),
                            label: tr(t.label),
                            selected: _tab == t,
                            onTap: () => _pickTab(t),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: _body(d)),
              ],
            ),
    );
  }

  void _pickTab(RankTab t) {
    if (t == _tab) return;
    _closeSearch();
    _filter = TagFilter();
    _pinned.value = false;
    _change(() => _tab = t);
  }

  void _closeSearch() {
    _ctrl.clear();
    _q = '';
    _searching = false;
  }

  List<String> _help() => switch (_tab) {
    RankTab.attack => [tr('고른 룰렛 칸이 없는 태그는 그보다 작은 칸으로 계산해요'), tr('포켓몬을 안 고르면 ★5 · ★6 보통 방어로 계산해요'), tr('비공식 추정이에요')],
    RankTab.defense => [tr('위에 있는 상대는 3턴을 가장 잘 싸워도 HP 가 많이 남아요'), tr('리본을 켜면 내 태그로 3턴 싸운 결과예요'), tr('비공식 추정이에요')],
    RankTab.pull => [
      tr('+n = 이 태그가 있으면 새로 이기는 ★5 · ★6 상대 수'),
      tr('57 → 29 = 아직 못 이기지만 남는 HP 가 이만큼 줄어요'),
      tr('초록 깃발 = 지금 내 태그로 이길 수 있는 태그'),
      tr('비공식 추정이에요'),
    ],
    RankTab.goal => [
      tr('좋아요를 누른 태그가 여기에 모여요'),
      tr('♥ n = 지금 내 태그로 싸우면 남는 HP'),
      tr('＋ = 있으면 좋은 태그 — 지금 잡을 수 있는 것(초록 깃발)이 먼저예요'),
      tr('이겨도 볼에 따라 못 잡을 수 있어요'),
      tr('비공식 추정이에요'),
    ],
  };

  Widget _body(MzData d) {
    final store = Marks.of(context).store;
    final pool = _poolOf(d, store);
    final wide = isSplitWidth(context);
    return switch (_tab) {
      RankTab.attack => _attack(d, pool, store, wide),
      RankTab.defense => _defense(d, pool, store, wide),
      RankTab.pull => _pull(d, pool, store, wide),
      RankTab.goal => _goal(d, pool, store, wide),
    };
  }

  Widget _logos(MzData d) => _SetLogos(
    sets: _sets(d),
    on: {for (final s in _onSets(d)) s.id},
    onTap: (id) {
      final on = {for (final s in _onSets(d)) s.id};
      if (on.length == 1 && on.contains(id)) return; // 하나는 남긴다
      _change(() => on.contains(id) ? _off.add(id) : _off.remove(id));
    },
  );

  Widget _list(List<Widget> slivers, {ScrollController? controller}) => CustomScrollView(
    key: PageStorageKey('rank-list-${_tab.name}'),
    controller: controller,
    slivers: [
      ...slivers,
      SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 32)),
    ],
  );

  Widget _box(Widget w) => SliverToBoxAdapter(child: w);

  /// 순위 머리: 🔍 · 리본 · 필터. 찾는 동안은 검색창 (태그 도감과 같은 방식)
  Widget _head(RankPool pool, UserStore store, {required bool mine, required VoidCallback onMine}) {
    final close = ToolIcon(
      key: const Key('rank-search-toggle'),
      icon: _searching ? Icons.close : Icons.search,
      tip: _searching ? tr('검색 종료') : tr('검색'),
      onTap: () {
        setState(() => _searching ? _closeSearch() : _searching = true); // STATE: 🔍 펼치기 · ✕ 닫기
        if (_searching) WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
      },
    );
    if (_searching) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, 6, 8),
        child: Row(
          children: [
            Expanded(
              child: GpSearchBar(
                controller: _ctrl,
                focusNode: _focus,
                hint: tr('이름 · 번호 검색'),
                onChanged: (v) => setState(() => _q = v.trim()), // STATE: 찾기 → 줄 거르기 (순위 숫자는 그대로)
              ),
            ),
            close,
          ],
        ),
      );
    }
    return SectionHeader(
      tr('순위'),
      padding: rankHeadPad,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          close,
          RankMineButton(key: const Key('rank-mine'), on: mine, onTap: onMine),
          _filterButton(pool.cards, store),
        ],
      ),
    );
  }

  Widget _filterButton(List<TagCard> cards, UserStore store) => FilterButton(
    key: const Key('rank-filter'),
    count: _filter.count,
    onTap: () async {
      final f = await showTagFilter(context, cards: cards, status: store.tagStatus, initial: _filter);
      if (f != null && mounted) setState(() => _filter = f); // STATE: 필터 → 줄 거르기
    },
  );

  /// 맞는 줄이 없을 때 — 꺼 둔 탄에 있으면 그 탄 로고를 보여 주고, 누르면 켠다
  Widget _none(MzData d) {
    final on = {for (final s in _onSets(d)) s.id};
    final there = _q.isEmpty
        ? const <TagSet>[]
        : [
            for (final s in _sets(d))
              if (!on.contains(s.id) && _cardsIn(d, [s]).any((c) => c.matches(_q))) s,
          ];
    return Column(
      children: [
        EmptyView(message: tr('해당 태그 없음'), icon: Icons.search_off),
        if (there.isNotEmpty) _SetLogos(sets: there, on: const {}, onTap: (id) => _change(() => _off.remove(id))),
      ],
    );
  }

  // ── 공격 ──

  Widget _attack(MzData d, RankPool pool, UserStore store, bool wide) {
    final foeCard = _foe;
    final foe = foeCard == null ? plainFoe(pool.fighters, _types) : fighterOf(foeCard)!;
    final all = blowRank(pool.fighters, foe, roll: _roll, on: _gims, scale: pool.scale);
    final rows = [
      for (final (i, b) in all.indexed)
        if (_shows(pool.cardOf(b.by), store) && (!_mineAttack || pool.ownIds.contains(b.by.id))) (i + 1, b),
    ];
    final hp = foeCard == null ? 0.0 : foe.hp.toDouble();
    void open(MzBlow b) => showStrikeSheet(
      context,
      pool,
      by: pool.cardOf(b.by),
      foe: foeCard,
      types: _types,
      strike: b.strike,
      scale: pool.scale,
      hp: hp,
    );
    final podium = !_searching && rows.length >= 3;
    final rest = podium ? rows.sublist(3) : rows;
    final options = Column(
      key: _optionsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _logos(d),
        _AttackOptions(
          foe: foeCard,
          types: _types,
          roll: _roll,
          gims: _gims,
          onFoe: () async {
            final c = await pickMzTag(context, d.battleFoes, title: tr('상대'), sets: d.kr.sets);
            if (c == null || !mounted) return;
            _change(() {
              _foe = c;
              _types.clear();
            });
          },
          onType: (t) => _change(() {
            _foe = null;
            if (!_types.remove(t)) {
              if (_types.length >= 2) _types.removeAt(0);
              _types.add(t);
            }
          }),
          onNone: () => _change(() {
            _foe = null;
            _types.clear();
          }),
          onRoll: (r) => _change(() => _roll = r),
          onGim: (g) => _change(() => _gims.contains(g) ? _gims.remove(g) : _gims.add(g)),
        ),
      ],
    );
    final list = [
      _box(_head(pool, store, mine: _mineAttack, onMine: () => _change(() => _mineAttack = !_mineAttack))),
      if (rows.isEmpty) _box(_none(d)),
      if (podium) _box(_Podium(pool: pool, rows: rows.take(3).toList(), hp: hp, onTap: open)),
      SliverList.builder(
        itemCount: rest.length,
        itemBuilder: (context, i) => _BlowRow(pool: pool, rank: rest[i].$1, blow: rest[i].$2, hp: hp, onTap: open),
      ),
    ];
    if (wide) {
      return SplitView(
        left: ListView(padding: const EdgeInsets.only(bottom: 24), children: [options]),
        right: _list(list),
      );
    }
    return Stack(
      children: [
        _list([_box(options), ...list], controller: _scroll),
        ValueListenableBuilder(
          valueListenable: _pinned,
          builder: (context, on, _) => !on
              ? const SizedBox.shrink()
              : _PinnedChoice(
                  foe: foeCard,
                  types: _types,
                  roll: _roll,
                  onTap: () =>
                      _scroll.animateTo(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
                ),
        ),
      ],
    );
  }

  // ── 목록 + 상세 (방어 · 뽑기 추천 · 목표) ──

  /// 폰 = 누르면 시트, 넓은 화면 = 오른쪽 칸. [first] = 아직 안 골랐을 때 보일 줄
  Widget _withDetail(bool wide, List<Widget> slivers, {String? first, required Widget? Function(String id) detail}) {
    if (!wide) return _list(slivers);
    final id = _sel[_tab] ?? first;
    final pane = (id == null ? null : detail(id)) ?? (first == null ? null : detail(first));
    return SplitView(left: _list(slivers), right: pane ?? const SizedBox.shrink());
  }

  void _open(bool wide, String id, Widget? Function(String id) detail) {
    if (wide) return setState(() => _sel[_tab] = id); // STATE: 오른쪽 칸에 볼 줄
    final w = detail(id);
    if (w != null) showRankSheet(context, w);
  }

  Widget _defense(MzData d, RankPool pool, UserStore store, bool wide) {
    final mine = _mineDefense;
    Widget detail(String id) =>
        FoeDetail(key: ValueKey('rank-foe-$id-$mine'), pool: pool, card: d.byTag[id]!, mine: mine);
    Widget view(List<MzGoalPlan>? lines) {
      final rows = [
        if (lines != null)
          for (final (i, l) in lines.indexed)
            if (_shows(pool.cardOf(l.foe), store)) (i + 1, l),
      ];
      return _withDetail(
        wide,
        [
          _box(_logos(d)),
          _box(_head(pool, store, mine: mine, onMine: () => _change(() => _mineDefense = !_mineDefense))),
          if (mine && pool.own.isEmpty)
            _box(EmptyView(message: tr('구매함에 메자스타 태그를 넣으면 추천해 드려요')))
          else if (lines == null)
            _box(rankBusy())
          else if (rows.isEmpty)
            _box(_none(d))
          else
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder: (context, i) => _WallRow(
                pool: pool,
                rank: rows[i].$1,
                line: rows[i].$2,
                onTap: () => _open(wide, rows[i].$2.foe.id, detail),
              ),
            ),
        ],
        first: rows.firstOrNull?.$2.foe.id,
        detail: detail,
      );
    }

    return RankCalc<List<MzGoalPlan>>(
      key: ValueKey('rank-walls-$mine'),
      sig: pool.sig,
      run: () => pool.walls(mine: mine),
      builder: (context, v) => view(v),
    );
  }

  Widget _pull(MzData d, RankPool pool, UserStore store, bool wide) => RankCalc<List<MzPull>>(
    sig: pool.sig,
    run: pool.pulls,
    builder: (context, v) {
      final rows = [
        if (v != null)
          for (final p in v)
            if (_filter.hit(pool.cardOf(p.tag), store.tagStatus(pool.cardOf(p.tag).id))) p,
      ];
      Widget? detail(String id) {
        final p = rows.where((p) => p.tag.id == id).firstOrNull;
        return p == null ? null : PullDetail(key: ValueKey('rank-pull-$id'), pool: pool, pull: p);
      }

      // 새로 이기는 태그들 → 못 이겨도 HP 를 크게 깎는 태그들
      final wins = rows.takeWhile((p) => p.beats.isNotEmpty).length;
      // 뒤에 깎는 태그가 있으면 앞을 조금만 — 실제 태그로는 28줄 뒤에야 나와서 못 보고 지나친다
      final shown = _moreWins || rows.length == wins || wins <= _fewWins + 2 ? wins : _fewWins;
      Widget row(int i) => _PullRow(pool: pool, pull: rows[i], onTap: () => _open(wide, rows[i].tag.id, detail));

      return _withDetail(
        wide,
        [
          _box(_logos(d)),
          _box(SectionHeader(tr('추천'), padding: rankHeadPad, trailing: _filterButton(pool.cards, store))),
          if (v == null)
            _box(rankBusy())
          else if (rows.isEmpty)
            _box(EmptyView(message: v.isEmpty ? tr('더 뽑지 않아도 이겨요') : tr('해당 태그 없음'), icon: Icons.flag_outlined)),
          SliverList.builder(itemCount: shown, itemBuilder: (context, i) => row(i)),
          if (shown < wins)
            _box(
              TextButton(
                key: const Key('rank-pull-more'),
                onPressed: () => setState(() => _moreWins = true), // STATE: 새로 이기는 태그 더 보기
                child: Text(trf('나머지 {n}개', {'n': wins - shown})),
              ),
            ),
          if (rows.length > wins) _box(SectionHeader(tr('남은 HP'), padding: rankHeadPad)),
          SliverList.builder(itemCount: rows.length - wins, itemBuilder: (context, i) => row(wins + i)),
        ],
        first: rows.firstOrNull?.tag.id,
        detail: detail,
      );
    },
  );

  Widget _goal(MzData d, RankPool pool, UserStore store, bool wide) {
    final targets = [
      for (final c in d.mine([
        for (final id in store.tagLiked)
          if (store.tagStatus(id) == CollectStatus.wanted) id,
      ]))
        if (!store.tagHidden(c.tagId)) d.byTag[c.tagId]!,
    ];
    if (targets.isEmpty) return EmptyView(message: tr('좋아요를 누른 태그가 여기에 모여요'), icon: Icons.favorite_border);
    Widget detail(String id) => FoeDetail(key: ValueKey('rank-goal-$id'), pool: pool, card: d.byTag[id]!, mine: true);
    return RankCalc<List<MzGoalPlan>>(
      sig: '${pool.sig}|${[for (final c in targets) c.tagId].join(',')}',
      run: () async =>
          (await pool.goals([for (final c in targets) fighterOf(c)!]))..sort((a, b) => a.left.compareTo(b.left)),
      builder: (context, v) => _withDetail(
        wide,
        [
          _box(_logos(d)),
          _box(const SizedBox(height: 8)),
          if (v == null) _box(rankBusy()),
          SliverList.builder(
            itemCount: v?.length ?? 0,
            itemBuilder: (context, i) =>
                _GoalRow(pool: pool, goal: v![i], onTap: () => _open(wide, v[i].foe.id, detail)),
          ),
        ],
        first: v?.firstOrNull?.foe.id,
        detail: detail,
      ),
    );
  }
}

// ── RK-2 탄 로고 ──────────────────────────────────────────────────────────────────

class _SetLogos extends StatelessWidget {
  const _SetLogos({required this.sets, required this.on, required this.onTap});
  final List<TagSet> sets;
  final Set<String> on;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = (box.maxWidth - Gp.gutter * 2 - 16) / 3;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
        child: Row(
          children: [
            for (final (i, s) in sets.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              SizedBox(width: w, height: 46, child: _logo(s, on.contains(s.id))),
            ],
          ],
        ),
      );
    },
  );

  Widget _logo(TagSet s, bool picked) => Semantics(
    button: true,
    selected: picked,
    label: s.name,
    // 틀 없이 공식 로고만: 켠 탄 = 원색, 끈 탄 = 회색 · 옅게 (2026-12-28 주인)
    child: InkWell(
      key: ValueKey('rank-set-${s.id}'),
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: () => onTap(s.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: ColorFiltered(
          colorFilter: picked ? const ColorFilter.mode(Colors.transparent, BlendMode.dst) : greyFilter,
          child: Opacity(
            opacity: picked ? 1 : 0.4,
            child: s.logo.isEmpty
                ? Center(
                    child: Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.ink),
                    ),
                  )
                : AppImage(s.logo, fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  );
}

/// 끈 로고 · 기믹 아이콘을 회색으로 (사진이 아니라 공식 로고 · 아이콘에만)
const greyFilter = ColorFilter.matrix([
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

// ── RK-3 공격 고르기 ───────────────────────────────────────────────────────────────

class _AttackOptions extends StatelessWidget {
  const _AttackOptions({
    required this.foe,
    required this.types,
    required this.roll,
    required this.gims,
    required this.onFoe,
    required this.onType,
    required this.onNone,
    required this.onRoll,
    required this.onGim,
  });
  final TagCard? foe;
  final List<String> types;
  final int roll;
  final Set<MzGimmick> gims;
  final VoidCallback onFoe, onNone;
  final ValueChanged<String> onType;
  final ValueChanged<int> onRoll;
  final ValueChanged<MzGimmick> onGim;

  static const _gimmickNames = {
    MzGimmick.mega: 'Mega Evolution',
    MzGimmick.dynamax: 'Dynamax',
    MzGimmick.zMove: 'Z-Move',
    MzGimmick.tag: 'Tag Move',
  };

  @override
  Widget build(BuildContext context) {
    final lit = foe?.types ?? types;
    final none = lit.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          tr('상대'),
          padding: rankHeadPad.copyWith(right: Gp.gutter),
          trailing: _Toggle(
            key: const Key('rank-none'),
            on: none,
            onTap: onNone,
            child: Text(
              tr('상성 없음'),
              style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: none ? Gp.accent : Gp.muted),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 112,
                child: TagTile(
                  card: foe,
                  tapKey: const Key('rank-foe'),
                  tip: tr('상대'),
                  onTap: onFoe,
                  corner: foe == null ? null : TileClear(onTap: onNone),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    for (var r = 0; r < 3; r++)
                      Row(
                        children: [
                          for (final t in mzTypes.skip(r * 6).take(6))
                            Expanded(child: _type(t, lit.contains(t), faded: !none && !lit.contains(t))),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SectionHeader(
          tr('룰렛'),
          padding: rankHeadPad.copyWith(right: Gp.gutter),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in _gimmickNames.entries) ...[
                const SizedBox(width: 6),
                _Toggle(
                  key: ValueKey('rank-gim-${e.key.name}'),
                  on: gims.contains(e.key),
                  onTap: () => onGim(e.key),
                  child: ColorFiltered(
                    colorFilter: gims.contains(e.key)
                        ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                        : greyFilter,
                    child: Opacity(
                      opacity: gims.contains(e.key) ? 1 : 0.4,
                      child: gimmickIcon(e.value, size: 28) ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          padding: const EdgeInsets.all(3),
          height: 50,
          decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
          child: Row(children: [for (final r in mzRolls) Expanded(child: _rollCell(r))]),
        ),
      ],
    );
  }

  /// [faded] = 다른 타입을 골랐다 (아무것도 안 골랐으면 흐리게 하지 않는다)
  Widget _type(String t, bool on, {required bool faded}) => Semantics(
    button: true,
    selected: on,
    label: tr(typeLabels[t] ?? t),
    child: InkWell(
      key: ValueKey('rank-type-$t'),
      borderRadius: BorderRadius.circular(Gp.rSmall),
      onTap: () => onType(t),
      child: SizedBox(
        height: 38,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Gp.rSmall),
              border: Border.all(color: on ? Gp.accent : Colors.transparent, width: 2),
            ),
            child: Opacity(opacity: faded ? 0.4 : 1, child: typeIcon(t, size: 26)),
          ),
        ),
      ),
    ),
  );

  Widget _rollCell(int r) {
    final on = r == roll;
    final word = r == mzRollMin ? tr('최소') : (r == mzRollMax ? tr('최대') : '');
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: ValueKey('rank-roll-$r'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onRoll(r),
        child: Container(
          alignment: Alignment.center,
          // 최소 · 최대 글자 칸은 상자 없이 파란 글자 + 밑줄 (2026-12-28 주인), 동전 칸은 그대로
          decoration: word.isNotEmpty
              ? null
              : BoxDecoration(
                  color: on ? Gp.bg : null,
                  borderRadius: BorderRadius.circular(Gp.radius - 2),
                  border: Border.all(color: on ? Gp.accent : Colors.transparent, width: 2),
                ),
          child: word.isEmpty
              ? Opacity(opacity: on ? 1 : 0.6, child: RouletteCoin(r, size: 28))
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    word,
                    style: TextStyle(
                      fontSize: Gp.t12,
                      fontWeight: FontWeight.w700,
                      color: on ? Gp.accent : Gp.muted,
                      decoration: on ? TextDecoration.underline : null,
                      decorationColor: Gp.accent,
                      decorationThickness: 2,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 켜고 끄기 (틀 없음 — 안의 글자 · 아이콘이 켠 것을 보인다)
class _Toggle extends StatelessWidget {
  const _Toggle({super.key, required this.on, required this.onTap, required this.child});
  final bool on;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    // 틀 없이 (켜고 끈 것은 안의 글자 색 · 아이콘 색으로) — 2026-12-28 주인
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Gp.rSmall),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 34),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Center(widthFactor: 1, child: child),
          ),
        ),
      ),
    ),
  );
}

/// 내려 읽는 동안 맨 위 한 줄 — 누르면 고르는 칸으로
class _PinnedChoice extends StatelessWidget {
  const _PinnedChoice({required this.foe, required this.types, required this.roll, required this.onTap});
  final TagCard? foe;
  final List<String> types;
  final int roll;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lit = foe?.types ?? types;
    return Container(
      color: Gp.bg,
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 6),
      child: Material(
        color: Color.alphaBlend(Gp.accent.withValues(alpha: 0.1), Gp.bg),
        borderRadius: BorderRadius.circular(Gp.radius),
        child: InkWell(
          key: const Key('rank-pinned'),
          borderRadius: BorderRadius.circular(Gp.radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              children: [
                if (foe != null) ...[
                  SizedBox(width: 58, height: 36, child: AppImage(foe!.image, fit: BoxFit.contain)),
                  const SizedBox(width: 8),
                ],
                SizedBox(
                  height: 36,
                  child: lit.isEmpty
                      ? Center(
                          child: Text(
                            tr('상성 없음'),
                            style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                          ),
                        )
                      : Row(
                          children: [
                            for (final t in lit)
                              Padding(padding: const EdgeInsets.only(right: 5), child: typeIcon(t, size: 24)),
                          ],
                        ),
                ),
                const Spacer(),
                if (roll == mzRollMin || roll == mzRollMax)
                  Text(
                    roll == mzRollMin ? tr('최소') : tr('최대'),
                    style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.accent),
                  )
                else
                  RouletteCoin(roll, size: 28),
                const SizedBox(width: 8),
                Icon(Icons.expand_more, color: Gp.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── RK-4 공격 순위 ─────────────────────────────────────────────────────────────────

/// 켠 기믹 · 나온 룰렛 칸 (Z기술 · 태그 기술은 룰렛이 없다)
List<Widget> _blowMarks(MzBlow b, TagCard c) => [
  if (b.gimmick != MzGimmick.none) ?gimmickIcon(c.battle!.gimmick, size: 24),
  if (b.strike.roulette > 0) RouletteCoin(b.strike.roulette, size: 24),
];

class _Podium extends StatelessWidget {
  const _Podium({required this.pool, required this.rows, required this.hp, required this.onTap});
  final RankPool pool;
  final List<(int, MzBlow)> rows;

  /// 0 = 포켓몬을 안 골랐다 (% 없음)
  final double hp;
  final ValueChanged<MzBlow> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (rank, b)) in rows.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _pod(rank, b, pool.cardOf(b.by))),
        ],
      ],
    ),
  );

  Widget _pod(int rank, MzBlow b, TagCard c) => InkWell(
    key: ValueKey('rank-row-${c.tagId}'),
    borderRadius: BorderRadius.circular(Gp.radius),
    onTap: () => onTap(b),
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: RankPic(c, height: double.infinity, number: rank, missing: !pool.ownIds.contains(c.tagId)),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RankHit(b.damage, size: 26, calc: calcLines(b.strike, scale: b.scale)),
              if (hp > 0) Text(' ${(b.damage / hp * 100).round()}%', style: rankSmall),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            typeIcon(b.strike.move.type, size: 22),
            if (b.strike.second case final s?) typeIcon(s.move.type, size: 22),
            ..._blowMarks(b, c),
          ],
        ),
      ],
    ),
  );
}

class _BlowRow extends StatelessWidget {
  const _BlowRow({required this.pool, required this.rank, required this.blow, required this.hp, required this.onTap});
  final RankPool pool;
  final int rank;
  final MzBlow blow;

  /// 0 = 포켓몬을 안 골랐다 (% 없음)
  final double hp;
  final ValueChanged<MzBlow> onTap;

  @override
  Widget build(BuildContext context) {
    final c = pool.cardOf(blow.by);
    return rankLine(
      InkWell(
        key: ValueKey('rank-row-${c.tagId}'),
        onTap: () => onTap(blow),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  '$rank',
                  maxLines: 1,
                  style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.muted),
                ),
              ),
              RankPic(c, width: 62, height: 50, missing: !pool.ownIds.contains(c.tagId)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        typeIcon(blow.strike.move.type, size: 20),
                        if (blow.strike.second case final s?) ...[
                          const SizedBox(width: 4),
                          typeIcon(s.move.type, size: 20),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            moveLabel(c, blow.strike.move),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                          ),
                        ),
                        for (final w in _blowMarks(blow, c)) Padding(padding: const EdgeInsets.only(left: 3), child: w),
                        const SizedBox(width: 10),
                        RankHit(blow.damage, calc: calcLines(blow.strike, scale: blow.scale)),
                      ],
                    ),
                    if (hp > 0)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text('${(blow.damage / hp * 100).round()}%', style: rankSmall),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── RK-5 방어 순위 ─────────────────────────────────────────────────────────────────

class _WallRow extends StatelessWidget {
  const _WallRow({required this.pool, required this.rank, required this.line, required this.onTap});
  final RankPool pool;
  final int rank;
  final MzGoalPlan line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = pool.cardOf(line.foe);
    return rankLine(
      InkWell(
        key: ValueKey('rank-wall-${c.tagId}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 9),
          child: Row(
            children: [
              RankPic(c, width: 84, height: 84, number: rank),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        ...rankTypes(c),
                        Expanded(child: rankName(c)),
                        const SizedBox(width: 6),
                        if (line.now case final p?) WinTag(p),
                      ],
                    ),
                    if (line.now case final p?) ...[
                      const SizedBox(height: 3),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TotalHit(p, size: Gp.t16),
                      ),
                      for (final t in p.turns) ?_hit(p, t),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 한 턴 — 치는 태그 · 기술 · 피해 (누르면 계산식)
  Widget? _hit(MzPlan p, MzTurn t) {
    final h = t.ours, s = h?.strikes.first;
    if (h == null || s == null) return null;
    final by = p.team[h.attacker];
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          RankPic(pool.cardOf(by), width: 46, height: 34, missing: pool.lacks(by)),
          const SizedBox(width: 6),
          typeIcon(h.move.type, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              moveLabel(pool.cardOf(by), h.move),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: rankSmall,
            ),
          ),
          const SizedBox(width: 4),
          RankHit(
            h.raw(0),
            size: Gp.t14,
            calc: calcLines(s, scale: h.scale, bonus: h.bonus),
          ),
        ],
      ),
    );
  }
}

// ── RK-6 뽑기 추천 · 목표 ────────────────────────────────────────────────────────────

class _PullRow extends StatelessWidget {
  const _PullRow({required this.pool, required this.pull, required this.onTap});
  final RankPool pool;
  final MzPull pull;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = pool.cardOf(pull.tag);
    return rankLine(
      InkWell(
        key: ValueKey('rank-pull-row-${c.tagId}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 10),
          child: Row(
            children: [
              RankPic(
                c,
                width: 100,
                height: 84,
                corner: pull.ready ? const RankDot.ready() : null,
                missing: pool.lacks(pull.tag),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (pull.beats.isNotEmpty) ...[
                          rankNum('+${pull.beats.length}', color: Gp.own, size: 24),
                          const SizedBox(width: 10),
                        ],
                        rankStar(c),
                        const SizedBox(width: 5),
                        Expanded(child: rankName(c)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (pull.beats.isEmpty)
                      // 가장 많이 깎는 상대 둘까지
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          for (final x in pull.cuts.take(2))
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                RankPic(pool.cardOf(x.foe), width: 46, height: 34),
                                const SizedBox(width: 5),
                                RankCut(x.from, x.to),
                              ],
                            ),
                        ],
                      )
                    else
                      LayoutBuilder(
                        builder: (context, box) {
                          const w = 46.0, gap = 5.0;
                          final fit = math.max(1, ((box.maxWidth + gap) / (w + gap)).floor());
                          final n = pull.beats.length <= fit ? pull.beats.length : fit - 1;
                          return Row(
                            children: [
                              for (final f in pull.beats.take(n))
                                Padding(
                                  padding: const EdgeInsets.only(right: gap),
                                  child: RankPic(pool.cardOf(f), width: w, height: 34),
                                ),
                              if (pull.beats.length > n) Text('+${pull.beats.length - n}', style: rankSmall),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.pool, required this.goal, required this.onTap});
  final RankPool pool;
  final MzGoalPlan goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = pool.cardOf(goal.foe);
    final best = goal.more.firstOrNull;
    return rankLine(
      InkWell(
        key: ValueKey('rank-goal-row-${c.tagId}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 10),
          child: Row(
            children: [
              RankPic(c, width: 100, height: 84, corner: LikedIcon()),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ...rankTypes(c),
                        Expanded(child: rankName(c)),
                        const SizedBox(width: 6),
                        RankLeft(goal.left),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (goal.now case final p?) TotalHit(p, size: Gp.t16),
                    if (best != null) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          Icon(Icons.add, size: 16, color: Gp.accent),
                          const SizedBox(width: 6),
                          RankPic(
                            pool.cardOf(best.tag),
                            width: 54,
                            height: 38,
                            corner: best.ready ? const RankDot.ready() : null,
                            missing: pool.lacks(best.tag),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.arrow_forward, size: 16, color: Gp.muted),
                          const SizedBox(width: 8),
                          RankLeft(best.wins ? 0 : best.plan.topHp, size: Gp.t14),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
