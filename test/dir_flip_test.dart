// 가로 ↔ 세로 두 번 누르기 (2026-12-28 주인): 종류 「전체」 → 세로 묶음 목록, 도감 고른 작품 → 가로 로고 줄. 기기에 기억

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/s_app_shell.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show fakeLoaders;

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _double(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 60));
  await t.tap(f);
  await _frames(t);
}

void main() {
  setUp(() => fixedNow = DateTime(2026, 10, 25, 21));
  tearDown(() => fixedNow = null);

  testWidgets('종류: 「전체」 두 번 → 세로 묶음 목록 · 다시 두 번 → 가로 로고 줄 · 도감: 고른 작품 두 번 → 가로 · 기기에 기억', (t) async {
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

    await _double(t, find.byKey(const ValueKey('main-tab-')));
    expect(store.typeDirColumn, isTrue);
    expect(find.byKey(const ValueKey('type-browse')), findsOneWidget);
    expect(find.byKey(const ValueKey('browse-dir')), findsOneWidget);

    await _double(t, find.byKey(const ValueKey('main-tab-')));
    expect(store.typeDirColumn, isFalse);
    expect(find.byKey(const ValueKey('type-browse')), findsNothing);

    await t.tap(find.text('도감').last);
    await _frames(t);
    SideDirectory dir() => t.widget<SideDirectory>(find.byType(SideDirectory));
    expect(dir().horizontal, isFalse);
    final selected = find.byWidgetPredicate((w) => w is SideDirItem && w.selected).first;
    await _double(t, selected);
    expect(store.guideDirRow, isTrue);
    expect(dir().horizontal, isTrue);
    expect(store.toJson()['local_state'], containsPair('guide_dir_row', true)); // 기기에 기억
    // 가로일 때는 큰 탭 줄이 따로 없고 「건담」 탭이 로고 줄 맨 앞 (한 줄 덜 쓰기) — 두 번 누르면 세로로
    expect(find.byType(MainTabRow), findsNothing);
    expect(find.byKey(const ValueKey('main-tab-gundam')), findsOneWidget);
    await _double(t, find.byKey(const ValueKey('main-tab-gundam')));
    expect(store.guideDirRow, isFalse);
    expect(find.byType(MainTabRow), findsOneWidget);
    await _double(t, find.byWidgetPredicate((w) => w is SideDirItem && w.selected).first);
    expect(store.guideDirRow, isTrue);
    await _double(t, find.byWidgetPredicate((w) => w is SideDirItem && w.selected).first);
    expect(store.guideDirRow, isFalse);
    expect(dir().horizontal, isFalse);
    expect(t.takeException(), isNull);
  });
}
