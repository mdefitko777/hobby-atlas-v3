// G-8 포켓몬 도감 (도감 탭 › 포켓몬 뒤 「포켓몬 도감」 탭) — 1~1025 전부. 2026-12-28 소안 도감_통일_1.png · 도감_로고줄.png
//
// ┌──────┬───────────────────────────────────┬───────────────────────────────────────────┐
// │ ID   │ 조각                                │ 하는 일                                     │
// ├──────┼───────────────────────────────────┼───────────────────────────────────────────┤
// │ G-8  │ PokedexGuide                       │ 왼쪽 세대(전국 · 관동 …) + 오른쪽 칸 (공식 그림 · 이름) │
// │ G-8a │ _DexFilterSheet                    │ 타입 · 표시(전설 …) · ♡ 만                     │
// │ G-8b │ PokemonDetailScreen                │ 위 큰 그림 · 이름 · 타입 + 정보 · 배틀 · 서식지 · 수집 │
// │ G-8c │ _InfoTab                           │ 도감 설명(게임마다) · 진화 · 키 · 몸무게 · 특성 · 알 그룹 · 프로필 │
// │ G-8d │ _BattleTab                         │ 종족값 육각형 · 상성 · 계산 · 성격 · 기술 · 공격 범위 │
// │ G-8e │ _WhereTab                          │ 게임마다 나오는 곳 · Lv · 포획률 · 색이 다른 포켓몬 · 다른 게임 │
// │ G-8f │ _CollectTab                        │ 이 포켓몬의 MEZASTAR · Frienda 태그 · 상품          │
// └──────┴───────────────────────────────────┴───────────────────────────────────────────┘
// 도감 글(이름 · 설명 · 타입 …)은 네 말에서 고른다 (위 번역 아이콘, UserStore.dexLang). 화면 글은 앱 말 그대로.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../api.dart';
import '../../data/pokedex.dart';
import '../../data/pokemon_cards.dart';
import '../../data/tag_atlas.dart';
import '../../json_util.dart';
import '../../l10n/l10n.dart';
import '../../marks.dart';
import '../../models.dart';
import '../../theme.dart';
import '../../widgets.dart';
import '../d_kit_detail_screen.dart' show openKitDetail;
import '../r_mezastar_screen.dart' show showTagSheet, tagGameCover;
import 'card_guide.dart' show PokeCardTile, showPokeCardSheet;
import 'guide_parts.dart';

/// 지금 도감 글 말 (고른 것이 없으면 화면 말)
DexLang dexLangOf(BuildContext context) {
  final code = Marks.of(context).store.dexLang;
  return DexLang.values.where((l) => l.code == code).firstOrNull ?? DexLangInfo.app;
}

/// 타입 색 (게임 화면의 타입 색에 가깝게)
const dexTypeColors = {
  'normal': Color(0xFF9FA19F),
  'fire': Color(0xFFE62829),
  'water': Color(0xFF2980EF),
  'electric': Color(0xFFFAC000),
  'grass': Color(0xFF3FA129),
  'ice': Color(0xFF3DCEF3),
  'fighting': Color(0xFFFF8000),
  'poison': Color(0xFF9141CB),
  'ground': Color(0xFF915121),
  'flying': Color(0xFF81B9EF),
  'psychic': Color(0xFFEF4179),
  'bug': Color(0xFF91A119),
  'rock': Color(0xFFAFA981),
  'ghost': Color(0xFF704170),
  'dragon': Color(0xFF5060E1),
  'dark': Color(0xFF624D4E),
  'steel': Color(0xFF60A1B8),
  'fairy': Color(0xFFEF70EF),
};

/// 타입 아이콘 (Material 선 아이콘 한 벌에서 가까운 것)
const dexTypeIcons = {
  'normal': Icons.circle_outlined,
  'fire': Icons.local_fire_department_outlined,
  'water': Icons.water_drop_outlined,
  'electric': Icons.bolt,
  'grass': Icons.grass,
  'ice': Icons.ac_unit,
  'fighting': Icons.sports_mma_outlined,
  'poison': Icons.science_outlined,
  'ground': Icons.landscape_outlined,
  'flying': Icons.air,
  'psychic': Icons.psychology_outlined,
  'bug': Icons.pest_control_outlined,
  'rock': Icons.hexagon_outlined,
  'ghost': Icons.nightlight_outlined,
  'dragon': Icons.whatshot_outlined,
  'dark': Icons.dark_mode_outlined,
  'steel': Icons.shield_outlined,
  'fairy': Icons.auto_awesome_outlined,
};

/// 타입 꼬리표 (색 칸 + 아이콘 + 이름)
class DexTypeBadge extends StatelessWidget {
  const DexTypeBadge(this.type, {super.key, required this.label, this.compact = false});
  final String type;
  final String label;

