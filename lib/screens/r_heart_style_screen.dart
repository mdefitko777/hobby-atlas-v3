// 화면 R-HS: 하트 모양 — 내 하트를 어떤 그림으로 그릴지 고른다 (하트 모음 AppBar 팔레트 · 태그 상세 하트 줄).
// 2026-12-27 주인: 둘이 각자 고르는 하트 모양 — 색 · 그라데이션 · 특별 · 포켓몬(자동 · 한 마리 · 그림자) · 몬스터볼 ·
//   사탕공예 · 나무열매 · 진화의 돌 · 사탕 · 메가스톤 · 배지 · 리본 · 증표 · 타입. 태그 하나만 따로 고를 수도 있다.
//
// ┌──────── 디자인 가이드 대응표: R-HS 하트 모양 ────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명            │ 비즈니스 명칭(한글)                     │ 원칙(P번호) │
// │ HS-1  │ _Preview                  │ 미리 보기: 내 프로필 사진 + 지금 모양 ×3        │ P01         │
// │ HS-2  │ _StyleTile (SliverGrid)   │ 모양 칸: 모양 ×3 + 이름 (누르면 바로 바뀜)      │ P01         │
// │ HS-3  │ _ArtPicker                │ 포켓몬 그림 종류: 도트 · 색이 다른 포켓몬 · HOME · 공식 그림 · 움직이는 도트 · 그림자 │ P02 │
// │ HS-4  │ _FillPicker               │ 그림자 색: 기본 · 색 · 그라데이션               │ P02         │
// │ HS-5  │ GpSearchBar               │ 포켓몬 이름 · 번호 검색                        │ P05         │
// │ HS-6  │ _FollowTile               │ 전체 모양 — 태그 하나만 고른 것을 되돌림        │ P05         │
// └────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../data/pokemon_names.dart';
import '../data/tag_atlas.dart' show TagCard, typeLabels;
import '../data/user_store.dart' show UserStore;
import '../l10n/l10n.dart';
import '../logic/heart_style.dart';
import '../logic/mezastar_battle.dart' show mzTypes;
import '../logic/mezastar_play.dart' show mzTagOf;
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'u_social.dart' show MyAvatar;

/// 하트 모양 고르기 — [tag] 를 주면 그 태그만 (전체 모양보다 이긴다)
Future<void> openHeartStyle(BuildContext context, {TagCard? tag}) =>
    Navigator.of(context).push(GpSlideRoute(builder: (_) => HeartStyleScreen(tag: tag)));

class HeartStyleScreen extends StatefulWidget {
  const HeartStyleScreen({super.key, this.tag});
  final TagCard? tag;

  @override
  State<HeartStyleScreen> createState() => _HeartStyleScreenState();
}

/// 포켓몬 칸을 처음에 몇 마리 보이나 (전부는 1025 마리 — 아래 묶음이 너무 멀어진다)
const _pokemonFirst = 24;

/// 전체 모양 미리 보기에서 「포켓몬」 자동이 그릴 포켓몬 (태그가 없는 곳이라)
const _sampleDex = 25;

class _HeartStyleScreenState extends State<HeartStyleScreen> {
  PokeArt _art = PokeArt.dot;
  HeartStyle _fill = const HeartStyle.gradient('sunset');
  String _query = '';
  bool _allPokemon = false;

  TagCard? get _tag => widget.tag;

  @override
  void initState() {
    super.initState();
    // 지금 포켓몬 모양이면 그 그림 종류 · 그림자 색부터
    final now = HeartStyle.parse(_currentId(Marks.read(context).store));
    if (now != null && now.group == HeartGroup.pokemon) {
      _art = now.art;
      if (now.fill case final f?) _fill = f;
    }
  }

  /// 지금 고른 id — 태그면 그 태그 것 (없으면 null = 전체 모양을 따름)
  String? _currentId(UserStore store) =>
      _tag == null ? store.heartStyle ?? HeartStyle.base.id : store.heartStyleTags[mzTagOf(_tag!.id)];

