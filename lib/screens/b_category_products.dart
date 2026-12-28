// 화면 B (검색 탭에서 쌓는 화면): 분류 상품 — 종류 · 세대 칸(B-20 · B-21)을 누르면 그 상품 전부.
// 검색 결과와 같은 줄(검색창 + 필터 + 격자/목록) · 같은 격자/목록(O 전체 목록 SectionListView) — 내 상태는 칸 위 ♡ · 리본뿐.
//
// ┌──────── 디자인 가이드 대응표: B 검색 (분류 상품) ──────────────────────────────────┐
// │ 번호 │  Flutter 위젯명                          │ 비즈니스 명칭(한글)                          │ 원칙(P번호) │
// │ B-23  │ AppBar 제목 + 작은 공식 로고              │ 어느 분류인지 (HG · 기동전사 건담 · 1세대 …)   │ P03 · P06   │
// │ B-23a │ ToolRow(GpSearchBar + ListToolIcons)    │ 이 분류 안에서 찾기 · 「이어 씀 n ×」 · 필터(좋아요 · 구매함 · 발매 예정 · 종류 …) · 격자/목록 — 검색 결과와 같은 줄 │ P04 · P07 │
// │ B-23b │ UnderlineTab 줄 (가로 스크롤)            │ 세부 시리즈: 전체 · HGUC · HGCE … · PB 한정 (상품 2개 이상인 것만) │ P06 · P07 │
// │ B-23c │ SectionListView (O-3 · O-4 재사용)       │ 상품 격자/목록 · 정렬 (♡ · 리본 = 내 상태)    │ P04 · P08   │
// │ B-23d │ TextButton "기체별로 묶기" + GroupedResults │ 건담 작품: 기체별로 묶기 (B-13 과 같은 목록)  │ P01 · P07   │
// │ B-23e │ AppBar ? (HelpButton)                  │ 이 화면 아이콘 뜻                            │ P10         │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 분류 칸 → 이 화면(쌓기) → D 상품 상세(쌓기, 보이는 상품끼리 좌우). 필터 → 아래 시트.
// 데이터: 앞 화면이 고른 상품을 그대로 받는다 (다시 부르지 않음). 기체별로 묶기만 Loaders.guideIndex 를 처음 켤 때 한 번.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../api.dart';
import '../detail_pane.dart';
import '../logic/category_browse.dart';
import '../logic/data_labels.dart';
import '../logic/kit_rules.dart' show kitMatches, kitWork, kitWorkLabel;
import '../logic/waves.dart';
import '../data/catalog.dart';
import '../marks.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'guide/guide_search.dart' show GroupedResults;
import 'o_see_all_screen.dart';

/// B-23 분류 상품 열기 — [kits] 새것부터, [filter] 처음 필터(복사해서 쓴다), [groupByUnit] 건담 작품이면 기체별로 묶기
void openCategoryProducts(
  BuildContext context, {
  required String title,
  required List<Kit> kits,
  String image = '',
  Loaders loaders = const Loaders(),
  KitFilter? filter,
  bool groupByUnit = false,
  String heroImage = '',
}) => openPage(
  context,
  CategoryProductsScreen(
    title: title,
    image: image,
    kits: kits,
    loaders: loaders,
    filter: filter,
    groupByUnit: groupByUnit,
    heroImage: heroImage,
  ),
);