  /// 아이콘만 (상성 줄)
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = dexTypeColors[type] ?? Gp.muted;
    return Tooltip(
      message: label,
      child: Container(
        height: compact ? 24 : 26,
        width: compact ? 24 : null,
        padding: compact ? null : const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(Gp.rSmall)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(dexTypeIcons[type] ?? Icons.circle_outlined, size: 14, color: Colors.white),
            if (!compact) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── G-8 목록 ──────────────────────────────────────────────────────────────────────

/// 도감 필터 (타입 · 표시 · ♡ 만)
class DexFilter {
  const DexFilter({this.types = const {}, this.tags = const {}, this.liked = false});
  final Set<String> types;
  final Set<String> tags;
  final bool liked;

  int get count => types.length + tags.length + (liked ? 1 : 0);

  bool hit(DexMon m, Set<int> likedIds) =>
      (types.isEmpty || m.types.any(types.contains)) &&
      (tags.isEmpty || m.tags.any(tags.contains)) &&
      (!liked || likedIds.contains(m.id));
}

/// 표시 이름 (한국어 원본)
const dexTagLabels = {
  'legendary': '전설',
  'mythical': '환상',
  'pseudo': '600족',
  'ultra': '울트라비스트',
  'paradox': '패러독스',
  'baby': '아기',
};

class PokedexGuide extends StatefulWidget {
  const PokedexGuide({super.key, required this.loaders});
  final Loaders loaders;

  @override
  State<PokedexGuide> createState() => _PokedexGuideState();
}

class _PokedexGuideState extends State<PokedexGuide> {
  late Future<Pokedex> _future = Pokedex.load();

  /// 0 = 전국, 1~9 = 세대
  int _gen = 0;
  String _query = '';
  bool _searching = false;
  DexFilter _filter = const DexFilter();
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Pokedex>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return SideRowSlots.keepRow(context, const LoadingView());
      if (snap.hasError || snap.data == null) {
        return SideRowSlots.keepRow(
          context,
          ErrorView(
            message: tr('포켓몬 도감을 받지 못했어요'),
            onRetry: () => setState(() => _future = Pokedex.load()), // STATE: 다시 받기
          ),
        );
      }
      return _body(snap.data!);
    },
  );

  Widget _body(Pokedex dex) {
    final store = Marks.of(context).store;
    final lang = dexLangOf(context);
    final shown = [
      for (final m in dex.all)
        if ((_gen == 0 || m.gen == _gen) && m.matches(_query) && _filter.hit(m, store.dexLiked)) m,
    ];
    return SideDirectory(
      directoryKey: guideDirKey,
      handleKey: guideDirHandleKey,
      initialOpen: guideDirOpen(context),
      onOpenChanged: (open) => setGuideDirOpen(context, open),
      horizontal: guideRowOf(context, 'pokedex'),
      onFlip: () => setState(() => flipGuideRow(context, 'pokedex')),
      rows: [
        SideDirItem(
          key: const ValueKey('dex-gen-0'),
          label: tr('전국'),
          selected: _gen == 0,
          onTap: () => setState(() => _gen = 0), // STATE: 전국
        ),
        SideDirHead(label: tr('세대')),
        for (var g = 1; g <= 9; g++)
          SideDirItem(
            key: ValueKey('dex-gen-$g'),
            label: tr(dexRegions[g - 1]),
            selected: _gen == g,
            onTap: () => setState(() => _gen = g), // STATE: 세대 → 그 지역 포켓몬
          ),
      ],
      pane: (context, pane) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 4, 2),
              child: Row(
                children: [
                  Expanded(
                    child: GpSearchBar(
                      key: const ValueKey('dex-search'),
                      controller: _ctrl,
                      autofocus: true,
                      hint: tr('이름 · 번호 검색'),
                      onChanged: (v) => setState(() => _query = v), // STATE: 찾기 → 칸 거르기
                    ),
                  ),
                  ToolIcon(
                    icon: Icons.close,
                    tip: tr('검색 종료'),
                    onTap: () => setState(() {
                      _searching = false; // STATE: 검색 닫기
                      _ctrl.clear();
                      _query = '';
                    }),
                  ),
                ],
              ),
            )
          else
            pane.head(
              _gen == 0 ? tr('전국 도감') : trf('{region} 도감', {'region': tr(dexRegions[_gen - 1])}),
              actions: [
                ToolIcon(
                  key: const ValueKey('dex-search-toggle'),
                  icon: Icons.search,
                  tip: tr('검색'),
                  onTap: () => setState(() => _searching = true), // STATE: 검색 펼치기
                ),
                FilterButton(
                  key: const ValueKey('dex-filter'),
                  count: _filter.count,
                  onTap: () async {
                    final f = await showGpSheet<DexFilter>(
                      context,
                      builder: (_) => _DexFilterSheet(initial: _filter, dex: dex, lang: lang),
                    );
                    if (f != null) setState(() => _filter = f); // STATE: 필터 → 칸 거르기
                  },
                ),
              ],
            ),
          Expanded(
            child: shown.isEmpty
                ? EmptyView(icon: Icons.catching_pokemon, message: tr('맞는 포켓몬이 없어요'))
                : LayoutBuilder(
                    builder: (context, box) {
                      final g = SideGrid.of(context, box.maxWidth, open: pane.open || pane.horizontal);
                      return CustomScrollView(
                        key: ValueKey('dex-grid-$_gen'),
                        slivers: [
                          g.sliver(shown.length, (context, i) {
                            final m = shown[i];
                            final liked = store.dexLiked.contains(m.id);
                            return GuideCell(
                              key: ValueKey('dex-${m.id}'),
                              image: DexArt.official(m.id),
                              name: '${m.name(lang)}\n${m.no}',
                              tier: liked ? CellTier.liked : CellTier.none,
                              liked: liked,
                              onLike: () => store.toggleDexLiked(m.id), // STATE: ♡
                              onTap: () => openPokemon(context, m.id, loaders: widget.loaders, list: shown),
                              captionHeight: g.nameExtent - 4,
                            );
                          }),
                          SliverToBoxAdapter(child: SizedBox(height: navClearance(context))),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// G-8a 도감 필터
class _DexFilterSheet extends StatefulWidget {
  const _DexFilterSheet({required this.initial, required this.dex, required this.lang});
  final DexFilter initial;
  final Pokedex dex;
  final DexLang lang;

  @override
  State<_DexFilterSheet> createState() => _DexFilterSheetState();
}

class _DexFilterSheetState extends State<_DexFilterSheet> {
  late final _types = {...widget.initial.types};
  late final _tags = {...widget.initial.tags};
  late bool _liked = widget.initial.liked;

  Widget _chip(String label, bool on, VoidCallback tap, {Key? key, Color? color}) => GestureDetector(
    key: key,
    onTap: tap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: on ? (color ?? Gp.accent) : Gp.panel,
        borderRadius: BorderRadius.circular(Gp.rSmall),
        border: Border.all(color: on ? (color ?? Gp.accent) : Gp.line),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: Gp.t12, color: on ? Colors.white : Gp.ink, fontWeight: FontWeight.w600),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('필터'),
          style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          tr('타입'),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in dexTypes)
              _chip(
                widget.dex.typeName(t, widget.lang),
                _types.contains(t),
                () => setState(() => _types.contains(t) ? _types.remove(t) : _types.add(t)), // STATE: 타입
                key: ValueKey('dex-filter-type-$t'),
                color: dexTypeColors[t],
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          tr('표시'),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in dexTagLabels.entries)
              _chip(
                tr(e.value),
                _tags.contains(e.key),
                () => setState(() => _tags.contains(e.key) ? _tags.remove(e.key) : _tags.add(e.key)), // STATE: 표시
                key: ValueKey('dex-filter-tag-${e.key}'),
              ),
            _chip(
              tr('좋아요'),
              _liked,
              () => setState(() => _liked = !_liked), // STATE: ♡ 만
              key: const ValueKey('dex-filter-liked'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            TextButton(onPressed: () => Navigator.pop(context, const DexFilter()), child: Text(tr('초기화'))),
            const Spacer(),
            FilledButton(
              key: const ValueKey('dex-filter-apply'),
              onPressed: () => Navigator.pop(context, DexFilter(types: _types, tags: _tags, liked: _liked)),
              child: Text(tr('적용')),
            ),
          ],
        ),
      ],
    ),
  );
}

// ── G-8b 상세 ─────────────────────────────────────────────────────────────────────

/// 포켓몬 상세 열기 ([list] = 옆으로 넘길 목록 — 지금은 진화 칸 · 다른 화면에서도 같은 화면)
void openPokemon(BuildContext context, int id, {required Loaders loaders, List<DexMon> list = const []}) =>
    Navigator.of(context).push(
      GpSlideRoute(
        builder: (_) => PokemonDetailScreen(id: id, loaders: loaders),
      ),
    );

class PokemonDetailScreen extends StatefulWidget {
  const PokemonDetailScreen({super.key, required this.id, required this.loaders});
  final int id;
  final Loaders loaders;

  @override
  State<PokemonDetailScreen> createState() => _PokemonDetailScreenState();
}

class _PokemonDetailScreenState extends State<PokemonDetailScreen> {
  late final Future<Pokedex> _future = Pokedex.load();
  int _tab = 0;
  bool _shiny = false;
  DexArtStyle _style = DexArtStyle.official;

  static const _tabs = ['정보', '배틀', '서식지', '수집'];

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final lang = dexLangOf(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            key: const ValueKey('dex-like'),
            tooltip: tr('좋아요'),
            onPressed: () => store.toggleDexLiked(widget.id), // STATE: ♡
            icon: LikedIcon(filled: store.dexLiked.contains(widget.id), size: Gp.iM),
          ),
          PopupMenuButton<DexLang>(
            key: const ValueKey('dex-lang'),
            tooltip: tr('도감 말'),
            icon: const Icon(Icons.translate),
            onSelected: (l) => store.setDexLang(l.code), // STATE: 도감 글 말 (기기에만)
            itemBuilder: (_) => [
              for (final l in DexLang.values)
                CheckedPopupMenuItem(
                  key: ValueKey('dex-lang-${l.code}'),
                  value: l,
                  checked: l == lang,
                  child: Text(l.selfName),
                ),
            ],
          ),
        ],
      ),
      body: FutureBuilder<Pokedex>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          final dex = snap.data;
          final m = dex?[widget.id];
          if (dex == null || m == null) {
            return ErrorView(message: tr('포켓몬 도감을 받지 못했어요'), onRetry: () => Navigator.maybePop(context));
          }
          final tabBar = _TabStrip(
            labels: [for (final t in _tabs) tr(t)],
            selected: _tab,
            onSelect: (i) => setState(() => _tab = i), // STATE: 정보 · 배틀 · 서식지 · 수집
          );
          final content = switch (_tab) {
            1 => _BattleTab(dex: dex, mon: m, lang: lang),
            2 => _WhereTab(dex: dex, mon: m, lang: lang),
            3 => _CollectTab(mon: m, lang: lang, loaders: widget.loaders),
            _ => _InfoTab(dex: dex, mon: m, lang: lang, loaders: widget.loaders),
          };
          if (_tab == 0) {
            // 정보: 큰 그림이 같이 밀린다
            return ListView(
              key: const ValueKey('dex-detail-info'),
              padding: EdgeInsets.only(bottom: navClearance(context)),
              children: [_bigHeader(dex, m, lang), tabBar, content],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _smallHeader(dex, m, lang),
              tabBar,
              Expanded(child: content),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _typeBadges(Pokedex dex, DexMon m, DexLang lang) => [
    for (final t in m.types) ...[const SizedBox(width: 6), DexTypeBadge(t, label: dex.typeName(t, lang))],
  ];

  Widget _bigHeader(Pokedex dex, DexMon m, DexLang lang) {
    final styles = [
      for (final s in DexArtStyle.values)
        if (m.id <= s.upTo) s,
    ];
    final style = styles.contains(_style) ? _style : DexArtStyle.official;
    final tint = (dexTypeColors[m.types.firstOrNull] ?? Gp.accent).withValues(alpha: 0.12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 220,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint, Gp.bg]),
          ),
          padding: const EdgeInsets.all(12),
          child: _DexArtImage(
            key: ValueKey('dex-art-${style.name}-$_shiny'),
            url: style.url(m.id, shiny: _shiny && style != DexArtStyle.kanto),
            pixel: style.pixel,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              ToolIcon(
                key: const ValueKey('dex-shiny'),
                icon: _shiny ? Icons.auto_awesome : Icons.auto_awesome_outlined,
                color: _shiny ? Gp.accent : null,
                tip: tr('색이 다른 포켓몬'),
                onTap: () => setState(() => _shiny = !_shiny), // STATE: 색이 다른 포켓몬 그림
              ),
              const Spacer(),
              for (final s in styles)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: GestureDetector(
                    key: ValueKey('dex-style-${s.name}'),
                    onTap: () => setState(() => _style = s), // STATE: 그림 모양
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Gp.panel,
                            borderRadius: BorderRadius.circular(Gp.rSmall),
                            border: Border.all(color: s == style ? Gp.accent : Gp.line, width: s == style ? 2 : 1),
                          ),
                          child: _DexArtImage(url: s.url(m.id), pixel: s.pixel),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr(s.label),
                          style: TextStyle(
                            fontSize: Gp.t11,
                            color: s == style ? Gp.ink : Gp.muted,
                            fontWeight: s == style ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m.no,
                style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m.name(lang),
                      style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800),
                    ),
                  ),
                  ..._typeBadges(dex, m, lang),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _smallHeader(Pokedex dex, DexMon m, DexLang lang) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
          padding: const EdgeInsets.all(3),
          child: AppImage(DexArt.official(m.id, shiny: _shiny), fit: BoxFit.contain),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m.no,
                style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
              ),
              Text(
                m.name(lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        ..._typeBadges(dex, m, lang),
      ],
    ),
  );
}

