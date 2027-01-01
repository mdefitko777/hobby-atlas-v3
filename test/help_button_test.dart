// ? 안내 (lib/widgets/coach.dart · help.dart) — 동그라미 · 화살표 · 카드 · ‹ › · 처음 한 번 · 서랍 › 사용법
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/a_home_screen.dart' show homeSteps;
import 'package:hobby_atlas/screens/b_search_screen.dart' show searchTour;
import 'package:hobby_atlas/screens/d_kit_detail_screen.dart';
import 'package:hobby_atlas/screens/f_collection_screen.dart' show collectionTour;
import 'package:hobby_atlas/screens/g_guide_view.dart' show guideTours;
import 'package:hobby_atlas/screens/h_calendar_screen.dart' show calendarTour;
import 'package:hobby_atlas/screens/i_profile_screen.dart' show profileTour;
import 'package:hobby_atlas/screens/s_app_shell.dart';
import 'package:hobby_atlas/screens/u_social.dart' show MyAvatar;
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show db, fakeLoaders;

Future<void> _frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _show(WidgetTester tester, Widget home) async {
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
  await _frames(tester);
}

String _text(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('coach-text'))).data!;

final _tour = CoachTour('test', '시험', [
  CoachStep(Icons.tune, '필터', '필터를 통해 결과를 줄여 보세요.'),
  CoachStep.dot(Gp.accent, '발매', '발매일은 이 색이에요.'),
  CoachStep(Icons.flag_outlined, '제보', '정보가 틀렸으면 제보해 주세요.'),
]);

/// 화면의 모든 안내 — 문장 규칙 검사용
List<CoachTour> _allTours() => [
  CoachTour('home', '홈', [...topRowSteps, ...homeSteps]),
  searchTour,
  calendarTour,
  collectionTour,
  ...guideTours(),
  detailTour,
  profileTour,
];