  void _pick(HeartStyle s) {
    final store = Marks.read(context).store;
    if (_tag case final t?) {
      store.setTagHeartStyle(t.id, s.id); // STATE: 이 태그만 따로
    } else {
      store.setHeartStyle(s.id); // STATE: 전체 하트 모양
    }
  }

  HeartStyle _pokemon(int dex) => HeartStyle.pokemon(dex, _art, fill: _fill);

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final current = _currentId(store);
    final dex = _tag?.dex ?? 0;
    // 미리 보기 · 고른 칸 — 태그가 따로 고르지 않았으면 전체 모양
    final shown = HeartStyle.parse(current) ?? HeartStyle.parse(store.heartStyle) ?? HeartStyle.base;
    bool on(HeartStyle s) => current == s.id;

    SliverGrid grid(List<(HeartStyle, String)> items) => SliverGrid.builder(
      gridDelegate: _grid,
      itemCount: items.length,
      itemBuilder: (_, i) => _StyleTile(
        key: ValueKey('heart-style-${items[i].$1.id}'),
        style: items[i].$1,
        label: items[i].$2,
        selected: on(items[i].$1),
        dex: dex,
        onTap: () => _pick(items[i].$1),
      ),
    );
    List<Widget> section(String title, List<(HeartStyle, String)> items) => [
      SliverToBoxAdapter(child: SectionHeader(title, padding: const EdgeInsets.fromLTRB(Gp.gutter, 18, 12, 8))),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        sliver: grid(items),
      ),
    ];
    String name(String ko, String zh) => byLang(ko: ko, zh: zh);
    List<(HeartStyle, String)> swatches(List<HeartSwatch> list, HeartStyle Function(String) make) => [
      for (final s in list) (make(s.key), name(s.ko, s.zh)),
    ];
    List<(HeartStyle, String)> items(List<(String, String, String)> list) => [
      for (final (file, ko, zh) in list) (HeartStyle.item(file), name(ko, zh)),
    ];

    // 포켓몬: 찾은 것 (태그면 그 태그의 포켓몬 먼저)
    final found = pokemonSearch(_query);
    final ordered = [
      if (dex > 0 && _query.isEmpty) dex,
      ...found.where((d) => !(dex > 0 && _query.isEmpty && d == dex)),
    ];
    final more = _query.isEmpty && !_allPokemon && ordered.length > _pokemonFirst;
    final shownDex = more ? ordered.take(_pokemonFirst).toList() : ordered;

    return Scaffold(
      appBar: AppBar(title: BarTitle(_tag?.name ?? tr('하트 모양'))),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _Preview(
              style: shown,
              dex: dex > 0 ? dex : _sampleDex,
              follow: _tag != null && current == null,
              onFollow: _tag == null ? null : () => store.setTagHeartStyle(_tag!.id, null), // STATE: 전체 모양으로
            ),
          ),
          ...section(tr('색'), [(HeartStyle.base, tr('기본')), ...swatches(heartColors, HeartStyle.color)]),
          ...section(tr('그라데이션'), swatches(heartGradients, HeartStyle.gradient)),
          ...section(tr('특별'), swatches(heartSpecials, HeartStyle.special)),
          // 포켓몬 — 그림 종류 · 그림자 색 · 검색 · 칸
          SliverToBoxAdapter(child: SectionHeader(tr('포켓몬'), padding: const EdgeInsets.fromLTRB(Gp.gutter, 18, 12, 8))),
          SliverToBoxAdapter(
            child: _ArtPicker(art: _art, onPick: (a) => setState(() => _art = a)), // STATE: 그림 종류
          ),
          if (_art == PokeArt.shadow)
            SliverToBoxAdapter(
              child: _FillPicker(fill: _fill, onPick: (f) => setState(() => _fill = f)), // STATE: 그림자 색
            ),
          if (_tag == null)
            // 「포켓몬」 · 「포켓몬 그림자」 자동 — 태그마다 그 태그의 포켓몬
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
              sliver: SliverGrid.builder(
                gridDelegate: _grid,
                itemCount: 2,
                itemBuilder: (_, i) {
                  final s = i == 0
                      ? HeartStyle.pokemon(0, _art == PokeArt.shadow ? PokeArt.dot : _art)
                      : HeartStyle.pokemon(0, PokeArt.shadow, fill: _fill);
                  return _StyleTile(
                    key: ValueKey('heart-style-auto-$i'),
                    style: s,
                    label: i == 0 ? tr('포켓몬') : tr('포켓몬 그림자'),
                    selected: on(s),
                    dex: _sampleDex,
                    auto: true,
                    onTap: () => _pick(s),
                  );
                },
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 8),
              child: GpSearchBar(
                hint: tr('이름 · 번호 검색'),
                onChanged: (v) => setState(() => _query = v.trim()), // STATE: 포켓몬 찾기
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            sliver: SliverGrid.builder(
              gridDelegate: _grid,
              itemCount: shownDex.length + (more ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == shownDex.length) {
                  return _MoreTile(onTap: () => setState(() => _allPokemon = true)); // STATE: 포켓몬 전부
                }
                final s = _pokemon(shownDex[i]);
                return _StyleTile(
                  key: ValueKey('heart-style-${s.id}'),
                  style: s,
                  label: pokemonName(shownDex[i], zh: L10n.isZh),
                  selected: on(s),
                  dex: dex,
                  onTap: () => _pick(s),
                );
              },
            ),
          ),
          if (shownDex.isEmpty)
            SliverToBoxAdapter(
              child: EmptyView(icon: Icons.search_off, message: tr('이 조건의 포켓몬이 없어요')),
            ),
          ...section(tr('몬스터볼'), items(pokeBalls)),
          ...section(tr('사탕공예'), items(pokeSweets)),
          ...section(tr('나무열매'), items(pokeBerries)),
          ...section(tr('진화의 돌'), items(pokeStones)),
          ...section(tr('사탕'), items(pokeCandies)),
          ...section(tr('메가스톤'), items(pokeMegaStones)),
          ...section(tr('배지'), [
            for (final n in pokeBadges) (HeartStyle.badge(n), trf('배지 {n}', {'n': '$n'})),
          ]),
          ...section(tr('포켓몬 리본'), [
            for (final (i, f) in pokeRibbons.indexed) (HeartStyle.ribbon(f), trf('리본 {n}', {'n': '${i + 1}'})),
          ]),
          ...section(tr('증표'), [
            for (final (i, f) in pokeMarks.indexed) (HeartStyle.mark(f), trf('증표 {n}', {'n': '${i + 1}'})),
          ]),
          ...section(tr('타입'), [for (final t in mzTypes) (HeartStyle.type(t.toLowerCase()), tr(typeLabels[t] ?? t))]),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