/// 상세 네 탭 줄 (밑줄)
class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: Gp.line)),
    ),
    child: Row(
      children: [
        for (final (i, l) in labels.indexed)
          Expanded(
            child: InkWell(
              key: ValueKey('dex-tab-$i'),
              onTap: () => onSelect(i),
              child: Container(
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: i == selected ? Gp.ink : Colors.transparent, width: 2)),
                ),
                child: Text(
                  l,
                  style: TextStyle(
                    fontSize: Gp.t14,
                    fontWeight: i == selected ? FontWeight.w700 : FontWeight.w400,
                    color: i == selected ? Gp.ink : Gp.muted,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// 상세 안 줄 하나: 아이콘 · 이름 · (값) · ›
class _DexRow extends StatelessWidget {
  const _DexRow({super.key, required this.icon, required this.label, this.value = '', this.trailing, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      height: 50,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Gp.line)),
      ),
      child: Row(
        children: [
          Icon(icon, size: Gp.iS, color: Gp.muted),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontSize: Gp.t14)),
          const Spacer(),
          ?trailing,
          if (value.isNotEmpty)
            Text(
              value,
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          if (onTap != null) ...[const SizedBox(width: 6), Icon(Icons.chevron_right, size: Gp.iS, color: Gp.faint)],
        ],
      ),
    ),
  );
}