/// B-23h 베이블레이드 X 종류: 블레이더별 묶음 (2026-12-28 대개편 §4 B, 소안 베이_도감A_종류B.png).
/// 머리 = 파란 막대 · 블레이더 그림 · 이름 · 소속 · › (그 블레이더 상품 전부). 블레이더가 둘이면 앞 블레이더, 없으면 「그 밖」
(String, Widget) Function(Kit) bladerSectionOf(
  BuildContext context,
  List<World> bladers,
  List<Kit> pool,
  Loaders loaders,
) {
  final owner = <String, World>{};
  for (final w in bladers) {
    for (final id in w.kitIds) {
      owner.putIfAbsent(id, () => w);
    }
  }
  final kitsOf = <String, List<Kit>>{};
  for (final k in pool) {
    (kitsOf[owner[k.id]?.id ?? ''] ??= []).add(k);
  }
  final heads = <String, Widget>{};
  Widget head(World? w) {
    final key = w?.id ?? '';
    final label = w?.label ?? tr('그 밖');
    return InkWell(
      key: ValueKey('blader-more-$key'),
      onTap: () => openCategoryProducts(
        context,
        title: label,
        image: w?.image ?? '',
        kits: kitsOf[key] ?? const [],
        loaders: loaders,
      ), // STATE: 블레이더 › → 그 블레이더 상품 전부
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Container(
              width: 3,
              height: 16,
              decoration: BoxDecoration(color: Gp.accent, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 8),
            if ((w?.image ?? '').isNotEmpty) ...[
              SizedBox(width: 28, height: 28, child: AppImage(w!.image, fit: BoxFit.contain)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: label,
                      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
                    ),
                    if ((w?.subtitle ?? '').isNotEmpty)
                      TextSpan(
                        text: '  ${w!.subtitle}',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.chevron_right, size: Gp.iS, color: Gp.muted),
          ],
        ),
      ),
    );
  }

  return (k) {
    final w = owner[k.id];
    final key = w?.id ?? '';
    return ('b-$key', heads.putIfAbsent(key, () => head(w)));
  };
}

/// 블레이더 묶음 (베이 세대 묶음 중 라인 BX · UX · CX 가 아닌 것). 못 받으면 빈 목록
Future<List<World>> loadBladers(Loaders loaders) => loaders
    .worlds('beyblade')
    .then(
      (ws) => [
        for (final w in ws)
          if (!isBeyLineWorld(w.id) && w.kitIds.isNotEmpty) w,
      ],
    )
    .catchError((Object _) => <World>[]);

/// B-23 분류 하나의 상품 (검색 결과와 같은 줄 · 같은 격자/목록)
class CategoryProductsScreen extends StatefulWidget {
  const CategoryProductsScreen({
    super.key,
    required this.title,
    required this.kits,
    this.image = '',
    this.loaders = const Loaders(),
    this.filter,
    this.groupByUnit = false,
    this.heroImage = '',
    this.embedded = false,
  });

  /// true = 아래 탭 "종류" 안 (2026-12-28 대개편): 제목 줄 · 찾기 칸 없이 작은 탭 + 아이콘 줄부터.
  /// 찾기는 위 줄 🔍 가 이 분류를 범위로 연다
  final bool embedded;

  /// 탄 화면: 맨 위 공식 라인업 그림 (상품과 함께 스크롤)
  final String heroImage;

  /// 보이는 분류 이름 그대로 (앞 화면이 dataLabel · 고른 언어로 만든 것 — 다시 번역하지 않는다)
  final String title;

  /// 제목 옆 작은 공식 그림 (없으면 글자만)
  final String image;
  final List<Kit> kits;
  final Loaders loaders;

  /// 처음 필터 (검색 탭에서 고른 것 — 복사해서 쓰므로 여기서 바꿔도 검색 탭은 그대로)
  final KitFilter? filter;

  /// 건담 작품: "기체별로 묶기" 단추
  final bool groupByUnit;

  @override
  State<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  /// B-23a 쌓아 연 화면: 위 줄 🔍 를 눌러 찾기 칸을 열었나
  bool _searching = false;

  late final _tools = ListTools()..filter = widget.filter?.copy() ?? KitFilter();
  final _controller = TextEditingController();
  String _query = '';

  /// B-23b 고른 세부 시리즈 ('' = 전체)
  String _choice = '';
  late final _choices = sublineChoices(widget.kits);

