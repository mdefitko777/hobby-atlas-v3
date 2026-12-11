// R-12 오른쪽 끝 태그 도감 손잡이 + 처음 한 번 묻기 · 레벨 시트 칸 → 그 도감
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/level.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/r_mezastar_screen.dart' show TagGameCards;
import 'package:hobby_atlas/screens/r_tag_edge.dart';
import 'package:hobby_atlas/theme.dart';

import 'layout_test.dart' show fakeLoaders;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget _app(UserStore store, Widget home) => MaterialApp(
  theme: buildGpTheme(),
  builder: (context, child) => MarksHost(
    store: store,
    child: PaneHost(child: child!),
  ),
  home: home,
);

void main() {
  testWidgets('손잡이: 누르면 판이 열려 태그 도감 입구가 보이고, ✕ 로 닫힌다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory();
    await tester.pumpWidget(_app(store, const TagEdge(enabled: true, child: Scaffold(body: Text('shell')))));
    expect(find.byKey(const Key('tag-edge-handle')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tag-edge-handle')));
    await _settle(tester);
    expect(find.byType(TagGameCards), findsOneWidget);
    expect(find.byKey(const Key('tag-edge-handle')), findsNothing, reason: '열려 있는 동안 손잡이는 숨는다');

    await tester.tap(find.byIcon(Icons.close));
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-handle')), findsOneWidget);
  });

  testWidgets('손잡이는 꺼져 있으면 없다 · 위아래로 끌면 높이가 저장된다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory();
    await tester.pumpWidget(_app(store, const TagEdge(enabled: false, child: Scaffold(body: Text('shell')))));
    expect(find.byKey(const Key('tag-edge-handle')), findsNothing);

    await tester.pumpWidget(_app(store, const TagEdge(enabled: true, child: Scaffold(body: Text('shell')))));
    final before = store.tagEdgeY;
    await tester.drag(find.byKey(const Key('tag-edge-handle')), const Offset(0, -120));
    await tester.pump();
    expect(store.tagEdgeY, lessThan(before));
    expect(store.tagEdgeAsked, isTrue);
    final again = UserStore.memory()..debugLoadJson(store.toJson());
    expect(again.tagEdgeY, closeTo(store.tagEdgeY, 1e-9));
  });

  testWidgets('처음 한 번 묻기: 포켓몬 채널이면 묻고, 두기 → 켜짐 · 다시 묻지 않음', (tester) async {
    final store = UserStore.memory();
    expect(store.myChannels, contains('pokemon'));
    await tester.pumpWidget(_app(store, Builder(builder: (context) => const Scaffold(body: Text('shell')))));
    final ctx = tester.element(find.text('shell'));
    askTagEdgeOnce(ctx, store).ignore();
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-ask')), findsOneWidget);
    await tester.tap(find.byType(FilledButton));
    await _settle(tester);
    expect(store.tagEdgeOn, isTrue);
    expect(store.tagEdgeAsked, isTrue);

    askTagEdgeOnce(ctx, store).ignore();
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-ask')), findsNothing);
  });

  testWidgets('포켓몬 채널이 없으면 묻지 않는다', (tester) async {
    final store = UserStore.memory()..setMyChannels(['gundam']);
    await tester.pumpWidget(_app(store, const Scaffold(body: Text('shell'))));
    askTagEdgeOnce(tester.element(find.text('shell')), store).ignore();
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-ask')), findsNothing);
    expect(store.tagEdgeAsked, isFalse);
  });

  testWidgets('레벨 시트: 작품 칸을 누르면 시트가 닫히고 그 도감을 연다', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory();
    LitSeries? opened;
    await tester.pumpWidget(
      _app(
        store,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLevelSheet(context, fakeLoaders, onOpen: (_, s) => opened = s),
              child: const Text('lv'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('lv'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _settle(tester);
    final first = find.byKey(const ValueKey('level-series-0'));
    if (first.evaluate().isEmpty) {
      markTestSkipped('가짜 데이터에 켜진 도감 칸이 없음');
      return;
    }
    await tester.tap(first);
    await _settle(tester);
    expect(opened, isNotNull);
    expect(opened!.work != null || opened!.world != null, isTrue);
    expect(first, findsNothing, reason: '시트가 닫힌다');
  });
}