/// 시트 머리 (제목)
Widget _sheetTitle(String t) => Padding(
  padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 10),
  child: Text(
    t,
    style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
  ),
);

/// 시트 안 두 칸 줄 (이름 — 값)
Widget _kv(String k, String v) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 7),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 96,
        child: Text(
          k,
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
      ),
      Expanded(
        child: Text(v, style: const TextStyle(fontSize: Gp.t14)),
      ),
    ],
  ),
);

// ── G-8c 정보 ─────────────────────────────────────────────────────────────────────

class _InfoTab extends StatefulWidget {
  const _InfoTab({required this.dex, required this.mon, required this.lang, required this.loaders});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;
  final Loaders loaders;

  @override
  State<_InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<_InfoTab> {
  /// 고른 게임 (도감 설명) — 없으면 가장 새 것
  int? _version;

  String _evoText(DexMon m) {
    final e = m.evo;
    final dex = widget.dex;
    final lang = widget.lang;
    if (e['lv'] != null) return 'Lv ${e['lv']}';
    if (e['item'] != null) return dex.nameOf('item', e['item']!, lang);
    if (e['trade'] != null) {
      return e['held'] != null ? '${tr('교환')} · ${dex.nameOf('item', e['held']!, lang)}' : tr('교환');
    }
    if (e['friend'] != null) {
      return switch (e['time']) {
        'day' => '${tr('친밀도')} · ${tr('낮')}',
        'night' => '${tr('친밀도')} · ${tr('밤')}',
        _ => tr('친밀도'),
      };
    }
    if (e['move'] != null) return dex.nameOf('move', e['move']!, lang);
    if (e['held'] != null) return dex.nameOf('item', e['held']!, lang);
    return tr('특별');
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mon;
    final dex = widget.dex;
    final lang = widget.lang;
    final stages = dex.chainOf(m);
    final ability = m.abilities.isEmpty ? '' : dex.ability(m.abilities.first, lang).$1;
    final egg = m.eggs.isEmpty ? '' : dex.nameOf('egg', m.eggs.first, lang);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _story(),
          if (stages.length > 1) ...[const SizedBox(height: 12), _chain(stages)],
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, (icon, value, label)) in [
                (Icons.straighten, '${m.height} m', tr('키')),
                (Icons.monitor_weight_outlined, '${m.weight} kg', tr('몸무게')),
                (Icons.bolt, ability, tr('특성')),
                (Icons.egg_outlined, egg, tr('알 그룹')),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: label,
                    child: Container(
                      height: 62,
                      decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: Gp.iS, color: Gp.accent),
                          const SizedBox(height: 4),
                          Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          _DexRow(
            key: const ValueKey('dex-profile'),
            icon: Icons.badge_outlined,
            label: tr('프로필'),
            onTap: () => showGpSheet<void>(context, tall: true, builder: (_) => _profile()),
          ),
          _DexRow(
            key: const ValueKey('dex-abilities'),
            icon: Icons.bolt,
            label: tr('특성'),
            value: '${m.abilities.length + m.hidden.length}',
            onTap: () => showGpSheet<void>(context, builder: (_) => _abilities()),
          ),
        ],
      ),
    );
  }

  Widget _story() => FutureBuilder<Map<String, Object?>>(
    future: Pokedex.text(widget.lang),
    builder: (context, snap) {
      final rows = [
        for (final r in jListOf(snap.data?['${widget.mon.id}']))
          if (r case [final num v, final String t]) (v.toInt(), t),
      ];
      final pick = rows.where((r) => r.$1 == _version).firstOrNull ?? rows.lastOrNull;
      return Container(
        key: const ValueKey('dex-story'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_outlined, size: Gp.iS, color: Gp.accent),
                const SizedBox(width: 6),
                Text(
                  tr('이야기'),
                  style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (rows.length > 1) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 30,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  reverse: true, // 가장 새 게임이 오른쪽 끝 · 처음 보임
                  children: [
                    for (final r in rows.reversed)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          key: ValueKey('dex-story-${r.$1}'),
                          label: Text(widget.dex.nameOf('version', r.$1, widget.lang)),
                          labelStyle: const TextStyle(fontSize: Gp.t11),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          selected: r == pick,
                          onSelected: (_) => setState(() => _version = r.$1), // STATE: 게임 → 그 게임 설명
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              snap.connectionState != ConnectionState.done ? '…' : pick?.$2 ?? tr('도감 설명이 아직 없어요'),
              style: const TextStyle(fontSize: Gp.t14, height: 1.5),
            ),
          ],
        ),
      );
    },
  );

  Widget _chain(List<List<DexMon>> stages) {
    Widget cell(DexMon x) => GestureDetector(
      key: ValueKey('dex-evo-${x.id}'),
      onTap: x.id == widget.mon.id ? null : () => openPokemon(context, x.id, loaders: widget.loaders),
      child: Container(
        width: 72,
        height: 72,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Gp.panel,
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: x.id == widget.mon.id ? Gp.accent : Colors.transparent, width: 2),
        ),
        child: Tooltip(
          message: x.name(widget.lang),
          child: AppImage(DexArt.official(x.id), fit: BoxFit.contain),
        ),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (i, stage) in stages.indexed) ...[
            if (i > 0)
              SizedBox(
                width: 64,
                child: Column(
                  children: [
                    const Icon(Icons.arrow_forward, size: 18),
                    Text(
                      stage.map(_evoText).toSet().join('\n'),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                    ),
                  ],
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (j, x) in stage.indexed) ...[if (j > 0) const SizedBox(height: 6), cell(x)],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _profile() {
    final m = widget.mon;
    final dex = widget.dex;
    final lang = widget.lang;
    final gender = m.gender < 0
        ? tr('성별 없음')
        : '♂ ${((8 - m.gender) / 8 * 100).toStringAsFixed(1)}% · ♀ ${(m.gender / 8 * 100).toStringAsFixed(1)}%';
    return ListView(
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('프로필')),
        _kv(tr('분류'), m.genusOf(lang)),
        _kv(tr('세대'), '${m.gen} · ${tr(dexRegions[(m.gen - 1).clamp(0, 8)])}'),
        if (m.tags.isNotEmpty) _kv(tr('종류'), m.tags.map((t) => tr(dexTagLabels[t] ?? t)).join(' · ')),
        _kv(tr('성비'), gender),
        _kv(tr('포획률'), '${m.catchRate}'),
        _kv(tr('알 그룹'), m.eggs.map((e) => dex.nameOf('egg', e, lang)).join(' · ')),
        if (m.hatch > 0) _kv(tr('부화 걸음'), '${(m.hatch + 1) * 255}'),
        _kv(tr('종족값 합계'), '${m.total}'),
        for (final l in DexLang.values) _kv(l.selfName, dexPick(m.names, l)),
        if (m.regional.isNotEmpty)
          _kv(
            tr('지역 도감'),
            [for (final e in m.regional.entries) '${dex.nameOf('dex', e.key, lang)} ${e.value}'].join('\n'),
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _abilities() {
    final dex = widget.dex;
    final lang = widget.lang;
    Widget one(int id, bool hidden) {
      final (name, text) = dex.ability(id, lang);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  name,
                  style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
                ),
                if (hidden) ...[const SizedBox(width: 6), SoftTag(tr('숨겨진 특성'))],
              ],
            ),
            const SizedBox(height: 3),
            Text(
              text,
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted, height: 1.4),
            ),
          ],
        ),
      );
    }

    return ListView(
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('특성')),
        for (final a in widget.mon.abilities) one(a, false),
        for (final a in widget.mon.hidden) one(a, true),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// JSON 목록 (없으면 빈 목록)
