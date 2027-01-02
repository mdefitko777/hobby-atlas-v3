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
// │ G-8e │ _WhereTab                          │ 게임마다 나오는 곳 · Lv · 포획률 · 이로치 · 다른 게임 │
// │ G-8f │ _CollectTab                        │ 이 포켓몬의 MEZASTAR · Frienda 태그 · 상품          │
// └──────┴───────────────────────────────────┴───────────────────────────────────────────┘
// 도감 글(이름 · 설명 · 타입 …)은 네 말에서 고른다 (위 번역 아이콘, UserStore.dexLang). 화면 글은 앱 말 그대로.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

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
import '../j_announcement_screen.dart' show articleViewSupported;
import '../r_mezastar_screen.dart' show showTagSheet, tagGameCover;
import '../z_region_map_screen.dart' show openRegionMap;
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
                      final g = SideGrid.of(context, box.maxWidth, open: pane.open || pane.horizontal, flush: true);
                      return CustomScrollView(
                        key: ValueKey('dex-grid-$_gen'),
                        slivers: [
                          g.sliver(shown.length, (context, i) {
                            final m = shown[i];
                            final liked = store.dexLiked.contains(m.id);
                            return GuideCell(
                              flush: true,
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
  bool _back = false;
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
            key: ValueKey('dex-art-${style.name}-$_shiny-$_back'),
            url: _back
                ? style.backUrl(m.id, shiny: _shiny && style != DexArtStyle.kanto)
                : style.url(m.id, shiny: _shiny && style != DexArtStyle.kanto),
            pixel: style.pixel || _back,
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
                tip: tr('이로치'),
                onTap: () => setState(() => _shiny = !_shiny), // STATE: 이로치 그림
              ),
              ToolIcon(
                key: const ValueKey('dex-back'),
                icon: Icons.flip,
                color: _back ? Gp.accent : null,
                tip: tr('뒷모습'),
                onTap: () => setState(() => _back = !_back), // STATE: 앞 ↔ 뒷모습
              ),
              _CryButton(id: m.id),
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

/// 울음소리 단추 — 소리 패키지 없이 보이지 않는 1×1 웹뷰의 <audio> 로 (지역 지도와 같은 방법, 네이티브 코드 추가 없음)
class _CryButton extends StatefulWidget {
  const _CryButton({required this.id});
  final int id;

  @override
  State<_CryButton> createState() => _CryButtonState();
}

class _CryButtonState extends State<_CryButton> {
  WebViewController? _web;

  Future<void> _play() async {
    if (_web case final web?) {
      await web.runJavaScript('var a=document.querySelector("audio");a.currentTime=0;a.play();');
      return;
    }
    if (!articleViewSupported) return; // 테스트 · 웹뷰 없는 곳
    final web = WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted);
    if (web.platform case final AndroidWebViewController android) android.setMediaPlaybackRequiresUserGesture(false);
    await web.loadHtmlString('<html><body><audio autoplay src="${dexCryUrl(widget.id)}"></audio></body></html>');
    if (mounted) setState(() => _web = web); // STATE: 소리 웹뷰를 붙인다 (한 번)
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      ToolIcon(key: const ValueKey('dex-cry'), icon: Icons.volume_up_outlined, tip: tr('울음소리'), onTap: _play),
      if (_web case final web?) Positioned(left: 0, top: 0, width: 1, height: 1, child: WebViewWidget(controller: web)),
    ],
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
              child: SizedBox(
                height: 42,
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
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
                    TabLine(on: i == selected, width: 32),
                  ],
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

/// 게임 로고 한 줄 (소안 도감_로고줄.png A) — 새 게임이 왼쪽. 고른 칸 = 원래 색 + 초록 테두리, 나머지 = 흐리게.
/// [versions] 는 로고 묶음마다 대표 게임 번호 하나 (dexVersionGroupKey 로 미리 묶음).
class _VersionLogoRow extends StatelessWidget {
  const _VersionLogoRow({
    required this.versions,
    required this.selected,
    required this.onPick,
    required this.dex,
    required this.lang,
    required this.keyPrefix,
  });
  final List<int> versions;
  final int? selected;
  final ValueChanged<int> onPick;
  final Pokedex dex;
  final DexLang lang;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: versions.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (context, i) {
        final v = versions[i];
        final on = v == selected;
        final logo = dexVersionLogo(v);
        final name = dex.nameOf('version', v, lang);
        return Tooltip(
          message: name,
          child: GestureDetector(
            key: ValueKey('$keyPrefix-$v'),
            onTap: () => onPick(v),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: Gp.bg,
                borderRadius: BorderRadius.circular(Gp.rSmall),
                border: Border.all(color: on ? Gp.accent : Colors.transparent, width: 2),
              ),
              child: Opacity(
                opacity: on ? 1 : 0.45,
                child: logo == null
                    ? Center(
                        child: Text(
                          name,
                          style: TextStyle(fontSize: Gp.t11, fontWeight: on ? FontWeight.w700 : FontWeight.w400),
                        ),
                      )
                    : Image.asset(logo, height: 28, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// 게임 번호들을 로고 묶음으로 — 묶음마다 가장 새 게임 하나, 새 것부터
List<int> _logoGroups(Iterable<int> versions) {
  final best = <String, int>{};
  for (final v in versions) {
    final k = dexVersionGroupKey(v);
    if (best[k] == null || dexNewerFirst(best[k]!, v) > 0) best[k] = v; // v 가 더 새 것
  }
  return best.values.toList()..sort(dexNewerFirst);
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
          _DexRow(
            key: const ValueKey('dex-story-more'),
            icon: Icons.menu_book_outlined,
            label: tr('이야기'),
            onTap: () => showGpSheet<void>(
              context,
              heightFactor: 0.85,
              builder: (_) => _StorySheet(dex: dex, mon: m, lang: lang),
            ),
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
      // 같은 로고(본편 + 추가 콘텐츠)는 가장 새 글 하나
      final byGroup = <String, (int, String)>{};
      for (final r in [...rows]..sort((a, b) => dexNewerFirst(b.$1, a.$1))) {
        byGroup[dexVersionGroupKey(r.$1)] = r; // 옛 것부터 덮어써서 묶음마다 가장 새 글
      }
      final shown = byGroup.values.toList()..sort((a, b) => dexNewerFirst(a.$1, b.$1));
      final pick = shown.where((r) => r.$1 == _version).firstOrNull ?? shown.firstOrNull;
      return Container(
        key: const ValueKey('dex-story'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (shown.isNotEmpty)
              _VersionLogoRow(
                versions: [for (final r in shown) r.$1],
                selected: pick?.$1,
                onPick: (v) => setState(() => _version = v), // STATE: 게임 로고 → 그 게임 설명
                dex: widget.dex,
                lang: widget.lang,
                keyPrefix: 'dex-story',
              ),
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
          if (mon.tier.isNotEmpty)
            _DexRow(
              key: const ValueKey('dex-tier'),
              icon: Icons.leaderboard_outlined,
              label: tr('등급'),
              value: mon.tier['s'] ?? mon.tier['n'] ?? '',
              onTap: () => showGpSheet<void>(context, builder: (_) => _tierSheet(mon)),
            ),
          _DexRow(
            key: const ValueKey('dex-tools'),
            icon: Icons.handyman_outlined,
            label: tr('도구'),
            onTap: () => showGpSheet<void>(
              context,
              builder: (_) => _ToolsSheet(dex: dex, mon: mon, lang: lang),
            ),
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
        _sheetTitle(tr('피해 배율')),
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
        tr('공격 유리'),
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
      final all = [for (final k in byVersion.keys) int.tryParse(k) ?? 0];
      final versions = _logoGroups(all); // 로고 묶음마다 하나, 새 것부터
      final v = versions.contains(_version) ? _version! : versions.firstOrNull;
      // 고른 로고 묶음의 게임(본편 + 추가 콘텐츠) 장소를 합친다
      final seen = <(int, int)>{};
      final rows = [
        for (final x in all)
          if (v != null && dexVersionGroupKey(x) == dexVersionGroupKey(v))
            for (final r in jListOf(byVersion['$x']))
              if (r case [
                final num place,
                final num how,
                final num lo,
                final num hi,
              ] when seen.add((place.toInt(), how.toInt())))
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
            _VersionLogoRow(
              versions: versions,
              selected: v,
              onPick: (x) => setState(() => _version = x), // STATE: 게임 로고 → 그 게임 장소
              dex: dex,
              lang: lang,
              keyPrefix: 'dex-where',
            ),
            if (dexMapVersions[v] case final mapVersion?)
              _DexRow(
                key: const ValueKey('dex-where-map'),
                icon: Icons.map_outlined,
                label: tr('관동 지도'),
                onTap: () => openRegionMap(context, version: mapVersion, mon: m.id),
              )
            else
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
            key: const ValueKey('dex-where-catch'),
            icon: Icons.adjust,
            label: tr('포획률'),
            value: '${(dexCatchChance(m.catchRate) * 100).toStringAsFixed(1)}%',
            onTap: () => showGpSheet<void>(context, builder: (_) => _CatchSheet(mon: m)),
          ),
          _DexRow(
            key: const ValueKey('dex-where-shiny'),
            icon: Icons.auto_awesome_outlined,
            label: tr('이로치'),
            value: '1 / 4096',
            onTap: () => showGpSheet<void>(context, builder: (_) => _shinySheet()),
          ),
          _DexRow(
            key: const ValueKey('dex-where-other'),
            icon: Icons.public,
            label: tr('다른 게임'),
            value: '${versions.length}',
            onTap: () => showGpSheet<void>(
              context,
              tall: true,
              builder: (_) => _OtherGamesSheet(dex: dex, mon: m, lang: lang, versions: versions),
            ),
          ),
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
      // 메자스타: 한국 → 대만 · 홍콩에만 있는 것(한국에 아직 없음, ♡ 면 🔔 기다리는 중) → 일본판(접어 둠)
      final store = Marks.of(context).store;
      final waiting = store.dexLiked.contains(widget.mon.id);
      List<(TagCard, TagBook)> pick(bool Function(TagBook) where, {Set<String> skip = const {}}) {
        final seen = <String>{...skip};
        return [
          for (final b in books)
            if (where(b))
              for (final c in b.cards)
                if (c.dex == widget.mon.id && seen.add(c.tagId)) (c, b),
        ];
      }

      final kr = pick((b) => b.game == TagGame.mezastar && b.region.id == 'KR');
      final krIds = {for (final (c, _) in kr) c.tagId};
      final abroad = pick(
        (b) => b.game == TagGame.mezastar && (b.region.id == 'TW' || b.region.id == 'HK'),
        skip: krIds,
      );
      final jp = pick((b) => b.game == TagGame.mezastar && b.region.id == 'JP', skip: krIds);
      final frienda = pick((b) => b.game == TagGame.frienda);
      Widget row(List<(TagCard, TagBook)> list, {required Widget? Function(TagCard) mark}) => SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => _tagTile(list[i].$1, list[i].$2, mark(list[i].$1)),
        ),
      );
      Widget heart(TagCard c) => store.tagLiked.contains(c.id)
          ? _CornerMark(child: LikedIcon(filled: true, size: 14))
          : const SizedBox.shrink();
      if (kr.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-mezastar-kr'),
            lead: [const RegionFlag('KR', height: 18), const SizedBox(width: 8), _setLogo(kr)],
            child: row(kr, mark: heart),
          ),
        );
      }
      if (abroad.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-mezastar-abroad'),
            lead: [
              for (final r in {for (final (_, b) in abroad) b.region.id}) ...[
                RegionFlag(r, height: 18),
                const SizedBox(width: 8),
              ],
              Text(
                tr('한국 미출시'),
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
            ],
            trail: ToolIcon(
              key: const ValueKey('dex-collect-wait'),
              icon: waiting ? Icons.notifications_active : Icons.notifications_none,
              color: waiting ? Gp.accent : null,
              tip: tr('한국 출시 알림'),
              onTap: () => store.toggleDexLiked(widget.mon.id), // STATE: ♡ = 기다리기 (도감 위 ♡ 와 같은 값)
            ),
            child: row(
              abroad,
              mark: (_) =>
                  waiting ? _CornerMark(child: Icon(Icons.notifications_active, size: 14, color: Gp.accent)) : null,
            ),
          ),
        );
      }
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
            lead: [
              Icon(Icons.style_outlined, size: Gp.iS, color: Gp.accent),
              const SizedBox(width: 6),
              Text(
                tr('카드'),
                style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
              ),
            ],
            trail: Text(
              '${pcards.length}',
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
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
      if (jp.isNotEmpty) {
        sections.add(
          ExpansionTile(
            key: const ValueKey('dex-collect-mezastar-jp'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 12),
            title: Row(
              children: [
                const RegionFlag('JP', height: 18),
                const SizedBox(width: 8),
                Text(
                  tr('일본판'),
                  style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            children: [row(jp, mark: heart)],
          ),
        );
      }
      if (frienda.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-frienda'),
            lead: [
              SizedBox(height: 26, width: 90, child: AppImage(tagGameCover(TagGame.frienda), fit: BoxFit.contain)),
            ],
            child: row(frienda, mark: heart),
          ),
        );
      }
      if (mine.isNotEmpty) {
        sections.add(
          _section(
            key: const ValueKey('dex-collect-kits'),
            lead: [
              Icon(Icons.inventory_2_outlined, size: Gp.iS, color: Gp.accent),
              const SizedBox(width: 6),
              Text(
                tr('상품'),
                style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
              ),
            ],
            trail: Text(
              '${mine.length}',
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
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

  Widget _section({Key? key, required List<Widget> lead, Widget? trail, required Widget child}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 32, child: Row(children: [...lead, const Spacer(), ?trail])),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  /// 가장 새 탄의 로고 (없으면 게임 로고)
  Widget _setLogo(List<(TagCard, TagBook)> list) {
    TagSet? best;
    for (final (c, b) in list) {
      for (final id in c.setIds) {
        final s = b.set(id);
        if (s != null && s.logo.isNotEmpty && (best == null || s.date.compareTo(best.date) > 0)) best = s;
      }
    }
    return SizedBox(
      height: 30,
      width: 130,
      child: Align(
        alignment: Alignment.centerLeft,
        child: AppImage(best?.logo ?? tagGameCover(TagGame.mezastar), fit: BoxFit.contain),
      ),
    );
  }

  Widget _tagTile(TagCard c, TagBook b, Widget? mark) => GestureDetector(
    key: ValueKey('dex-tag-${c.id}'),
    onTap: () => showTagSheet(context, c, book: b),
    child: Container(
      width: 84,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
      child: Stack(
        children: [
          Positioned.fill(child: AppImage(c.image, fit: BoxFit.contain)),
          if (mark != null) Positioned(left: 0, bottom: 0, child: mark),
        ],
      ),
    ),
  );
}

/// 칸 왼쪽 아래 둥근 표시 (♡ · 🔔)
class _CornerMark extends StatelessWidget {
  const _CornerMark({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Gp.bg, shape: BoxShape.circle),
    child: child,
  );
}

// ── 도감 시트들 (이야기 · 등급 · 도구 · 포획률 · 이로치 · 다른 게임) ─────────────────────────

/// 이야기 시트 — 게임마다 도감 설명 (로고 + 글) · 말마다 이름
class _StorySheet extends StatelessWidget {
  const _StorySheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: Pokedex.text(lang),
    builder: (context, snap) {
      final rows = [
        for (final r in jListOf(snap.data?['${mon.id}']))
          if (r case [final num v, final String t]) (v.toInt(), t),
      ]..sort((a, b) => dexNewerFirst(a.$1, b.$1)); // 새 게임부터
      return ListView(
        key: const ValueKey('dex-story-sheet'),
        children: [
          _sheetTitle(tr('이야기')),
          for (final (v, t) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _VersionMark(dex: dex, version: v, lang: lang),
                  const SizedBox(height: 4),
                  Text(t, style: const TextStyle(fontSize: Gp.t14, height: 1.5)),
                ],
              ),
            ),
          if (snap.connectionState == ConnectionState.done && rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Gp.gutter),
              child: Text(tr('도감 설명이 아직 없어요'), style: TextStyle(color: Gp.muted)),
            ),
          const SizedBox(height: 8),
          _namesBlock(mon),
          const SizedBox(height: 16),
        ],
      );
    },
  );
}

/// 이름 (말마다) — 이야기 · 도구 › 이름 번역
Widget _namesBlock(DexMon mon) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [_sheetTitle(tr('이름')), for (final l in DexLang.values) _kv(l.selfName, dexPick(mon.names, l))],
);

/// 게임 로고 작은 것 (없으면 이름)
class _VersionMark extends StatelessWidget {
  const _VersionMark({required this.dex, required this.version, required this.lang, this.height = 22});
  final Pokedex dex;
  final int version;
  final DexLang lang;
  final double height;

  @override
  Widget build(BuildContext context) {
    final logo = dexVersionLogo(version);
    final name = dex.nameOf('version', version, lang);
    if (logo == null) {
      return Text(
        name,
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted, fontWeight: FontWeight.w700),
      );
    }
    return Tooltip(
      message: name,
      child: Image.asset(logo, height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
    );
  }
}

/// 등급 시트 — Smogon 싱글 · 더블 · 내셔널 도감
Widget _tierSheet(DexMon mon) => ListView(
  shrinkWrap: true,
  children: [
    _sheetTitle(tr('등급')),
    if (mon.tier['s'] case final t?) _kv(tr('싱글'), t),
    if (mon.tier['d'] case final t?) _kv(tr('더블'), t),
    if (mon.tier['n'] case final t?) _kv(tr('내셔널 도감'), t),
    Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 16),
      child: Text(
        tr('Smogon 대전 등급이에요. Uber 가 가장 세고, OU · UU · RU · NU · PU · ZU 순서로 내려가요. LC 는 진화 전 포켓몬끼리 겨루는 등급이에요.'),
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted, height: 1.4),
      ),
    ),
  ],
);

/// 도구 시트 — 네 칸 격자
class _ToolsSheet extends StatelessWidget {
  const _ToolsSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  Widget build(BuildContext context) {
    void open(Widget Function(BuildContext) b, {bool tall = true}) =>
        showGpSheet<void>(context, tall: tall, builder: b);
    final tools = [
      ('iv', Icons.calculate_outlined, '개체값', () => open((_) => _IvSheet(dex: dex, mon: mon, lang: lang))),
      ('speed', Icons.speed, '스피드 비교', () => open((_) => _SpeedSheet(dex: dex, mon: mon, lang: lang))),
      ('compare', Icons.compare_arrows, '비교', () => open((_) => _CompareSheet(dex: dex, mon: mon, lang: lang))),
      ('catch', Icons.adjust, '포획률', () => open((_) => _CatchSheet(mon: mon))),
      ('candy', Icons.cake_outlined, '경험 사탕', () => open((_) => _CandySheet(mon: mon))),
      ('egg', Icons.egg_outlined, '알 기술', () => open((_) => _EggMovesSheet(dex: dex, mon: mon, lang: lang))),
      ('names', Icons.translate, '이름 번역', () => open((_) => ListView(shrinkWrap: true, children: [_namesBlock(mon)]))),
      ('shiny', Icons.auto_awesome_outlined, '이로치', () => open((_) => _shinySheet(), tall: false)),
    ];
    return ListView(
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('도구')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.9,
            children: [
              for (final (k, icon, label, onTap) in tools)
                InkWell(
                  key: ValueKey('dex-tool-$k'),
                  borderRadius: BorderRadius.circular(Gp.radius),
                  onTap: onTap,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
                        child: Icon(icon, color: Gp.accent),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(label),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: Gp.t12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// 이로치 시트 — 만날 확률
Widget _shinySheet() => ListView(
  shrinkWrap: true,
  children: [
    _sheetTitle(tr('이로치')),
    _kv(tr('6세대 이후'), '1 / 4096'),
    _kv(tr('빛나는부적'), '1 / 1365'),
    _kv(tr('국제 교배'), '1 / 683'),
    _kv(tr('국제 교배 · 빛나는부적'), '1 / 512'),
    _kv(tr('2~5세대'), '1 / 8192'),
    const SizedBox(height: 16),
  ],
);

/// 포획률 계산 — 볼 · HP · 상태
class _CatchSheet extends StatefulWidget {
  const _CatchSheet({required this.mon});
  final DexMon mon;

  @override
  State<_CatchSheet> createState() => _CatchSheetState();
}

class _CatchSheetState extends State<_CatchSheet> {
  int _ball = 0;
  double _hp = 1;
  int _status = 0;

  static const _statuses = [('없음', 1.0), ('잠듦', 2.5), ('얼음', 2.5), ('마비', 1.5), ('화상', 1.5), ('독', 1.5)];

  @override
  Widget build(BuildContext context) {
    final ball = dexBalls[_ball];
    final p = dexCatchChanceWith(widget.mon.catchRate, ball: ball.$3, hp: _hp, status: _statuses[_status].$2);
    return ListView(
      key: const ValueKey('dex-catch-sheet'),
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 10),
          child: Row(
            children: [
              Text(
                tr('포획률'),
                style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '${(p * 100).toStringAsFixed(1)}%',
                key: const ValueKey('dex-catch-result'),
                style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            children: [
              for (final (i, b) in dexBalls.indexed)
                Tooltip(
                  message: b.$4.isEmpty ? tr(b.$2) : '${tr(b.$2)} · ${tr(b.$4)}',
                  child: GestureDetector(
                    key: ValueKey('dex-catch-ball-${b.$1}'),
                    onTap: () => setState(() => _ball = i), // STATE: 볼
                    child: Container(
                      width: 46,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: Gp.panel,
                        shape: BoxShape.circle,
                        border: Border.all(color: i == _ball ? Gp.accent : Colors.transparent, width: 2),
                      ),
                      child: Image.network(
                        dexItemIcon(b.$1),
                        filterQuality: FilterQuality.none,
                        errorBuilder: (_, _, _) => Icon(Icons.circle_outlined, color: Gp.faint),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
          child: Text(
            ball.$4.isEmpty
                ? '${tr(ball.$2)} ×${ball.$3 >= 255 ? '∞' : ball.$3}'
                : '${tr(ball.$2)} ×${ball.$3} · ${tr(ball.$4)}',
            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              const Text(
                'HP',
                style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('dex-catch-hp'),
                  value: _hp,
                  min: 0.01,
                  divisions: 99,
                  onChanged: (v) => setState(() => _hp = v), // STATE: 남은 HP
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${(_hp * 100).round()}%',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: Gp.t12),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              for (final (i, s) in _statuses.indexed)
                InkWell(
                  key: ValueKey('dex-catch-status-$i'),
                  onTap: () => setState(() => _status = i), // STATE: 상태 이상
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(2, 8, 2, 4),
                    margin: const EdgeInsets.only(right: 14),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: i == _status ? Gp.ink : Colors.transparent, width: 2)),
                    ),
                    child: Text(
                      tr(s.$1),
                      style: TextStyle(
                        fontSize: Gp.t14,
                        fontWeight: i == _status ? FontWeight.w700 : FontWeight.w400,
                        color: i == _status ? Gp.ink : Gp.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 16),
          child: Text(
            trf('이 포켓몬의 포획률은 {n}이에요. 공 하나를 던졌을 때 잡힐 확률이에요.', {'n': '${widget.mon.catchRate}'}),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// 개체값 계산 — 레벨 · 성격 · 실제 능력치 → 개체값 범위 (노력치 0)
class _IvSheet extends StatefulWidget {
  const _IvSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  State<_IvSheet> createState() => _IvSheetState();
}

class _IvSheetState extends State<_IvSheet> {
  int _level = 50;
  int _nature = 1;
  final _stats = List<int?>.filled(6, null);

  @override
  Widget build(BuildContext context) {
    final natures = widget.dex.natures(widget.lang);
    final n = natures.where((x) => x.$1 == _nature).firstOrNull;
    double mult(int i) => n == null || n.$3 == n.$4 ? 1 : (i + 1 == n.$3 ? 1.1 : (i + 1 == n.$4 ? 0.9 : 1));
    final base = widget.mon.stats;
    return ListView(
      key: const ValueKey('dex-iv-sheet'),
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('개체값')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [
              SizedBox(
                width: 90,
                child: TextFormField(
                  key: const ValueKey('dex-iv-level'),
                  initialValue: '$_level',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Lv', isDense: true),
                  onChanged: (v) => setState(() => _level = (int.tryParse(v) ?? 50).clamp(1, 100)), // STATE: 레벨
                ),
              ),
              const Spacer(),
              DropdownButton<int>(
                value: _nature,
                onChanged: (v) => setState(() => _nature = v ?? 1), // STATE: 성격
                items: [
                  for (final x in natures)
                    DropdownMenuItem(
                      value: x.$1,
                      child: Text(x.$2, style: const TextStyle(fontSize: Gp.t12)),
                    ),
                ],
              ),
            ],
          ),
        ),
        for (var i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(tr(_statNames[i]), style: const TextStyle(fontSize: Gp.t14)),
                ),
                SizedBox(
                  width: 90,
                  child: TextField(
                    key: ValueKey('dex-iv-stat-$i'),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(hintText: tr('능력치'), isDense: true),
                    onChanged: (v) => setState(() => _stats[i] = int.tryParse(v)), // STATE: 실제 능력치
                  ),
                ),
                const Spacer(),
                Text(
                  switch (_stats[i]) {
                    null => '—',
                    final s => switch (dexIvRange(i, base[i], s, level: _level, nature: i == 0 ? 1 : mult(i))) {
                      null => tr('해당 값 없음'),
                      (final a, final b) when a == b => '$a',
                      (final a, final b) => '$a–$b',
                    },
                  },
                  key: ValueKey('dex-iv-out-$i'),
                  style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 16),
          child: Text(
            tr('노력치가 0일 때 그 능력치가 나오는 개체값이에요.'),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
        ),
      ],
    );
  }
}

/// 스피드 비교 — Lv 50 최고 스피드(개체값 31 · 노력치 252 · 성격 올림)가 비슷한 포켓몬
class _SpeedSheet extends StatelessWidget {
  const _SpeedSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  Widget build(BuildContext context) {
    int fast(DexMon m) => dexStat(5, m.stats[5], level: 50, ev: 252, nature: 1.1);
    final sorted = [...dex.all.where((m) => m.stats.length == 6)]
      ..sort((a, b) => b.stats[5].compareTo(a.stats[5]) != 0 ? b.stats[5].compareTo(a.stats[5]) : a.id.compareTo(b.id));
    final at = sorted.indexWhere((m) => m.id == mon.id);
    final near = sorted.sublist(math.max(0, at - 8), math.min(sorted.length, at + 9));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sheetTitle(tr('스피드 비교')),
        Expanded(
          child: ListView(
            key: const ValueKey('dex-speed-sheet'),
            children: [
              for (final m in near)
                Container(
                  color: m.id == mon.id ? Gp.accent.withValues(alpha: 0.12) : null,
                  padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(width: 36, height: 36, child: AppImage(DexArt.icon(m.id), fit: BoxFit.contain)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(m.name(lang), style: const TextStyle(fontSize: Gp.t14)),
                      ),
                      Text(
                        '${m.stats[5]}',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                      SizedBox(
                        width: 56,
                        child: Text(
                          '${fast(m)}',
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 16),
                child: Text(
                  tr('가운데 숫자는 종족값, 오른쪽은 Lv 50 에서 개체값 31 · 노력치 252 · 성격 올림일 때 스피드예요.'),
                  style: TextStyle(fontSize: Gp.t11, color: Gp.muted, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 비교 — 다른 포켓몬 하나를 골라 종족값 나란히
class _CompareSheet extends StatefulWidget {
  const _CompareSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  State<_CompareSheet> createState() => _CompareSheetState();
}

class _CompareSheetState extends State<_CompareSheet> {
  String _q = '';
  DexMon? _other;

  @override
  Widget build(BuildContext context) {
    final a = widget.mon;
    final b = _other;
    final hits = _q.isEmpty ? const <DexMon>[] : widget.dex.all.where((m) => m.matches(_q)).take(30).toList();
    Widget head(DexMon m) => Column(
      children: [
        SizedBox(width: 48, height: 48, child: AppImage(DexArt.official(m.id), fit: BoxFit.contain)),
        Text(
          m.name(widget.lang),
          style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sheetTitle(tr('비교')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: TextField(
            key: const ValueKey('dex-compare-search'),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('포켓몬 이름'), isDense: true),
            onChanged: (v) => setState(() => _q = v), // STATE: 비교할 포켓몬 찾기
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              if (b == null || _q.isNotEmpty)
                for (final m in hits)
                  ListTile(
                    key: ValueKey('dex-compare-pick-${m.id}'),
                    dense: true,
                    leading: SizedBox(width: 36, child: AppImage(DexArt.icon(m.id), fit: BoxFit.contain)),
                    title: Text(m.name(widget.lang)),
                    onTap: () => setState(() {
                      _other = m; // STATE: 비교할 포켓몬
                      _q = '';
                      FocusScope.of(context).unfocus();
                    }),
                  ),
              if (b != null && _q.isEmpty) ...[
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [head(a), head(b)]),
                for (var i = 0; i < 6; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${a.stats[i]}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: Gp.t14,
                              fontWeight: a.stats[i] > b.stats[i] ? FontWeight.w800 : FontWeight.w400,
                              color: a.stats[i] > b.stats[i] ? Gp.accent : Gp.ink,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: Text(
                            tr(_statNames[i]),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${b.stats[i]}',
                            key: ValueKey('dex-compare-b-$i'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: Gp.t14,
                              fontWeight: b.stats[i] > a.stats[i] ? FontWeight.w800 : FontWeight.w400,
                              color: b.stats[i] > a.stats[i] ? Gp.accent : Gp.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${a.total}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      SizedBox(
                        width: 56,
                        child: Text(
                          tr('합계'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${b.total}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }
}

/// 경험 사탕 — 지금 레벨에서 Lv 100 까지 경험치와 사탕 수 (XL 30000 · L 10000 · M 3000 · S 800 · XS 100)
class _CandySheet extends StatefulWidget {
  const _CandySheet({required this.mon});
  final DexMon mon;

  @override
  State<_CandySheet> createState() => _CandySheetState();
}

class _CandySheetState extends State<_CandySheet> {
  double _from = 1;
  double _to = 100;

  static const _candies = [('XL', 30000), ('L', 10000), ('M', 3000), ('S', 800), ('XS', 100)];

  @override
  Widget build(BuildContext context) {
    final g = widget.mon.growth;
    final need = math.max(0, dexExpAt(g, _to.round()) - dexExpAt(g, _from.round()));
    var left = need;
    final counts = <(String, int)>[];
    for (final (name, exp) in _candies) {
      final n = left ~/ exp;
      if (n > 0) counts.add((name, n));
      left -= n * exp;
    }
    if (left > 0) counts.add(('XS', (counts.lastOrNull?.$1 == 'XS' ? counts.removeLast().$2 : 0) + 1));
    return ListView(
      key: const ValueKey('dex-candy-sheet'),
      shrinkWrap: true,
      children: [
        _sheetTitle(tr('경험 사탕')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Text(
            'Lv ${_from.round()} → Lv ${_to.round()}',
            style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800),
          ),
        ),
        RangeSlider(
          values: RangeValues(_from, _to),
          min: 1,
          max: 100,
          divisions: 99,
          onChanged: (v) => setState(() {
            _from = v.start; // STATE: 레벨 범위
            _to = v.end;
          }),
        ),
        _kv(tr('경험치'), '$need'),
        _kv(tr('사탕'), counts.map((c) => '${c.$1} ×${c.$2}').join('  ')),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// 알 기술 — 기술 표에서 알(방법 2)만
class _EggMovesSheet extends StatelessWidget {
  const _EggMovesSheet({required this.dex, required this.mon, required this.lang});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: Pokedex.moves(),
    builder: (context, snap) {
      final moves = jMap(snap.data?['moves']);
      final rows = [
        for (final r in jListOf(jMap(jMap(snap.data?['learn'])['${mon.id}'])['m']))
          if (r case [final num id, 2, ...]) id.toInt(),
      ];
      return ListView(
        key: const ValueKey('dex-egg-sheet'),
        shrinkWrap: true,
        children: [
          _sheetTitle(tr('알 기술')),
          if (snap.connectionState == ConnectionState.done && rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
              child: Text(tr('알로 배우는 기술이 없어요.'), style: TextStyle(color: Gp.muted)),
            ),
          for (final id in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 5),
              child: Row(
                children: [
                  if (jListOf(moves['$id']) case [final String type, ...]) ...[
                    DexTypeBadge(type, label: dex.typeName(type, lang), compact: true),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(dex.nameOf('move', id, lang), style: const TextStyle(fontSize: Gp.t14)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
        ],
      );
    },
  );
}

/// 다른 게임 — 포켓몬 GO 능력치 · 나오는 게임 로고
class _OtherGamesSheet extends StatelessWidget {
  const _OtherGamesSheet({required this.dex, required this.mon, required this.lang, required this.versions});
  final Pokedex dex;
  final DexMon mon;
  final DexLang lang;
  final List<int> versions;

  @override
  Widget build(BuildContext context) {
    final (atk, def, hp, cp) = dexGoStats(mon.stats);
    Widget cell(String k, String v) => Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.rSmall)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              k,
              style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
            ),
            Text(
              v,
              style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
    return ListView(
      key: const ValueKey('dex-other-sheet'),
      shrinkWrap: true,
      children: [
        _sheetTitle('Pokémon GO'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Row(
            children: [cell(tr('공격'), '$atk'), cell(tr('방어'), '$def'), cell('HP', '$hp'), cell(tr('최대 CP'), '$cp')],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
          child: Text(
            tr('본가 종족값에서 GO 식으로 계산한 값이에요. 최대 CP 는 Lv 50 · 개체값 15 기준이에요.'),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted, height: 1.4),
          ),
        ),
        if (versions.isNotEmpty) ...[
          _sheetTitle(tr('등장 게임')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [for (final v in versions) _VersionMark(dex: dex, version: v, lang: lang, height: 30)],
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}
