// 종류 탭(B) — 처음 = 전체 상품, 큰 탭 = 분류 로고, 검색 = 작품 · 기체 줄 · 기체별 묶기 /
// 아래 탭 "도감"(G0), 상품 상세 "도감에서 보기" (D-16)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/b_search_screen.dart';
import 'package:hobby_atlas/screens/d_kit_detail_screen.dart';
import 'package:hobby_atlas/screens/f_collection_screen.dart';
import 'package:hobby_atlas/screens/b_category_products.dart' show CategoryProductsScreen;
import 'package:hobby_atlas/screens/g_guide_tab.dart';
import 'package:hobby_atlas/screens/g_guide_view.dart';
import 'package:hobby_atlas/screens/guide/guide_search.dart';
import 'package:hobby_atlas/screens/j_announcement_screen.dart' show AnnouncementPager;
import 'package:hobby_atlas/screens/r_mezastar_screen.dart' show TagAtlasScreen;
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show db, fakeLoaders;

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(
        store: UserStore.memory(),
        child: PaneHost(child: child!),
      ),
      home: home,
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Widget _screen({bool overlay = false}) => Scaffold(
  body: SearchScreen(
    myChannels: const ['gundam'],
    onMyChannelsChanged: (_) {},
    onCamera: () {},
    overlay: overlay,
    loaders: fakeLoaders,
  ),
);