List<Object?> jListOf(Object? v) => jList(v);

/// 도감 그림 — 옛 게임 도트는 크게 늘려도 번지지 않게 (FilterQuality.none), 나머지는 앱 그림 한 벌(AppImage)
class _DexArtImage extends StatelessWidget {
  const _DexArtImage({super.key, required this.url, this.pixel = false});
  final String url;
  final bool pixel;

  @override
  Widget build(BuildContext context) => pixel
      ? Image.network(
          url,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
          errorBuilder: (_, _, _) => Icon(Icons.catching_pokemon, color: Gp.faint),
        )
      : AppImage(url, fit: BoxFit.contain);
}

// ── G-8d 배틀 ─────────────────────────────────────────────────────────────────────

const _statNames = ['HP', '공격', '방어', '특공', '특방', '스피드'];

class _BattleTab extends StatelessWidget {
  const _BattleTab({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  List<String> _weak() => [
    for (final t in dexTypes)
      if (dex.damageTo(mon, t) >= 2) t,
  ]..sort((a, b) => dex.damageTo(mon, b).compareTo(dex.damageTo(mon, a)));

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: Pokedex.moves(),
    builder: (context, snap) {
      final moves = jMap(snap.data?['moves']);
      final learn = jListOf(jMap(jMap(snap.data?['learn'])['${mon.id}'])['m']);
      final attackTypes = <String>{};
      for (final r in learn) {
        if (r case [final num id, ...]) {
          if (jListOf(moves['${id.toInt()}']) case [
            final String t,
            final String c,
            final num p,
            ...,
          ] when c != 'status' && p > 0) {
            attackTypes.add(t);
          }
        }
      }
      final covered = [
        for (final d in dexTypes)
          if (attackTypes.any((a) => dex.efficacy(a, d) >= 2)) d,
      ];
      final weak = _weak();
      return ListView(
        key: const ValueKey('dex-battle'),
        padding: EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, navClearance(context)),
        children: [
          SizedBox(
            height: 240,
            child: _StatHexagon(stats: mon.stats, total: mon.total),
          ),
          _DexRow(
            key: const ValueKey('dex-types'),
            icon: Icons.shield_outlined,
            label: tr('상성'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final t in weak.take(5)) ...[
                  DexTypeBadge(t, label: dex.typeName(t, lang), compact: true),
                  const SizedBox(width: 4),
                ],
              ],
            ),
            onTap: () => showGpSheet<void>(context, tall: true, builder: (_) => _typeSheet()),
          ),
          _DexRow(
            key: const ValueKey('dex-calc'),
            icon: Icons.calculate_outlined,
            label: tr('계산 · 성격'),
            value: 'Lv 50',
            onTap: () => showGpSheet<void>(
              context,
              tall: true,
              builder: (_) => _CalcSheet(dex: dex, mon: mon, lang: lang),
            ),
          ),
          _DexRow(
            key: const ValueKey('dex-moves'),
            icon: Icons.sports_martial_arts_outlined,
            label: tr('기술'),
            value: snap.connectionState == ConnectionState.done ? '${learn.length}' : '…',
            onTap: learn.isEmpty
                ? null
                : () => showGpSheet<void>(
                    context,
                    heightFactor: 0.85,
                    builder: (_) => _MovesSheet(dex: dex, mon: mon, lang: lang, data: snap.data!),
                  ),
          ),
          _DexRow(
            key: const ValueKey('dex-coverage'),
            icon: Icons.track_changes_outlined,
            label: tr('공격 범위'),
            value: snap.connectionState == ConnectionState.done ? '${covered.length} / ${dexTypes.length}' : '…',
            onTap: attackTypes.isEmpty
                ? null
                : () => showGpSheet<void>(context, builder: (_) => _coverageSheet(attackTypes, covered)),
          ),
        ],
      );
    },
  );

  Widget _typeSheet() {
    final groups = <double, List<String>>{};
    for (final t in dexTypes) {
      groups.putIfAbsent(dex.damageTo(mon, t), () => []).add(t);
    }
    final order = [4.0, 2.0, 0.5, 0.25, 0.0];
    String label(double x) => switch (x) {
      4.0 => '×4',
      2.0 => '×2',
      0.5 => '×½',
      0.25 => '×¼',
      _ => '×0',
    };
    return ListView(
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('받는 피해')),
        for (final x in order)
          if (groups[x] case final list? when list.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(
                      label(x),
                      style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w800),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final t in list) DexTypeBadge(t, label: dex.typeName(t, lang))],
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _coverageSheet(Set<String> attack, List<String> covered) => ListView(
    shrinkWrap: true,
    children: [
      _sheetTitle(tr('공격 범위')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: Text(
          tr('배우는 공격 기술의 타입으로 효과가 굉장한 상대 타입이에요.'),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
      ),
      const SizedBox(height: 10),
      _kvWidget(
        tr('기술 타입'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in dexTypes)
              if (attack.contains(t)) DexTypeBadge(t, label: dex.typeName(t, lang)),
          ],
        ),
      ),
      _kvWidget(
        tr('굉장함'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final t in covered) DexTypeBadge(t, label: dex.typeName(t, lang))],
        ),
      ),
      _kvWidget(
        tr('나머지'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in dexTypes)
              if (!covered.contains(t)) DexTypeBadge(t, label: dex.typeName(t, lang)),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ],
  );
}

