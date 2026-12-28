// G-9 포켓몬 카드 도감 (도감 탭 › 포켓몬 도감 뒤 「포켓몬 카드」 탭) — 2026-12-28 소안 도감_통일_2.png
//
// ┌──────┬────────────────────┬─────────────────────────────────────────────────────────────┐
// │ ID   │ 조각                 │ 하는 일                                                       │
// ├──────┼────────────────────┼─────────────────────────────────────────────────────────────┤
// │ G-9  │ CardGuide           │ 지역(KR ▾) · 확장팩(가로 = 표지 줄, 세로 = 이름 목록) · 카드 칸 (리본 = 구매함 · ♡) │
// │ G-9a │ showPokeCardSheet   │ 카드 한 장: 큰 그림 · 번호 · 등급 · 확장팩 · 다른 지역 판 · 그 포켓몬 도감       │
// └──────┴────────────────────┴─────────────────────────────────────────────────────────────┘
// 데이터: lib/data/pokemon_cards.dart (KR = 포켓몬코리아, JP · TW · US = TCGdex)
import 'package:flutter/material.dart';

import '../../api.dart';
import '../../data/pokemon_cards.dart';
import '../../l10n/l10n.dart';
import '../../marks.dart';
import '../../theme.dart';
import '../../widgets.dart';
import 'guide_parts.dart';
import 'pokedex_guide.dart' show openPokemon;

class CardGuide extends StatefulWidget {
  const CardGuide({super.key, required this.loaders});
  final Loaders loaders;

  @override
  State<CardGuide> createState() => _CardGuideState();
}

class _CardGuideState extends State<CardGuide> {
  CardRegion _region = CardRegion.kr;
  late Future<CardBook?> _future = PokemonCards.book(_region);
  String? _set;
  String _query = '';
  bool _searching = false;
  bool _likedOnly = false;
  bool _ownedOnly = false;
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _pickRegion(CardRegion r) => setState(() {
    _region = r; // STATE: 지역 → 그 지역 카드 (처음 열면 받는다)
    _future = PokemonCards.book(r);
    _set = null;
  });