void main() {
  fixedNow = DateTime(2026, 10, 25, 21);
  setUp(Coach.debugReset);
  tearDown(Coach.debugReset);

  testWidgets('? — 누르면 단추에 동그라미 · 점은 가운데 카드 · ‹ › 로 넘기고 마지막은 닫기', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        home: Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.tune)),
              HelpButton(tour: _tour),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(HelpButton)), const Size(ToolIcon.width, 48)); // ToolIcon 한 칸
    expect(find.byTooltip('도움말'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-layer')), findsOneWidget);
    expect(find.byKey(const Key('coach-ring')), findsOneWidget); // 화면의 필터 단추를 찾았다
    expect(_text(tester), '필터를 통해 결과를 줄여 보세요.');
    expect(find.byKey(const Key('coach-prev')), findsNothing); // 첫 장
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-dim')), findsOneWidget); // 점 = 가운데 카드
    expect(find.text('발매'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-prev')));
    await tester.pumpAndSettle();
    expect(find.text('필터'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-layer'))); // 아무 데나 눌러도 다음
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pumpAndSettle();
    expect(find.text('확인'), findsOneWidget); // 마지막 장 (화면에 없는 깃발 → 카드)
    expect(find.byKey(const Key('coach-dim')), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-layer')), findsNothing);
  });

  testWidgets('긴 안내 — 아홉 장부터는 점 대신 몇 째 / 전부 · 작은 폰에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final long = CoachTour('long', '긴 것', [
      for (var i = 0; i < 20; i++) CoachStep(Icons.tune, '장 $i', '아주 긴 문장도 카드 안에서 줄을 바꿔 모두 보여야 해요 $i.', card: true),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        home: Scaffold(
          body: Center(child: HelpButton(tour: long)),
        ),
      ),
    );
    await tester.tap(find.byType(HelpButton));
    await tester.pumpAndSettle();
    expect(find.text('1 / 20'), findsOneWidget);
    await tester.tap(find.byKey(const Key('coach-skip'))); // 건너뛰기
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-layer')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('처음 한 번 — 앞 몇 장만 저절로 · 두 번째는 뜨지 않고 ? 는 전부', (tester) async {
    Coach.debugReset(enabled: true);
    final tour = CoachTour('first', '처음', [
      for (var i = 0; i < 6; i++) CoachStep(Icons.tune, '장 $i', '문장 $i.', card: true),
    ], first: 3);
    Widget page() => MaterialApp(
      theme: buildGpTheme(),
      home: Scaffold(
        appBar: AppBar(actions: [HelpButton(tour: tour)]),
      ),
    );
    await tester.pumpWidget(page());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-layer')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('coach-next')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('coach-layer')), findsNothing); // 세 장 뒤 닫힘
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('coach-layer')), findsNothing); // 이미 봤다
    await tester.tap(find.byTooltip('도움말'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 6'), findsNothing);
    var n = 1;
    while (find.text('확인').evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('coach-next')));
      await tester.pumpAndSettle();
      n++;
    }
    expect(n, 6); // ? 는 여섯 장 전부
  });

  test('문구 규칙 — 문장 안에 쉼표 없음 · 「여기서」 없음 · 번호 대신 ID · 마침표로 끝', () {
    for (final t in _allTours()) {
      for (final s in t.steps) {
        expect(s.text, isNot(contains(',')), reason: '${t.id} ${s.title}');
        expect(s.text, isNot(contains('여기서')), reason: '${t.id} ${s.title}');
        expect(s.text, isNot(contains('번호')), reason: '${t.id} ${s.title}');
        expect(s.text, endsWith('.'), reason: '${t.id} ${s.title}');
        expect(s.title, isNot(contains('.')), reason: '${t.id} 제목은 명사');
      }
    }
  });

  testWidgets('위 줄 ? 는 없고 서랍 › 사용법 = 화면 이름 목록 · 누르면 그 안내 (가운데 카드)', (tester) async {
    await _show(tester, AppShell(loaders: fakeLoaders));
    expect(find.byTooltip('도움말'), findsNothing); // 2026-11-21 주인: 위 줄 · 탭 안의 ? 를 서랍으로
    await tester.tap(find.byType(MyAvatar).first);
    await _frames(tester, 3);
    await tester.tap(find.byKey(const ValueKey('drawer-help')));
    await _frames(tester);
    expect(find.byType(HelpPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('help-tour-calendar')));
    await _frames(tester, 3);
    expect(_text(tester), '필터를 통해 보고 싶은 일정만 남겨 보세요.');
    // 캘린더 점 색은 뜻마다 다르다 (2026-11-22 주인) — 꽉 찬 점 여섯 색 + 속 빈 동그라미 모양 한 장
    final dots = [
      for (final s in calendarTour.steps)
        if (s.dot) s,
    ];
    expect(
      {
        for (final s in dots)
          if (!s.hollow) s.color,
      }.length,
      6,
    );
    expect(dots.where((s) => s.hollow), hasLength(1));
    await tester.tap(find.byKey(const Key('coach-skip')));
    await _frames(tester, 2);
    final list = find.descendant(of: find.byType(HelpPage), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byKey(const ValueKey('help-tour-widgets')), 300, scrollable: list);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상품 상세 — 오른쪽 위 ? (뒤로 맞은편) · 누르면 13장', (tester) async {
    final kit = (db['kits']! as List).map(Kit.fromJson).nonNulls.firstWhere((k) => k.id == 'gu02');
    await _show(tester, KitDetailScreen(kit: kit, loaders: fakeLoaders));
    final help = tester.getCenter(find.byTooltip('도움말'));
    final back = tester.getCenter(find.byTooltip('이전 화면'));
    expect(help.dy, closeTo(back.dy, 1));
    expect(help.dx, greaterThan(300));
    expect(detailTour.steps, hasLength(13));
    await tester.tap(find.byTooltip('도움말'));
    await _frames(tester, 3);
    expect(find.text('1 / 13'), findsOneWidget);
    expect(find.text('좋아요'), findsWidgets);
  });

  testWidgets('나란히 보기 — 상세의 ? 는 왼쪽 목록이 아니라 상세 안의 ♡ 에 동그라미', (tester) async {
    tester.view.physicalSize = const Size(1080, 928);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (c, child) => MarksHost(
          store: UserStore.memory(),
          child: PaneHost(child: child!),
        ),
        home: AppShell(loaders: fakeLoaders),
      ),
    );
    await _frames(tester);
    await tester.tap(find.byType(ProductTile).first);
    await _frames(tester);
    final help = tester.element(find.byType(HelpButton));
    final r = Coach.debugFind(help, detailTour.steps.first)!;
    expect(r.center.dx, greaterThan(540)); // 오른쪽 칸 (상세)
  });
}