const _grid = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 4,
  mainAxisSpacing: 6,
  crossAxisSpacing: 6,
  childAspectRatio: 1.25,
);

/// HS-1 미리 보기 — 내 프로필 사진 + 지금 모양 ×3. 태그면 아래에 「전체 모양」 (그 태그만 고른 것 되돌림)
class _Preview extends StatelessWidget {
  const _Preview({required this.style, required this.dex, required this.follow, this.onFollow});
  final HeartStyle style;
  final int dex;
  final bool follow;
  final VoidCallback? onFollow;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
    child: Row(
      children: [
        const MyAvatar(size: 44, ringWidth: 2),
        const SizedBox(width: 16),
        HeartLevel(3, key: const ValueKey('heart-style-preview'), style: style, dex: dex, size: 30, compact: true),
        const Spacer(),
        if (onFollow != null)
          SizedBox(
            width: 92,
            child: _Box(
              key: const ValueKey('heart-style-follow'),
              selected: follow,
              onTap: onFollow!,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.layers_outlined, size: Gp.iM, color: follow ? Gp.accent : Gp.muted),
                  const SizedBox(height: 4),
                  Text(
                    tr('전체 모양'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: Gp.t11, color: follow ? Gp.accent : Gp.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// 모양 칸 · 고르는 칸의 테두리 상자 (모서리 Gp.radius — 캡슐 아님)
class _Box extends StatelessWidget {
  const _Box({super.key, required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: Gp.soft,
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: selected ? Gp.accent : Gp.line, width: selected ? 2 : 1),
        ),
        child: child,
      ),
    ),
  );
}

/// HS-2 모양 칸 — 모양 ×3 + 이름. [auto] = 「포켓몬」 자동 칸 (보기 그림으로 [dex])
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    super.key,
    required this.style,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dex = 0,
    this.auto = false,
  });
  final HeartStyle style;
  final String label;
  final bool selected, auto;
  final int dex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Box(
    selected: selected,
    onTap: onTap,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Center(
            child: HeartLevel(3, style: style, dex: auto ? dex : 0, size: 20, compact: true),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: Gp.t11,
            color: selected ? Gp.accent : Gp.muted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}

/// 포켓몬 칸 더 보기 — 아이콘만 (툴팁 「전체」)
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('전체'),
    child: _Box(
      key: const ValueKey('heart-style-more'),
      selected: false,
      onTap: onTap,
      child: Center(child: Icon(Icons.expand_more, color: Gp.muted)),
    ),
  );
}