  /// B-23f 탄으로 보기 (MS 앙상블 · 가샤폰 전사 f · 레고 미니피규어) — 찾기 글자가 있으면 상품 한 개씩
  late final _waveMode = hasWaves(widget.kits, (Kit k) => k.wave);
  late final _waveTabs = [
    for (final t in WaveTab.values)
      if (widget.kits.any((k) => _tabOf(k) == t)) t,
  ];
  late WaveTab _waveTab = _waveTabs.isEmpty ? WaveTab.regular : _waveTabs.first;

  /// 탄이 없는 상품은 한정 칸에
  static WaveTab _tabOf(Kit k) => k.wave.isEmpty ? WaveTab.limited : waveTab(k.wave);

  /// B-23d 기체별로 묶기
  bool _grouped = false;
  Future<GuideIndex>? _index;

  /// B-23h 베이 블레이더 묶음 (embedded 베이 분류에서만 받는다)
  Future<List<World>>? _bladers;

  @override
  void dispose() {
    _tools.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 대개편 넷째 줄: 왼쪽 작은 탭(세부 시리즈 · 탄) + 오른쪽 아이콘 (기체별 묶기 · 격자/목록 · 필터)
  Widget _embeddedBody(List<Kit> kits) {
    final waves = _waveMode;
    final row = ToolRow(
      leading: waves
          ? SubTabRow(
              labels: [
                for (final t in _waveTabs)
                  (
                    t.name,
                    switch (t) {
                      WaveTab.regular => tr('탄'),
                      WaveTab.ex => 'EX',
                      WaveTab.limited => tr('한정'),
                    },
                  ),
              ],
              selected: _waveTab.name,
              onSelect: (v) => setState(() => _waveTab = WaveTab.values.byName(v)), // STATE: 탄 줄 → 칸
            )
          : _choices.isEmpty
          ? null // 세부 시리즈가 없으면 「전체」 하나뿐인 줄은 그리지 않는다 (도구는 오른쪽에 그대로)
          : SubTabRow(
              labels: [('', tr('전체')), for (final c in _choices) (c, c == pbChoice ? tr(c) : dataLabel(c))],
              selected: _choice,
              onSelect: (c) => setState(() => _choice = c), // STATE: 세부 시리즈 → 상품
            ),
      tools: [
        if (widget.groupByUnit && !waves)
          ToolIcon(
            // B-23d 넷째 자리 = 이 화면만의 도구
            key: const ValueKey('group-toggle'),
            icon: _grouped ? Icons.account_tree : Icons.account_tree_outlined,
            tip: tr('기체별 묶음'),
            color: _grouped ? Gp.accent : null,
            onTap: () => setState(() {
              _grouped = !_grouped; // STATE: 기체별로 묶기
              _index ??= widget.loaders.guideIndex().catchError((Object _) => GuideIndex.empty);
            }),
          ),
        if (!waves) ListToolIcons(tools: _tools, pool: kits),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CollapsingHeader(step: 2, child: row),
        Expanded(
          child: waves
              ? _waveBody()
              : _grouped
              ? _groupedBody(kits)
              : _listBody(kits),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final kits = kitsOfChoice(widget.kits, _choice);
    if (widget.embedded) return _embeddedBody(kits);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (widget.image.isNotEmpty) ...[
              // B-23 작은 공식 로고
              SizedBox(width: 44, height: 28, child: AppImage(widget.image, fit: BoxFit.contain)),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        actions: [
          // B-23a 찾기는 위 줄 🔍 — 누르면 그 아래 줄이 찾기 칸 (늘 떠 있던 찾기 칸 대신, 2026-12-28 대개편 §1)
          IconButton(
            key: const ValueKey('cat-search'),
            tooltip: tr(_searching ? '닫기' : '검색'),
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching; // STATE: 🔍 ↔ 찾기 칸
              if (!_searching) {
                _controller.clear();
                _query = '';
              }
            }),
          ),
          HelpButton(tour: categoryProductsTour(groupByUnit: widget.groupByUnit)), // B-23e
          const SizedBox(width: 6),
        ],
      ),
      body: !_searching
          ? _embeddedBody(kits) // 종류 탭과 같은 모양: 세부 탭 · 도구 한 줄 → 탄 / 목록
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ToolRow(
                  field: GpSearchBar(
                    controller: _controller,
                    autofocus: true,
                    hint: trf('{name} 검색', {'name': widget.title}),
                    onChanged: (q) => setState(() => _query = q.trim()), // STATE: 찾기 → 상품
                  ),
                  tools: [
                    ListToolIcons(
                      tools: _tools,
                      pool: [
                        for (final k in kits)
                          if (kitMatches(k, _query)) k,
                      ],
                    ),
                  ],
                ),
                Expanded(child: _grouped ? _groupedBody(kits) : _listBody(kits)),
              ],
            ),
    );
  }

  /// B-23c 검색 결과와 같은 격자/목록 (필터 · 정렬 · 찾기) — 탄 화면이면 위에 라인업 그림
  Widget _listBody(List<Kit> kits, {Widget? header}) {
    Widget list(GuideIndex? index) => SectionListView(
      tools: _tools,
      titleRow: false,
      title: widget.title,
      kits: kits,
      query: _query,
      header: header ?? (widget.heroImage.isEmpty ? null : WaveHero(image: widget.heroImage)),
      // B-23g 종류 탭(embedded): 작품별로 나누고 머리는 작품 로고 (2026-12-28 대개편 §3)
      sectionOf: widget.embedded ? (k) => _workSection(k, index) : null,
      loaders: widget.loaders,
    );
    if (!widget.embedded) return list(null);
    if (widget.kits.isNotEmpty && widget.kits.first.franchiseId == 'beyblade') {
      // B-23h 베이: 작품 대신 블레이더별 (묶음마다 3개 + ›)
      _bladers ??= loadBladers(widget.loaders);
      return FutureBuilder<List<World>>(
        future: _bladers,
        builder: (context, s) => SectionListView(
          tools: _tools,
          titleRow: false,
          title: widget.title,
          kits: kits,
          query: _query,
          header: header,
          sectionOf: (s.data ?? const []).isEmpty
              ? null
              : bladerSectionOf(context, s.data!, widget.kits, widget.loaders),
          sectionMax: 3,
          loaders: widget.loaders,
        ),
      );
    }
    _index ??= widget.loaders.guideIndex().catchError((Object _) => GuideIndex.empty);
    return FutureBuilder<GuideIndex>(future: _index, builder: (context, s) => list(s.data));
  }

  /// B-23g 상품의 작품 묶음 — 도감 기체의 작품(로고가 있으면 로고), 없으면 상품의 작품 이름 글자
  (String, Widget) _workSection(Kit k, GuideIndex? index) {
    final work = switch (index?.unitOf(k.id)) {
      final u? => index!.work(u.workId),
      _ => null,
    };
    if (work != null) {
      return (
        'w-${work.id}',
        Row(
          children: [
            if (work.image.isNotEmpty) ...[
              SizedBox(height: 26, width: 78, child: AppImage(work.image, fit: BoxFit.contain)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                work.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
              ),
            ),
          ],
        ),
      );
    }
    final name = kitWorkLabel(k);
    return (
      's-${kitWork(k)}',
      Text(
        name.isEmpty ? tr('기타') : name,
        style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
      ),
    );
  }

  /// B-23f 고른 줄의 탄 칸 (+ 한 개씩 나온 상품은 그 아래 보통 격자)
  Widget _waveBody() {
    final mine = [
      for (final k in widget.kits)
        if (_tabOf(k) == _waveTab) k,
    ];
    final groups = groupWaves(mine, (Kit k) => k.wave, dateOf: (Kit k) => k.date);
    final waves = {
      for (final e in groups.entries)
        if (waveGroups(e.key, e.value.length)) e.key: e.value,
    };
    final singles = [
      for (final k in mine)
        if (!waves.containsKey(k.wave)) k,
    ];
    final grid = WaveGrid(waves: waves, loaders: widget.loaders);
    if (singles.isEmpty) return SingleChildScrollView(child: grid);
    return _listBody(singles, header: waves.isEmpty ? null : grid);
  }

  /// B-23d 기체별 (필터 · 찾기는 위 줄 그대로)
  Widget _groupedBody(List<Kit> kits) => FutureBuilder<GuideIndex>(
    future: _index,
    builder: (context, s) {
      if (s.data == null) return const LoadingView();
      final m = Marks.of(context);
      return ListenableBuilder(
        listenable: _tools,
        builder: (context, _) {
          final f = _tools.filter..statusOf = m.statusOf;
          final shown = [
            for (final k in kits)
              if (f.matches(k) && kitMatches(k, _query)) k,
          ];
          if (shown.isEmpty) return EmptyView(icon: Icons.search_off, message: tr('이 조건의 상품이 없어요'));
          return GroupedResults(kits: shown, index: s.data!, loaders: widget.loaders);
        },
      );
    },
  );
}