  Widget _regionMenu() => PopupMenuButton<CardRegion>(
    key: const ValueKey('card-region'),
    tooltip: tr('지역'),
    onSelected: _pickRegion,
    itemBuilder: (_) => [
      for (final r in CardRegion.values)
        PopupMenuItem(
          key: ValueKey('card-region-${r.code}'),
          value: r,
          child: Text('${r.code}  ${tr(r.label)}', style: TextStyle(color: r == _region ? Gp.accent : Gp.ink)),
        ),
    ],
    child: Container(
      key: ValueKey('card-region-now-${_region.code}'),
      margin: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
      decoration: BoxDecoration(
        border: Border.all(color: Gp.line),
        borderRadius: BorderRadius.circular(Gp.rSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _region.code,
            style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
          ),
          Icon(Icons.arrow_drop_down, size: Gp.iS, color: Gp.muted),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<CardBook?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return SideRowSlots.keepRow(context, const LoadingView());
      final book = snap.data;
      if (book == null || book.sets.isEmpty) {
        return SideRowSlots.keepRow(
          context,
          Column(
            children: [
              Align(alignment: Alignment.centerLeft, child: _regionMenu()),
              Expanded(
                child: ErrorView(
                  message: tr('이 지역 카드를 받지 못했어요'),
                  onRetry: () => setState(() => _future = PokemonCards.book(_region)), // STATE: 다시 받기
                ),
              ),
            ],
          ),
        );
      }
      return _body(book);
    },
  );

  Widget _body(CardBook book) {
    final store = Marks.of(context).store;
    final set = book.sets.where((s) => s.id == _set).firstOrNull ?? book.sets.first;
    final q = _query.trim().toLowerCase();
    final cards = [
      for (final c in set.cards)
        if ((q.isEmpty || c.name.toLowerCase().contains(q) || c.no.contains(q)) &&
            (!_likedOnly || store.cardLiked.contains(c.id)) &&
            (!_ownedOnly || store.cardOwned.contains(c.id)))
          c,
    ];
    return SideDirectory(
      directoryKey: guideDirKey,
      handleKey: guideDirHandleKey,
      initialOpen: guideDirOpen(context),
      onOpenChanged: (open) => setGuideDirOpen(context, open),
      horizontal: guideRowOf(context, 'cards'),
      onFlip: () => setState(() => flipGuideRow(context, 'cards')),
      rowHeight: 92,
      rows: [
        _regionMenu(),
        for (final s in book.sets)
          SideDirItem(
            key: ValueKey('card-set-${s.id}'),
            label: s.shortName,
            image: s.image,
            photo: true,
            selected: s.id == set.id,
            onTap: () => setState(() => _set = s.id), // STATE: 확장팩 → 그 카드들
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
                      key: const ValueKey('card-search'),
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
              set.name,
              actions: [
                ToolIcon(
                  key: const ValueKey('card-search-toggle'),
                  icon: Icons.search,
                  tip: tr('검색'),
                  onTap: () => setState(() => _searching = true), // STATE: 검색 펼치기
                ),
                ToolIcon(
                  key: const ValueKey('card-owned-only'),
                  icon: _ownedOnly ? Icons.bookmark : Icons.bookmark_border,
                  color: _ownedOnly ? Gp.own : null,
                  tip: tr('구매함만'),
                  onTap: () => setState(() => _ownedOnly = !_ownedOnly), // STATE: 구매함만
                ),
                ToolIcon(
                  key: const ValueKey('card-liked-only'),
                  icon: _likedOnly ? Icons.favorite : Icons.favorite_border,
                  color: _likedOnly ? Gp.accent : null,
                  tip: tr('좋아요만'),
                  onTap: () => setState(() => _likedOnly = !_likedOnly), // STATE: ♡ 만
                ),
              ],
            ),
          Expanded(
            child: cards.isEmpty
                ? EmptyView(icon: Icons.style_outlined, message: tr('맞는 카드가 없어요'))
                : LayoutBuilder(
                    builder: (context, box) {
                      final cols = (box.maxWidth / 112).floor().clamp(2, 6);
                      return GridView.builder(
                        key: ValueKey('card-grid-${set.id}'),
                        padding: EdgeInsets.fromLTRB(8, 4, 8, navClearance(context)),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          childAspectRatio: 63 / 88,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                        itemCount: cards.length,
                        itemBuilder: (context, i) => PokeCardTile(
                          card: cards[i],
                          onTap: () => showPokeCardSheet(context, cards[i], loaders: widget.loaders),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 카드 칸 — 카드 그림 + 왼쪽 위 리본(구매함) · 왼쪽 아래 ♡
class PokeCardTile extends StatelessWidget {
  const PokeCardTile({super.key, required this.card, required this.onTap});
  final PokeCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final owned = store.cardOwned.contains(card.id);
    final liked = store.cardLiked.contains(card.id);
    return GestureDetector(
      key: ValueKey('card-${card.id}'),
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              color: Gp.panel,
              foregroundDecoration: owned
                  ? BoxDecoration(
                      border: Border.all(color: Gp.own, width: 2),
                      borderRadius: BorderRadius.circular(6),
                    )
                  : null,
              child: AppImage(card.image, fit: BoxFit.cover),
            ),
          ),
          Positioned(
            left: 2,
            top: 0,
            child: GestureDetector(
              key: ValueKey('card-own-${card.id}'),
              onTap: () => store.toggleCardOwned(card.id), // STATE: 구매함
              child: Icon(
                owned ? Icons.bookmark : Icons.bookmark_border,
                size: 22,
                color: owned ? Gp.own : Colors.white,
              ),
            ),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: GestureDetector(
              key: ValueKey('card-like-${card.id}'),
              onTap: () => store.toggleCardLiked(card.id), // STATE: ♡
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), shape: BoxShape.circle),
                child: LikedIcon(filled: liked, size: 14, color: liked ? Gp.accent : Gp.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// G-9a 카드 한 장
Future<void> showPokeCardSheet(BuildContext context, PokeCard card, {required Loaders loaders}) => showGpSheet<void>(
  context,
  tall: true,
  builder: (_) => _CardSheet(card: card, loaders: loaders),
);

class _CardSheet extends StatefulWidget {
  const _CardSheet({required this.card, required this.loaders});
  final PokeCard card;
  final Loaders loaders;

  @override
  State<_CardSheet> createState() => _CardSheetState();
}

class _CardSheetState extends State<_CardSheet> {
  late PokeCard _card = widget.card;
  late final Future<List<CardBook>> _all = PokemonCards.all();

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final c = _card;
    final owned = store.cardOwned.contains(c.id);
    final liked = store.cardLiked.contains(c.id);
    return FutureBuilder<List<CardBook>>(
      future: _all,
      builder: (context, snap) {
        final books = snap.data ?? const <CardBook>[];
        final set = books
            .where((b) => b.region == c.region)
            .expand((b) => b.sets)
            .where((s) => s.id == c.setId)
            .firstOrNull;
        // 다른 지역 판 (일본 탄 코드 + 번호) — 지역마다 하나
        final key = widget.card.matchKey;
        final others = <CardRegion, PokeCard>{};
        if (key.isNotEmpty) {
          for (final b in books) {
            final hit = b.cards.where((x) => x.matchKey == key).firstOrNull;
            if (hit != null) others[b.region] = hit;
          }
        }
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 16),
          children: [
            Row(
              children: [
                const Spacer(),
                IconButton(
                  key: const ValueKey('card-sheet-own'),
                  tooltip: tr('구매함'),
                  onPressed: () => store.toggleCardOwned(c.id), // STATE: 구매함
                  icon: Icon(owned ? Icons.bookmark : Icons.bookmark_border, color: owned ? Gp.own : Gp.muted),
                ),
                IconButton(
                  key: const ValueKey('card-sheet-like'),
                  tooltip: tr('좋아요'),
                  onPressed: () => store.toggleCardLiked(c.id), // STATE: ♡
                  icon: LikedIcon(filled: liked, size: Gp.iM),
                ),
              ],
            ),
            Center(
              child: GestureDetector(
                onTap: () => openImageViewer(context, [c.large]),
                child: SizedBox(
                  height: 320,
                  child: AspectRatio(
                    aspectRatio: 63 / 88,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AppImage(c.large, key: ValueKey('card-big-${c.id}'), fit: BoxFit.cover, fullSize: true),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (set != null && set.image.isNotEmpty)
                  Container(
                    width: 52,
                    height: 52,
                    margin: const EdgeInsets.only(right: 12),
                    child: AppImage(set.image, fit: BoxFit.contain),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.no,
                        key: const ValueKey('card-no'),
                        style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        [c.rarity, c.name, if (set != null) set.name].where((x) => x.isNotEmpty).join(' · '),
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (others.length > 1) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final r in CardRegion.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          key: ValueKey('card-other-${r.code}'),
                          onTap: others[r] == null ? null : () => setState(() => _card = others[r]!), // STATE: 다른 지역 판
                          child: Column(
                            children: [
                              AspectRatio(
                                aspectRatio: 63 / 88,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Gp.panel,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: others[r]?.id == c.id ? Gp.accent : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: others[r] == null ? null : AppImage(others[r]!.image, fit: BoxFit.cover),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                r.code,
                                style: TextStyle(
                                  fontSize: Gp.t11,
                                  color: others[r] == null ? Gp.faint : Gp.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (c.dex > 0) ...[
              const SizedBox(height: 10),
              InkWell(
                key: const ValueKey('card-pokemon'),
                onTap: () => openPokemon(context, c.dex, loaders: widget.loaders),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: Gp.line)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: AppImage(
                          'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${c.dex}.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(tr('포켓몬 도감'), style: const TextStyle(fontSize: Gp.t14)),
                      ),
                      Text(
                        'No.${c.dex.toString().padLeft(4, '0')}',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                      Icon(Icons.chevron_right, size: Gp.iS, color: Gp.faint),
                    ],
                  ),
                ),
              ),
            ],
            if (c.illust.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                trf('일러스트 {name}', {'name': c.illust}),
                style: TextStyle(fontSize: Gp.t11, color: Gp.faint),
              ),
            ],
          ],
        );
      },
    );
  }
}
