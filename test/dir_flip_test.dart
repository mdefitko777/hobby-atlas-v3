// 가로 ↔ 세로 단추 (2027-01-02 주인: 두 번 누르기는 안 보이고 잘 안 눌렸다): 종류 · 도감 줄 오른쪽 끝. 기기에 기억

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/g_guide_tab.dart';
import 'package:hobby_atlas/screens/s_app_shell.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show fakeLoaders;

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

/// 줄 오른쪽 끝의 가로 · 세로 단추 (한 화면에 하나)
Future<void> _flip(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('dir-flip')).hitTestable());
  await _frames(t);
}

void main() {
  setUp(() => fixedNow = DateTime(2026, 10, 25, 21));
  tearDown(() => fixedNow = null);

  testWidgets('종류 · 도감: 단추 → 세로 ↔ 가로 · 기기에 기억', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = UserStore.memory();
    await t.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (context, child) => MarksHost(
          store: store,
          child: PaneHost(child: child!),
        ),
        home: AppShell(loaders: fakeLoaders),
      ),
    );
    await _frames(t);
    await t.tap(find.text('종류').last);
    await _frames(t);
    expect(find.byKey(const ValueKey('type-browse')), findsNothing);

    await _flip(t);
    expect(store.typeDirColumn, isTrue);
    expect(find.byKey(const ValueKey('type-browse')), findsOneWidget);
    expect(find.byKey(const ValueKey('browse-dir')), findsOneWidget);

    await _flip(t);
    expect(store.typeDirColumn, isFalse);
    expect(find.byKey(const ValueKey('type-browse')), findsNothing);

    await t.tap(find.text('도감').last);
    await _frames(t);
    SideDirectory dir() => t.widget<SideDirectory>(find.byType(SideDirectory));
    expect(dir().horizontal, isFalse);
    await _flip(t);
    expect(store.guideFlipped.contains('gundam'), isTrue);
    expect(dir().horizontal, isTrue);
    expect(store.toJson()['local_state'], containsPair('guide_flipped', ['gundam'])); // 기기에 기억
    // 가로일 때는 큰 탭 줄이 따로 없고 「건담」 탭이 로고 줄 맨 앞 (한 줄 덜 쓰기)
    expect(find.byType(MainTabRow), findsNothing);
    expect(find.byKey(const ValueKey('main-tab-gundam')), findsOneWidget);
    await _flip(t);
    expect(store.guideFlipped.contains('gundam'), isFalse);
    expect(find.byType(MainTabRow), findsOneWidget);
    await _flip(t);
    expect(store.guideFlipped.contains('gundam'), isTrue);
    await _flip(t);
    expect(store.guideFlipped.contains('gundam'), isFalse);
    expect(dir().horizontal, isFalse);
    expect(t.takeException(), isNull);
  });
  testWidgets('도감마다 따로: MEZASTAR · 베이는 처음 가로 (한 줄), 단추 → 세로 · 건담은 그대로 · 맨 앞 탭 ▾ → 다른 도감', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = UserStore.memory();
    await t.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (context, child) => MarksHost(
          store: store,
          child: PaneHost(child: child!),
        ),
        home: Scaffold(
          body: GuideTabScreen(
            myChannels: const ['gundam', 'beyblade', 'pokemon'],
            onMyChannelsChanged: (_) {},
            loaders: fakeLoaders,
          ),
        ),
      ),
    );
    await _frames(t);
    await t.ensureVisible(find.byKey(const ValueKey('main-tab-tag:mezastar')));
    await t.tap(find.byKey(const ValueKey('main-tab-tag:mezastar')));
    await _frames(t);
    expect(find.byType(MainTabRow), findsNothing); // 가로 = 큰 탭 줄이 따로 없다
    expect(find.byKey(const ValueKey('main-tab-gundam')), findsOneWidget); // 다른 도감으로 가는 길은 남는다
    await _flip(t);
    expect(store.guideFlipped, {'tag:mezastar'});
    expect(find.byType(MainTabRow), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('main-tab-beyblade')));
    await t.tap(find.byKey(const ValueKey('main-tab-beyblade')));
    await _frames(t);
    expect(find.byType(MainTabRow), findsNothing); // 베이는 처음 가로
    // 맨 앞 탭 ▾ → 다른 도감 고르기 시트 (가로로 바꾼 뒤에도 바로 다른 도감으로)
    await t.tap(find.byKey(const ValueKey('main-tab-beyblade')));
    await _frames(t);
    await t.tap(find.byKey(const ValueKey('guide-pick-gundam')));
    await _frames(t);
    expect(find.byType(MainTabRow), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('main-tab-beyblade')));
    await t.tap(find.byKey(const ValueKey('main-tab-beyblade')));
    await _frames(t);
    await _flip(t);
    expect(store.guideFlipped, {'tag:mezastar', 'beyblade'});
    await t.ensureVisible(find.byKey(const ValueKey('main-tab-gundam')));
    await t.tap(find.byKey(const ValueKey('main-tab-gundam')));
    await _frames(t);
    expect(find.byType(MainTabRow), findsOneWidget); // 건담은 처음 세로 그대로
    expect(t.takeException(), isNull);
  });
}