/// B-23e 분류 상품 ? — 검색 결과와 같은 아이콘
CoachTour categoryProductsTour({bool groupByUnit = false}) => CoachTour('category-products', tr('분류 상품'), [
  CoachStep(Icons.search, tr('검색'), tr('위 줄 돋보기를 누르면 이 분류 안에서 이름으로 찾을 수 있어요.')),
  CoachStep(Icons.tune, tr('필터'), tr('필터를 통해 결과를 줄여 보세요.')),
  CoachStep(Icons.grid_view_outlined, tr('격자 · 목록'), tr('상품을 격자나 목록으로 볼 수 있어요.')),
  CoachStep(Icons.swap_vert, tr('정렬'), tr('최신순이나 발매일순 또는 가격순으로 바꿀 수 있어요.')),
  CoachStep(Icons.segment, tr('세부 시리즈'), tr('위 줄에서 HGUC나 HGCE 같은 세부 시리즈를 고를 수 있어요.')),
  if (groupByUnit) CoachStep(Icons.account_tree_outlined, tr('기체별 묶음'), tr('같은 기체의 상품을 한 줄로 모아 볼 수 있어요.')),
  CoachStep(Icons.favorite_border, tr('좋아요'), tr('사진 왼쪽 아래 하트를 눌러 갖고 싶은 상품을 모아 보세요.'), color: Gp.accent),
  CoachStep(Icons.bookmark_border, tr('구매함'), tr('사진 왼쪽 위 리본을 누르면 산 상품으로 기록할 수 있어요.'), color: Gp.own),
]);

