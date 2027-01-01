// 화면 G0: 아래 탭 "도감" — 컬렉션 안의 탭이던 도감을 아래 탭 하나로 (2026-12-28 대개편).
// 누르면 바로 내용: '전체' 채널이어도 고르는 단계 없이 셋째 줄 큰 탭(내 채널)에서 첫 채널의 도감.
//
// ┌──────── 디자인 가이드 대응표: G0 도감 탭 ───────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ G0-1 │ ChannelHeader                      │ 아바타 줄 + 내 채널 바 (C-0 공용)       │ P04 · P06     │
// │ G0-2 │ MainTabRow                         │ 셋째 줄 큰 탭: '전체'면 내 채널 → 그 도감 (고르는 칸 없이) │ P06 · P07 │
// │ G0-3 │ MainTabRow.trailing FilterButton   │ 도감 필터 (상품 필터와 같은 틀, G-9) — 필터는 늘 오른쪽 끝 │ P04 · P07 │
// │ G0-4 │ GuideView (g_guide_view)           │ 작품 · 세대 → 기체 칸 (G-3 ~ G-8 그대로) │ P01 · P06     │
// │ G0-5 │ MainTab 로고 + TagAtlasScreen(embedded) │ 포켓몬 뒤 MEZASTAR · Frienda 탭 → 태그 도감이 이 자리에 │ P06 · P04 │
// └────────────────────────────────────────────────────────────────────────────────┘
// 전환: 큰 탭 → 같은 자리에서 그 채널 도감(setState). 칸 · 시트 · 상세는 GuideView 그대로.
// 찾기: 위 줄 🔍 가 이 도감을 범위로 연다 (앱 셸 searchScopeOf).
import 'package:flutter/material.dart';

import '../api.dart';
import '../channels.dart';
import '../data/tag_atlas.dart' show TagGame, TagGameInfo;
import '../l10n/l10n.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'c_channel_screen.dart';
import 'b_search_screen.dart' show SearchScope;
import 'g_guide_view.dart';
import 'guide/card_guide.dart' show CardGuide;
import 'guide/pokedex_guide.dart' show PokedexGuide;
import 'guide/guide_parts.dart' show guideRowOf, flipGuideRow;
import 'r_mezastar_screen.dart' show TagAtlasScreen, tagGameCover;

class GuideTabScreen extends StatefulWidget {
  const GuideTabScreen({
    super.key,
    required this.myChannels,
    required this.onMyChannelsChanged,
    this.channel,
    this.onChannelChanged,
    this.leading,
    this.onScope,
    this.loaders = const Loaders(),
  });

  /// B-26 지금 보는 도감 = 🔍 의 범위 (그리기만 알리고, 앱 셸은 🔍 를 누를 때 읽는다)
  final ValueChanged<SearchScope?>? onScope;

  final List<String> myChannels;
  final ValueChanged<List<String>> onMyChannelsChanged;
  final String? channel;
  final ValueChanged<String>? onChannelChanged;
  final Widget? leading;
  final Loaders loaders;

  @override
  State<GuideTabScreen> createState() => _GuideTabScreenState();
}

class _GuideTabScreenState extends State<GuideTabScreen> with ChannelScope {
  /// G-9 도감 필터 (채널을 바꾸면 GuideView 가 새 칸으로 채운다)
  final _filter = GuideFilterController();

  /// G0-2 '전체' 채널에서 보고 있는 도감 (내 채널 하나)
  String? _picked;

  /// G0-5 포켓몬 옆 태그 도감 탭 (MEZASTAR · Frienda 로고) — 고르면 그 도감이 이 자리에 (null = 채널 도감)
  TagGame? _tag;

  /// G-8 · G-9 포켓몬 뒤 「포켓몬 도감」 (1~1025) · 「포켓몬 카드」 탭 — pokedex · cards (null = 채널 도감)
  String? _sub;

  @override
  List<String> get myChannels => widget.myChannels;

  @override
  String? get shellChannel => widget.channel;

  @override
  ValueChanged<String>? get onShellChannel => widget.onChannelChanged;

  @override
  void loadScope(List<String> ids) {} // 도감은 GuideView 가 채널마다 부른다