/// HS-3 포켓몬 그림 종류 — 처음 나오는 곳이라 아이콘 + 글자
class _ArtPicker extends StatelessWidget {
  const _ArtPicker({required this.art, required this.onPick});
  final PokeArt art;
  final ValueChanged<PokeArt> onPick;

  static (IconData, String) _of(PokeArt a) => switch (a) {
    PokeArt.dot => (Icons.grid_on_outlined, tr('도트')),
    PokeArt.shiny => (Icons.auto_awesome_outlined, tr('색이 다른 포켓몬')),
    PokeArt.home => (Icons.view_in_ar_outlined, 'HOME'),
    PokeArt.art => (Icons.brush_outlined, tr('공식 그림')),
    PokeArt.anim => (Icons.animation_outlined, tr('움직이는 도트')),
    PokeArt.shadow => (Icons.contrast_outlined, tr('그림자')),
  };

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      childAspectRatio: 2.6,
      children: [
        for (final a in PokeArt.values)
          _Box(
            key: ValueKey('heart-art-${a.name}'),
            selected: a == art,
            onTap: () => onPick(a),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_of(a).$1, size: Gp.iS, color: a == art ? Gp.accent : Gp.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    _of(a).$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: Gp.t12, color: a == art ? Gp.accent : Gp.ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// HS-4 그림자 색 — 기본 · 색 · 그라데이션 (하트 한 칸씩, 옆으로 넘김)
class _FillPicker extends StatelessWidget {
  const _FillPicker({required this.fill, required this.onPick});
  final HeartStyle fill;
  final ValueChanged<HeartStyle> onPick;

  @override
  Widget build(BuildContext context) {
    final all = [
      HeartStyle.base,
      for (final s in heartColors) HeartStyle.color(s.key),
      for (final s in heartGradients) HeartStyle.gradient(s.key),
    ];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
        itemCount: all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final s = all[i];
          final sw = s.swatch;
          return Tooltip(
            message: sw == null ? tr('기본') : byLang(ko: sw.ko, zh: sw.zh),
            child: SizedBox(
              width: 44,
              child: _Box(
                key: ValueKey('heart-fill-${s.id}'),
                selected: s == fill,
                onTap: () => onPick(s),
                child: Center(child: HeartGlyph(s, size: 22)),
              ),
            ),
          );
        },
      ),
    );
  }
}