// ── 탄 (MS 앙상블 · 가샤폰 전사 f · 레고 미니피규어) ──────────────────────────

/// 탄 이름 (고른 언어) — 정규 탄 「29탄」, 레고 「시리즈 30」, 그 밖은 공식 이름
String waveLabel(String key) {
  final n = waveName(key);
  if (n.number.isEmpty) {
    return switch (n.text) {
      '하쓰네 미쿠 color Ver.' => tr('하쓰네 미쿠 color Ver.'),
      '건담 메카' => tr('건담 메카'),
      _ => dataLabel(n.text),
    };
  }
  return key.startsWith('lego:') ? trf('시리즈 {n}', {'n': n.number}) : trf('{n}탄', {'n': n.number});
}

/// 탄 하나 열기 — 그 탄의 상품 전부 (카탈로그에서 다시 모은다 — 검색 결과에 일부만 있어도 탄 전체)
void openWave(BuildContext context, String key, {List<Kit> kits = const [], Loaders loaders = const Loaders()}) {
  final all = [
    for (final k in Catalog.instance.kits)
      if (k.wave == key) k,
  ];
  openCategoryProducts(
    context,
    title: waveLabel(key),
    kits: all.isEmpty ? kits : all,
    heroImage: waveImage(key).isEmpty ? _waveCover(all.isEmpty ? kits : all) : waveImage(key),
    loaders: loaders,
  );
}