  @override
  void initState() {
    super.initState();
    initScope();
  }

  @override
  void didUpdateWidget(GuideTabScreen old) {
    super.didUpdateWidget(old);
    syncScope();
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  /// 지금 보는 도감의 채널 ('전체'면 큰 탭에서 고른 것, 처음은 첫 내 채널)
  String? get _guideChannel {
    if (channel != allChannelId) return channel;
    if (myChannels.isEmpty) return null;
    final p = _picked;
    return p != null && myChannels.contains(p) ? p : myChannels.first;
  }

  @override
  Widget build(BuildContext context) {
    final ch = _guideChannel;
    final tag = ch == 'pokemon' ? _tag : null; // 다른 채널로 가면 태그 탭은 없다
    final sub = ch == 'pokemon' && tag == null ? _sub : null;
    final dex = sub == 'pokedex';
    final cards = sub == 'cards';
    widget.onScope?.call(
      ch == null
          ? null
          : SearchScope(
              label: trf('{name} 도감', {'name': tr(channelOf(ch).label)}),
              image: channelOf(ch).image,
              icon: Icons.auto_awesome_mosaic_outlined,
              test: (k) => k.franchiseId == ch,
            ),
    );
    Marks.of(context); // 가로 ↔ 세로가 바뀌면 다시 그린다
    // G0-6 도감마다 가로 줄 ↔ 세로 목록 — 줄 오른쪽 끝 단추 (2027-01-02 주인: 두 번 누르기는 안 보이고 잘 안 눌렸다)
    final curKey = tag != null ? 'tag:${tag.name}' : (sub ?? ch);
    final merged = curKey != null && guideRowOf(context, curKey);
    final tabs = [
      for (final id in channel == allChannelId ? myChannels : [channel]) ...[
        MainTab(id: id, label: tr(channelOf(id).label)),
        if (id == 'pokemon') ...[
          MainTab(id: 'pokedex', label: tr('포켓몬 도감')),
          MainTab(id: 'cards', label: tr('포켓몬 카드')),
          for (final g in TagGame.values)
            MainTab(id: 'tag:${g.name}', label: g.label, image: tagGameCover(g), icon: Icons.style_outlined),
        ],
      ],
    ];
    final selectedTab = tag != null ? 'tag:${tag.name}' : (sub ?? ch ?? '');
    void pick(String id) => setState(() {
      // STATE: 큰 탭 → 그 채널 도감 · 태그 도감
      _sub = id == 'pokedex' || id == 'cards' ? id : null;
      if (id.startsWith('tag:')) {
        _tag = TagGame.values.byName(id.substring(4));
        _picked = 'pokemon';
      } else if (_sub != null) {
        _tag = null;
        _picked = 'pokemon';
      } else {
        _tag = null;
        _picked = id;
      }
    });
    final buttons = <Widget>[
      if (curKey != null) DirFlipButton(horizontal: merged, onTap: () => flipGuideRow(context, curKey)),
      const PaneFullButton(),
    ];
    Future<void> more() async {
      final id = await showGpSheet<String>(
        context,
        builder: (_) => _GuidePick(tabs: tabs, selected: selectedTab),
      );
      if (id != null && mounted) pick(id);
    }

    final filterButton = ListenableBuilder(
      listenable: _filter,
      builder: (context, _) => FilterButton(
        count: _filter.filter.count,
        onTap: ch == null
            ? null
            : () async {
                await _filter.openSheet(context); // STATE: 도감 필터 → 칸
                if (mounted) setState(() {});
              },
      ),
    );
    Widget body = tag != null
        ? TagAtlasScreen(key: ValueKey('guide-tag-${tag.name}'), game: tag, embedded: true) // G0-5
        : dex
        ? PokedexGuide(key: const ValueKey('guide-pokedex'), loaders: widget.loaders) // G-8
        : cards
        ? CardGuide(key: const ValueKey('guide-cards'), loaders: widget.loaders) // G-9
        : ch == null
        ? EmptyView(
            icon: Icons.auto_awesome_mosaic_outlined,
            message: tr('내 채널이 비어 있어요'),
            detail: tr('채널 관리에서 채널을 추가하면 도감을 볼 수 있어요'),
          )
        : GuideView(
            // G0-4
            key: ValueKey('guide-$ch'),
            channel: ch,
            myChannels: widget.myChannels,
            onPickChannel: selectChannel,
            loaders: widget.loaders,
            filter: _filter,
          );
    // 늘 같은 자리에 둔다 — 가로 ↔ 세로를 바꿔도 아래 도감(고른 작품 · 스크롤)이 새로 만들어지지 않게
    MainTabItem item(MainTab t) => MainTabItem(
      tab: t,
      selected: t.id == selectedTab,
      underline: false, // 같은 줄의 고른 작품 로고가 밑줄
      more: t.id == selectedTab && tabs.length > 1,
      // 맨 앞 탭 = 다른 도감 고르기 (로고가 많으면 줄 끝의 다른 탭까지 밀기가 멀었다)
      onTap: t.id == selectedTab ? more : () => pick(t.id),
    );
    body = SideRowSlots(
      // G0-6 가로일 때는 큰 탭 줄을 따로 두지 않는다: 맨 앞 = 지금 채널 탭(고정), 뒤 = 작품 로고 … (포켓몬은 태그 탭), 끝 = 필터
      leading: merged ? item(tabs.firstWhere((t) => t.id == selectedTab)) : null,
      // 나머지 큰 탭(다른 채널 · 포켓몬의 MEZASTAR · Frienda)은 줄 끝에 이어서 — 한 줄로 합쳐도 못 가는 곳이 없게
      tail: merged
          ? [
              for (final t in tabs)
                if (t.id != selectedTab) item(t),
            ]
          : const [],
      trailing: merged && sub == null ? filterButton : null, // 포켓몬 도감은 칸 위 머리 줄에 자기 필터
      buttons: merged ? buttons : const [],
      child: body,
    );
    return Column(
      children: [
        ChannelHeader(
          // G0-1 P04
          leading: widget.leading,
          myChannels: widget.myChannels,
          selected: channel,
          onSelect: selectChannel,
          onMyChannelsChanged: widget.onMyChannelsChanged,
        ),
        if (!merged)
          CollapsingHeader(
            step: 2,
            child: MainTabRow(
              // G0-2 큰 탭: '전체'면 내 채널, 채널을 골랐으면 그 채널 하나 — G0-3 필터는 그 줄 오른쪽 끝.
              // G0-5 포켓몬 바로 뒤에 태그 도감 로고 탭 (MEZASTAR · Frienda) — 누르면 그 도감이 이 자리에
              tabs: tabs,
              selected: selectedTab,
              onSelect: pick,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                // 태그 · 포켓몬 도감은 제 줄에 필터가 있다
                children: [...buttons, if (tag == null && sub == null) filterButton],
              ),
            ),
          ),
        Expanded(child: body),
      ],
    );
  }
}