Widget _kvWidget(String k, Widget v) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 7),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 72,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            k,
            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
          ),
        ),
      ),
      Expanded(child: v),
    ],
  ),
);

/// 종족값 육각형 (HP 위에서 시계 방향: HP · 공격 · 방어 · 스피드 · 특방 · 특공) + 합계
class _StatHexagon extends StatelessWidget {
  const _StatHexagon({required this.stats, required this.total});
  final List<int> stats;
  final int total;

  /// 그리는 순서 → stats 번호
  static const _order = [0, 1, 2, 5, 4, 3];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = Offset(box.maxWidth / 2, box.maxHeight / 2 + 6);
      final r = math.min(box.maxWidth, box.maxHeight) / 2 - 44;
      Offset at(int i, double k) {
        final a = -math.pi / 2 + i * math.pi / 3;
        return c + Offset(math.cos(a), math.sin(a)) * r * k;
      }

      return Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _HexPainter(
                center: c,
                radius: r,
                values: [for (final i in _order) (stats.length > i ? stats[i] : 0) / 180],
                line: Gp.line,
                fill: Gp.accent,
              ),
            ),
          ),
          for (final (i, s) in _order.indexed)
            Positioned(
              left: at(i, 1.32).dx - 30,
              top: at(i, 1.32).dy - 17,
              width: 60,
              child: Column(
                children: [
                  Text(
                    tr(_statNames[s]),
                    style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                  ),
                  Text(
                    '${stats.length > s ? stats[s] : 0}',
                    style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          Positioned(
            right: 0,
            top: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  tr('합계'),
                  style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                ),
                Text(
                  '$total',
                  key: const ValueKey('dex-total'),
                  style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _HexPainter extends CustomPainter {
  _HexPainter({
    required this.center,
    required this.radius,
    required this.values,
    required this.line,
    required this.fill,
  });
  final Offset center;
  final double radius;
  final List<double> values;
  final Color line;
  final Color fill;

  Path _poly(List<double> k) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final o = center + Offset(math.cos(a), math.sin(a)) * radius * k[i];
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..color = line;
    for (final k in [1.0, 0.66, 0.33]) {
      canvas.drawPath(_poly(List.filled(6, k)), grid);
    }
    final v = [for (final x in values) x.clamp(0.04, 1.0).toDouble()];
    canvas.drawPath(_poly(v), Paint()..color = fill.withValues(alpha: 0.22));
    canvas.drawPath(
      _poly(v),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = fill,
    );
  }

  @override
  bool shouldRepaint(_HexPainter old) => old.values != values || old.fill != fill || old.line != line;
}

/// 능력치 계산 · 성격 시트 — Lv 50 · 100, 성격 25, 개체값 31 · 노력치 0 / 최소 · 최대
class _CalcSheet extends StatefulWidget {
  const _CalcSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  State<_CalcSheet> createState() => _CalcSheetState();
}

class _CalcSheetState extends State<_CalcSheet> {
  int _level = 50;
  int _nature = 1; // 노력 (보정 없음)

  @override
  Widget build(BuildContext context) {
    final natures = widget.dex.natures(widget.lang);
    final n = natures.where((x) => x.$1 == _nature).firstOrNull;
    double mult(int stat) => n == null || n.$3 == n.$4
        ? 1
        : stat + 1 == n.$3
        ? 1.1
        : stat + 1 == n.$4
        ? 0.9
        : 1;
    final base = widget.mon.stats;
    TextStyle head = TextStyle(fontSize: Gp.t11, color: Gp.muted);
    return ListView(
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('계산 · 성격')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              SegmentedButton<int>(
                key: const ValueKey('dex-calc-level'),
                segments: const [
                  ButtonSegment(value: 50, label: Text('Lv 50')),
                  ButtonSegment(value: 100, label: Text('Lv 100')),
                ],
                selected: {_level},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _level = v.first), // STATE: 레벨
              ),
              const Spacer(),
              DropdownButton<int>(
                key: const ValueKey('dex-calc-nature'),
                value: _nature,
                onChanged: (v) => setState(() => _nature = v ?? 1), // STATE: 성격
                items: [
                  for (final x in natures)
                    DropdownMenuItem(
                      value: x.$1,
                      child: Text(
                        x.$3 == x.$4 ? x.$2 : '${x.$2}  +${tr(_statNames[x.$3 - 1])} −${tr(_statNames[x.$4 - 1])}',
                        style: const TextStyle(fontSize: Gp.t12),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Table(
            columnWidths: const {0: FlexColumnWidth(1.3)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  Text('', style: head),
                  Text(tr('종족값'), style: head, textAlign: TextAlign.end),
                  Text(tr('최소'), style: head, textAlign: TextAlign.end),
                  Text(tr('지금'), style: head, textAlign: TextAlign.end),
                  Text(tr('최대'), style: head, textAlign: TextAlign.end),
                ],
              ),
              for (var i = 0; i < 6; i++)
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Text(tr(_statNames[i]), style: const TextStyle(fontSize: Gp.t14)),
                    ),
                    Text(
                      '${base[i]}',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
                    ),
                    Text(
                      '${dexStat(i, base[i], level: _level, iv: 0, nature: i == 0 ? 1 : 0.9)}',
                      textAlign: TextAlign.end,
                    ),
                    Text(
                      '${dexStat(i, base[i], level: _level, nature: i == 0 ? 1 : mult(i))}',
                      key: ValueKey('dex-calc-now-$i'),
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: mult(i) > 1 ? Gp.sideFoe : (mult(i) < 1 ? Gp.sideUs : Gp.ink),
                      ),
                    ),
                    Text(
                      '${dexStat(i, base[i], level: _level, ev: 252, nature: i == 0 ? 1 : 1.1)}',
                      textAlign: TextAlign.end,
                    ),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 14),
          child: Text(
            tr('지금은 개체값 31 · 노력치 0, 최소는 개체값 0 · 성격 내림, 최대는 개체값 31 · 노력치 252 · 성격 올림이에요.'),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// 기술 시트 — 레벨 · 기술머신 · 알 · 가르침 (가장 새 게임 하나)
class _MovesSheet extends StatelessWidget {
  const _MovesSheet({required this.dex, required this.mon, required this.lang, required this.data});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;
  final Map<String, Object?> data;

  static const _methods = {1: '레벨', 4: '기술머신', 2: '알', 3: '가르침'};

  @override
  Widget build(BuildContext context) {
    final moves = jMap(data['moves']);
    final l = jMap(jMap(data['learn'])['${mon.id}']);
    final rows = [
      for (final r in jListOf(l['m']))
        if (r case [final num id, final num how, final num lv]) (id.toInt(), how.toInt(), lv.toInt()),
    ];
    final versions = dex.versionsOf(jInt(l['vg']));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sheetTitle(tr('기술')),
        if (versions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 6),
            child: Text(
              versions.map((v) => dex.nameOf('version', v, lang)).join(' · '),
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ),
        Expanded(
          child: ListView(
            children: [
              for (final e in _methods.entries)
                if (rows.where((r) => r.$2 == e.key).toList() case final list when list.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 4),
                    child: Text(
                      '${tr(e.value)} ${list.length}',
                      style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final r in list) _move(r, moves),
                ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }

  Widget _move((int, int, int) r, Map<String, Object?> moves) {
    final m = jListOf(moves['${r.$1}']);
    final type = m.isNotEmpty ? jStr(m[0]) : '';
    final cls = m.length > 1 ? jStr(m[1]) : '';
    final power = m.length > 2 ? jInt(m[2]) : 0;
    final acc = m.length > 3 ? jInt(m[3]) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              r.$2 == 1 ? (r.$3 <= 1 ? '—' : '${r.$3}') : '',
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ),
          DexTypeBadge(type, label: dex.typeName(type, lang), compact: true),
          const SizedBox(width: 8),
          Expanded(
            child: Text(dex.nameOf('move', r.$1, lang), style: const TextStyle(fontSize: Gp.t14)),
          ),
          Icon(
            switch (cls) {
              'physical' => Icons.sports_mma_outlined,
              'special' => Icons.blur_circular,
              _ => Icons.radio_button_unchecked,
            },
            size: 16,
            color: Gp.muted,
          ),
          SizedBox(
            width: 40,
            child: Text(
              power > 0 ? '$power' : '—',
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: Gp.t12),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              acc > 0 ? '$acc%' : '—',
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ),
        ],
      ),
    );
  }
}

// ── G-8e 서식지 ───────────────────────────────────────────────────────────────────

/// 만나는 방법 (PokeAPI encounter_methods) → 한국어 원본 · 아이콘
(String, IconData) dexMethod(String id) => switch (id) {
  'walk' => ('풀숲', Icons.grass),
  'old-rod' || 'good-rod' || 'super-rod' => ('낚시', Icons.phishing),
  'surf' || 'surf-spots' || 'super-rod-spots' => ('파도타기', Icons.waves),
  'rock-smash' => ('바위깨기', Icons.landscape_outlined),
  'headbutt' || 'headbutt-low' || 'headbutt-normal' || 'headbutt-high' => ('박치기', Icons.park_outlined),
  'gift' || 'gift-egg' => ('선물', Icons.card_giftcard),
  'only-one' || 'pokeflute' || 'squirt-bottle' || 'wailmer-pail' => ('한 마리', Icons.star_outline),
  'dark-grass' => ('짙은 풀숲', Icons.grass),
  'grass-spots' || 'cave-spots' || 'bridge-spots' => ('흔들리는 곳', Icons.blur_on),
  'cave' => ('동굴', Icons.terrain_outlined),
  _ => ('기타', Icons.place_outlined),
};

class _WhereTab extends StatefulWidget {
  const _WhereTab({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  State<_WhereTab> createState() => _WhereTabState();
}

class _WhereTabState extends State<_WhereTab> {
  int? _version;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: Pokedex.where(),
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const LoadingView();
      final dex = widget.dex;
      final lang = widget.lang;
      final m = widget.mon;
      final byVersion = jMap(snap.data?['${m.id}']);
      final versions = [for (final k in byVersion.keys) int.tryParse(k) ?? 0]..sort();
      final v = versions.contains(_version) ? _version! : versions.lastOrNull;
      final rows = [
        for (final r in jListOf(byVersion['$v']))
          if (r case [final num place, final num how, final num lo, final num hi])
            (place.toInt(), how.toInt(), lo.toInt(), hi.toInt()),
      ];
      return ListView(
        key: const ValueKey('dex-where'),
        padding: EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, navClearance(context)),
        children: [
          if (versions.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
              child: Text(
                tr('야생에서 만나는 곳이 정리된 게임이 아직 없어요.'),
                style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
              ),
            )
          else ...[
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                children: [
                  for (final x in versions.reversed)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        key: ValueKey('dex-where-$x'),
                        label: Text(dex.nameOf('version', x, lang)),
                        labelStyle: const TextStyle(fontSize: Gp.t12),
                        visualDensity: VisualDensity.compact,
                        selected: x == v,
                        onSelected: (_) => setState(() => _version = x), // STATE: 게임 → 그 게임 장소
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            for (final r in rows)
              Container(
                height: 44,
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: Gp.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        dex.nameOf('place', r.$1, lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Tooltip(
                      message: tr(dexMethod(dex.method(r.$2)).$1),
                      child: Icon(dexMethod(dex.method(r.$2)).$2, size: 16, color: Gp.muted),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      r.$3 == r.$4 ? 'Lv ${r.$3}' : 'Lv ${r.$3}–${r.$4}',
                      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          _DexRow(
            icon: Icons.adjust,
            label: tr('포획률'),
            value: '${m.catchRate} · ${(dexCatchChance(m.catchRate) * 100).toStringAsFixed(1)}%',
          ),
          _DexRow(icon: Icons.auto_awesome_outlined, label: tr('색이 다른 포켓몬'), value: '1 / 4096'),
          _DexRow(icon: Icons.public, label: tr('나오는 게임'), value: '${versions.length}'),
        ],
      );
    },
  );
}

// ── G-8f 수집 ─────────────────────────────────────────────────────────────────────

class _CollectTab extends StatefulWidget {
  const _CollectTab({required this.mon, required this.lang, required this.loaders});
  final DexMon mon;
  final DexLang lang;
  final Loaders loaders;

  @override
  State<_CollectTab> createState() => _CollectTabState();
}

class _CollectTabState extends State<_CollectTab> {
  late final Future<List<TagBook>> _tags = TagAtlas.all();
  late final Future<List<Kit>> _kits = widget.loaders.kits(const ['pokemon']).catchError((_) => <Kit>[]);
  late final Future<List<CardBook>> _cards = PokemonCards.all().catchError((_) => <CardBook>[]);

  /// 상품 이름에 이 포켓몬 이름이 들었나 — 두 글자 이하 이름(뮤 · 삐 …)은 한 낱말일 때만
  bool _named(Kit k) {
    for (final n in [jStr(widget.mon.names['ko']), jStr(widget.mon.names['ja'])]) {
      if (n.isEmpty) continue;
      for (final text in [k.nameKo, k.nameJa]) {
        if (n.length > 2 ? text.contains(n) : text.split(RegExp(r'[\s()（）「」/·・,]+')).contains(n)) return true;
      }
    }
    return false;
  }

  late final Future<(List<TagBook>, List<Kit>, List<CardBook>)> _all = Future.wait([
    _tags,
    _kits,
    _cards,
  ]).then((v) => (v[0] as List<TagBook>, v[1] as List<Kit>, v[2] as List<CardBook>));

  @override
  Widget build(BuildContext context) => FutureBuilder<(List<TagBook>, List<Kit>, List<CardBook>)>(
    future: _all,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const LoadingView();
      final (books, kits, cardBooks) = snap.data ?? (const <TagBook>[], const <Kit>[], const <CardBook>[]);
      final mine = [
        for (final k in kits)
          if (_named(k)) k,
      ];
      final sections = <Widget>[];
      // 포켓몬 카드 (지역 순서: 한국 → 일본 → 대만 → 중국 → 미국, 새 확장팩부터)
      final pcards = [
        for (final b in cardBooks)
          for (final c in b.cards)
            if (c.dex == widget.mon.id) c,
      ];
      if (pcards.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-cards'),
            icon: Icons.style_outlined,
            title: tr('포켓몬 카드'),
            count: pcards.length,
            child: SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pcards.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => SizedBox(
                  width: 93,
                  child: PokeCardTile(
                    card: pcards[i],
                    onTap: () => showPokeCardSheet(context, pcards[i], loaders: widget.loaders),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      for (final g in TagGame.values) {
        final seen = <String>{};
        final cards = [
          for (final b in books)
            if (b.game == g)
              for (final c in b.cards)
                if (c.dex == widget.mon.id && seen.add(c.id)) (c, b),
        ];
        if (cards.isEmpty) continue;
        sections.add(
          _section(
            key: ValueKey('dex-collect-${g.name}'),
            logo: tagGameCover(g),
            title: g.label,
            count: cards.length,
            child: SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cards.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => GestureDetector(
                  key: ValueKey('dex-tag-${cards[i].$1.id}'),
                  onTap: () => showTagSheet(context, cards[i].$1, book: cards[i].$2),
                  child: Container(
                    width: 84,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
                    child: Column(
                      children: [
                        Expanded(child: AppImage(cards[i].$1.image, fit: BoxFit.contain)),
                        const SizedBox(height: 3),
                        Text(
                          cards[i].$1.number,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      if (mine.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-kits'),
            icon: Icons.inventory_2_outlined,
            title: tr('상품'),
            count: mine.length,
            child: SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: mine.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => SizedBox(
                  width: 120,
                  child: ProductTile(
                    image: mine[i].image,
                    title: mine[i].name,
                    onTap: () => openKitDetail(context, mine[i], loaders: widget.loaders, list: mine),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      if (sections.isEmpty) {
        return EmptyView(icon: Icons.collections_outlined, message: tr('이 포켓몬의 태그 · 상품이 아직 없어요'));
      }
      return ListView(
        key: const ValueKey('dex-collect'),
        padding: EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, navClearance(context)),
        children: sections,
      );
    },
  );

  Widget _section({
    Key? key,
    String logo = '',
    IconData? icon,
    required String title,
    required int count,
    required Widget child,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (logo.isNotEmpty)
              SizedBox(height: 26, width: 90, child: AppImage(logo, fit: BoxFit.contain))
            else ...[
              if (icon != null) Icon(icon, size: Gp.iS, color: Gp.accent),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
              ),
            ],
            const Spacer(),
            Text(
              '$count',
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}