/// 라인업 그림이 없는 탄의 대표 사진 — 레고는 「전체 세트」 · 「랜덤 박스」, 아니면 가장 새 상품
String _waveCover(List<Kit> kits) {
  final withImage = [
    for (final k in kits)
      if (k.image.isNotEmpty) k,
  ]..sort((a, b) => a.id.compareTo(b.id)); // 탄 안 번호 순서 (mse-29-1-…) — 첫 상품이 그 탄의 주인공
  final box = RegExp(r'Complete|Random Box|Sealed Box', caseSensitive: false);
  for (final k in withImage) {
    if (box.hasMatch(k.nameJa.isEmpty ? k.name : k.nameJa)) return k.image;
  }
  return withImage.firstOrNull?.image ?? '';
}

/// B-23f 탄 칸 하나 — 공식 라인업 그림(없으면 대표 사진) 칸 가득 + 아래 탄 이름
class WaveTile extends StatelessWidget {
  const WaveTile({super.key, required this.waveKey, required this.kits, this.loaders = const Loaders()});
  final String waveKey;
  final List<Kit> kits;
  final Loaders loaders;

  @override
  Widget build(BuildContext context) => CategoryTile(
    key: ValueKey('wave-$waveKey'),
    image: waveImage(waveKey),
    photo: _waveCover(kits),
    style: const CoverStyle(logo: false),
    name: waveLabel(waveKey),
    nameLines: 1,
    onTap: () => openWave(context, waveKey, kits: kits, loaders: loaders),
  );
}

/// B-23f 탄 칸 격자 (폰 2칸 — 라인업 그림이 커야 보인다, 넓으면 더)
class WaveGrid extends StatelessWidget {
  const WaveGrid({super.key, required this.waves, this.loaders = const Loaders()});
  final Map<String, List<Kit>> waves;
  final Loaders loaders;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const pad = 12.0, gap = 10.0;
      final cols = ((box.maxWidth - pad * 2) / 190).floor().clamp(2, 6);
      final cellW = (box.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
      return GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(pad, 8, pad, 12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: gap + 4,
          crossAxisSpacing: gap,
          mainAxisExtent: cellW + categoryNameExtent(context, cellW),
        ),
        children: [for (final e in waves.entries) WaveTile(waveKey: e.key, kits: e.value, loaders: loaders)],
      );
    },
  );
}

/// 탄 화면 맨 위 공식 라인업 그림 (정사각 — 넓은 화면에서는 너무 커지지 않게)
class WaveHero extends StatelessWidget {
  const WaveHero({super.key, required this.image});
  final String image;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(aspectRatio: 1, child: AppImage(image, fit: BoxFit.contain)),
    ),
  );
}

/// B-6b 검색 결과 위 「탄」 한 줄 — 결과 상품이 든 탄 (가로로 넘긴다)
class WaveStrip extends StatelessWidget {
  const WaveStrip({super.key, required this.kits, this.loaders = const Loaders()});
  final List<Kit> kits;
  final Loaders loaders;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final k in Catalog.instance.kits) {
      if (k.wave.isNotEmpty) counts[k.wave] = (counts[k.wave] ?? 0) + 1;
    }
    final waves = {
      for (final e in groupWaves(kits, (Kit k) => k.wave, dateOf: (Kit k) => k.date).entries)
        if (waveGroups(e.key, counts[e.key] ?? e.value.length)) e.key: e.value,
    };
    if (waves.isEmpty) return const SizedBox.shrink();
    const cellW = 104.0;
    return Column(
      key: const ValueKey('wave-strip'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 6),
          child: Text(
            tr('탄'),
            style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700),
          ),
        ),
        SizedBox(
          height: cellW + categoryNameExtent(context, cellW),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            itemCount: waves.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final e = waves.entries.elementAt(i);
              return SizedBox(
                width: cellW,
                child: WaveTile(waveKey: e.key, kits: e.value, loaders: loaders),
              );
            },
          ),
        ),
      ],
    );
  }
}