/// G0-7 다른 도감 고르기 — 그림 + 이름 (가로 한 줄일 때 맨 앞 탭 ▾)
class _GuidePick extends StatelessWidget {
  const _GuidePick({required this.tabs, required this.selected});
  final List<MainTab> tabs;
  final String selected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tabs)
          Semantics(
            button: true,
            selected: t.id == selected,
            child: InkWell(
              key: ValueKey('guide-pick-${t.id}'),
              borderRadius: BorderRadius.circular(Gp.radius),
              onTap: () => Navigator.pop(context, t.id),
              child: SizedBox(
                width: 96,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 72,
                        height: 52,
                        child: switch ((t.id, t.image.isNotEmpty ? t.image : _cover(t.id))) {
                          ('pokedex', _) => Icon(Icons.catching_pokemon, size: Gp.iXL, color: Gp.ink),
                          ('cards', _) => Icon(Icons.style_outlined, size: Gp.iXL, color: Gp.ink),
                          (_, final image) => AppImage(image, fit: BoxFit.contain),
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: Gp.t12,
                          fontWeight: t.id == selected ? FontWeight.w700 : FontWeight.w400,
                          color: t.id == selected ? Gp.accent : Gp.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static String _cover(String id) => id == 'pokedex' || id == 'cards' ? '' : channelOf(id).image;
}