void main() {
  fixedNow = DateTime(2026, 10, 25, 21);

  test('작품 · 기체 찾기: 이름이 바로 맞는 기체 먼저 · 상품 없는 기체는 뺀다', () async {
    final index = await fakeLoaders.guideIndex();
    final hits = guideUnitHits(index, '스트라이크 건담');
    expect(hits.first.id, 'g3000u00100');
    expect(hits.every((u) => u.kitIds.isNotEmpty), isTrue);
    expect(index.unitOf('gu12')?.name, '스트라이크 건담');
    expect(guideUnitHits(index, ''), isEmpty);
  });

  testWidgets('종류 탭 처음 = 전체 상품 · 큰 탭 = 전체 + 분류 로고 · 검색창 없음 · 분류를 고르면 그 상품', (tester) async {
    await _pump(tester, _screen());
    expect(find.byType(CategoryProductsScreen), findsNothing); // 「전체」 탭 (목록 위에 같은 말을 또 쓰지 않는다)
    expect(find.byType(GpSearchBar), findsNothing); // 찾기는 위 줄 🔍 의 덮개
    final cat = find
        .byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('main-tab-gundam/'),
        )
        .first;
    await tester.tap(cat);
    await _settle(tester);
    expect(find.byType(CategoryProductsScreen), findsOneWidget);
    expect(find.byType(GpSearchBar), findsNothing); // 분류 안에서도 찾기 칸 없이
    // B-23g 작품별 묶음 머리 (2026-12-28 대개편 §3)
    expect(
      find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('section-'),
      ),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('main-tab-')));
    await _settle(tester);
    expect(find.byType(CategoryProductsScreen), findsNothing); // 「전체」 탭 (목록 위에 같은 말을 또 쓰지 않는다)
    expect(tester.takeException(), isNull);
  });

  testWidgets('§2 정렬은 도구 줄 오른쪽 둘째 칸 — 고르면 아이콘이 파랗고 목록 위 「최신순」 줄은 없다', (tester) async {
    await _pump(tester, _screen());
    expect(find.text('최신순'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('sort-button')));
    await _settle(tester);
    await tester.tap(find.text('발매일순').last);
    await _settle(tester);
    expect(tester.widget<ToolIcon>(find.byKey(const ValueKey('sort-button'))).color, Gp.accent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('도감 탭: 고르는 단계 없이 바로 첫 채널 도감 · 큰 탭으로 다른 채널', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: GuideTabScreen(
          myChannels: const ['gundam', 'beyblade'],
          onMyChannelsChanged: (_) {},
          loaders: fakeLoaders,
        ),
      ),
    );
    expect(find.byType(GuideView), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-channels')), findsNothing); // 옛 「어느 도감을 볼까요?」 칸 없음
    await tester.tap(find.byKey(const ValueKey('main-tab-beyblade')));
    await _settle(tester);
    expect(tester.widget<GuideView>(find.byType(GuideView)).channel, 'beyblade');
    expect(tester.takeException(), isNull);
  });

  testWidgets('G0-5 포켓몬 뒤 MEZASTAR · Frienda 로고 탭 → 태그 도감이 이 자리에 · 다른 채널이면 사라짐', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: GuideTabScreen(
          myChannels: const ['gundam', 'pokemon'],
          onMyChannelsChanged: (_) {},
          loaders: fakeLoaders,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('main-tab-tag:mezastar')), findsOneWidget);
    expect(find.byKey(const ValueKey('main-tab-tag:frienda')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('main-tab-tag:mezastar'))); // 포켓몬 도감 · 카드 탭 뒤
    await tester.tap(find.byKey(const ValueKey('main-tab-tag:mezastar')));
    await _settle(tester);
    expect(find.byType(GuideView), findsNothing);
    expect(tester.widget<TagAtlasScreen>(find.byType(TagAtlasScreen)).embedded, isTrue);
    await tester.ensureVisible(find.byKey(const ValueKey('main-tab-gundam')));
    await tester.tap(find.byKey(const ValueKey('main-tab-gundam')));
    await _settle(tester);
    expect(find.byType(TagAtlasScreen), findsNothing);
    expect(tester.widget<GuideView>(find.byType(GuideView)).channel, 'gundam');
    expect(tester.takeException(), isNull);
  });

  testWidgets('B-26 도감 탭이 🔍 범위를 알린다 = 지금 보는 채널 도감', (tester) async {
    SearchScope? scope;
    await _pump(
      tester,
      Scaffold(
        body: GuideTabScreen(
          myChannels: const ['gundam', 'beyblade'],
          onMyChannelsChanged: (_) {},
          onScope: (sc) => scope = sc,
          loaders: fakeLoaders,
        ),
      ),
    );
    expect(scope?.label, contains('도감'));
    final kits = await fakeLoaders.kits(const ['gundam', 'beyblade']);
    expect(kits.map((k) => k.franchiseId).toSet(), hasLength(greaterThan(1)), reason: '두 채널 상품으로 시험');
    expect(kits.where(scope!.test).every((k) => k.franchiseId == 'gundam'), isTrue);
    await tester.tap(find.byKey(const ValueKey('main-tab-beyblade')));
    await _settle(tester);
    expect(kits.where(scope!.test).every((k) => k.franchiseId == 'beyblade'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('B-26 검색 덮개: 범위 표시 + × 로 지우기', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: SearchScreen(
          myChannels: const ['gundam'],
          onMyChannelsChanged: (_) {},
          onCamera: () {},
          overlay: true,
          scope: SearchScope(label: '내 것', icon: Icons.person_outline, test: (_) => false),
          loaders: fakeLoaders,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('search-scope')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-scope-clear')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('search-scope')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('컬렉션: 내 정보 Lv(CollectionJump.guide) → 아래 탭 도감으로 (onGuide)', (tester) async {
    var opened = 0;
    Widget build(int tick) => Scaffold(
      body: CollectionScreen(
        myChannels: const ['gundam'],
        onMyChannelsChanged: (_) {},
        onGoSearch: () {},
        onGuide: () => opened++,
        loaders: fakeLoaders,
        jump: CollectionJump.guide,
        jumpTick: tick,
      ),
    );
    await _pump(tester, build(0));
    await tester.tap(find.byKey(const ValueKey('tab-mypage')));
    await _settle(tester);
    expect(find.byType(GuideView), findsNothing); // 컬렉션 안에는 도감이 없다
    expect(tester.takeException(), isNull);
    expect(opened, 0);
  });

  testWidgets('검색 덮개: 맞는 기체 줄 → 도감 기체 시트 · 기체별로 묶기', (tester) async {
    await _pump(tester, _screen(overlay: true));
    await tester.enterText(find.byType(TextField), '스트라이크');
    await _settle(tester);
    expect(find.byKey(const ValueKey('guide-hits')), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-hit-g3000u00100')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('group-toggle')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('grouped-results')), findsOneWidget);
    expect(find.byKey(const ValueKey('unit-head-g3000u00100')), findsOneWidget);

    // 기체 줄 → 그 작품 도감 + 그 기체 시트
    await tester.tap(find.byKey(const ValueKey('guide-hit-g3000u00100')));
    await _settle(tester);
    expect(find.byType(WorkGuideScreen), findsOneWidget);
    expect(find.text('스트라이크 건담'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('검색 덮개: 예고 제목도 찾는다 (B-18, 옛 캘린더 · 예고 목록 찾기 칸) → 예고 상세', (tester) async {
    await _pump(tester, _screen(overlay: true));
    await tester.enterText(find.byType(TextField), '재판 회의');
    await _settle(tester);
    final hits = find.byKey(const ValueKey('search-anns'));
    expect(hits, findsOneWidget);
    expect(find.descendant(of: hits, matching: find.byType(ThumbRow)), findsNWidgets(2)); // ann01 · ann08
    await tester.tap(find.descendant(of: hits, matching: find.byType(ThumbRow)).first);
    await _settle(tester);
    expect(find.byType(AnnouncementPager), findsOneWidget); // 맞은 둘 사이를 넘긴다
    expect(tester.takeException(), isNull);
  });

  testWidgets('상품 상세: 건담 상품은 "도감에서 보기" → 그 기체 시트', (tester) async {
    final kit = (db['kits']! as List).map(Kit.fromJson).nonNulls.firstWhere((k) => k.id == 'gu12');
    await _pump(tester, KitDetailScreen(kit: kit, loaders: fakeLoaders));
    final link = find.byKey(const ValueKey('guide-link'));
    await tester.scrollUntilVisible(link, 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('도감'), findsOneWidget);
    await tester.tap(link);
    await _settle(tester);
    expect(find.byType(WorkGuideScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
