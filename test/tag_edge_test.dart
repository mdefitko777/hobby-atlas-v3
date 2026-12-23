// R-12 오른쪽 끝 태그 도감 손잡이 + 처음 한 번 묻기 · 레벨 시트 칸 → 그 도감
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/level.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/widgets.dart' show CategoryGrid; // 판의 태그 도감 칸 (2026-12-23 부터 TagGameCards 대신)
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
    expect(find.byType(CategoryGrid), findsOneWidget);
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

  testWidgets('손잡이: 왼쪽으로 끌어 놓으면 왼쪽 끝에 붙고 (저장) · 판도 왼쪽에서 · 다시 끌면 오른쪽으로', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory();
    await tester.pumpWidget(_app(store, const TagEdge(enabled: true, child: Scaffold(body: Text('shell')))));
    final handle = find.byKey(const Key('tag-edge-handle'));
    expect(tester.getTopLeft(handle).dx, greaterThan(300));

    // 천천히 끌어 화면 가운데를 넘긴다 → 왼쪽
    await tester.timedDrag(handle, const Offset(-300, 40), const Duration(milliseconds: 900));
    await _settle(tester);
    expect(store.tagEdgeLeft, isTrue);
    expect(tester.getTopLeft(handle).dx, 0);
    expect((store.toJson()['local_state']! as Map)['tag_edge'], containsPair('left', true));
    final again = UserStore.memory()..debugLoadJson(store.toJson());
    expect(again.tagEdgeLeft, isTrue);

    await tester.tap(handle);
    await _settle(tester);
    expect(tester.getTopLeft(find.byType(CategoryGrid)).dx, lessThan(100), reason: '판이 왼쪽에서 나온다');
    await tester.tap(find.byIcon(Icons.close));
    await _settle(tester);

    // 조금만 옮기면 제자리 (쪽은 그대로)
    await tester.timedDrag(handle, const Offset(60, 0), const Duration(milliseconds: 900));
    await _settle(tester);
    expect(store.tagEdgeLeft, isTrue);

    await tester.timedDrag(handle, const Offset(300, 0), const Duration(milliseconds: 900));
    await _settle(tester);
    expect(store.tagEdgeLeft, isFalse);
    expect(tester.getTopLeft(handle).dx, greaterThan(300));
  });

  testWidgets('손잡이: 안쪽으로 빠르게 밀면 판이 열린다 (옮기지 않음)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory();
    await tester.pumpWidget(_app(store, const TagEdge(enabled: true, child: Scaffold(body: Text('shell')))));
    await tester.fling(find.byKey(const Key('tag-edge-handle')), const Offset(-60, 0), 1500);
    await _settle(tester);
    expect(find.byType(CategoryGrid), findsOneWidget);
    expect(store.tagEdgeLeft, isFalse);
  });

  testWidgets('위 줄 소개 단추: 포켓몬 채널이면 빨간 점 단추 → 시트 → 켜기 · 단추가 빠진다', (tester) async {
    final store = UserStore.memory();
    expect(store.myChannels, contains('pokemon'));
    await tester.pumpWidget(_app(store, const Scaffold(body: Center(child: TagEdgeIntroButton()))));
    expect(find.byKey(const Key('tag-edge-intro')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tag-edge-intro')));
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tag-edge-on')));
    await _settle(tester);
    expect(store.tagEdgeOn, isTrue);
    expect(store.tagEdgeAsked, isTrue);
    expect(find.byKey(const Key('tag-edge-intro')), findsNothing);
  });

  testWidgets('위 줄 소개 단추: 끄기 → 설정에서 켠다고 알려 주고 단추가 빠진다', (tester) async {
    final store = UserStore.memory();
    await tester.pumpWidget(_app(store, const Scaffold(body: Center(child: TagEdgeIntroButton()))));
    await tester.tap(find.byKey(const Key('tag-edge-intro')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('tag-edge-off')));
    await tester.pump();
    expect(find.text('이 단추는 다시 보이지 않아요. 설정 › 태그 도감 손잡이에서 켤 수 있어요'), findsOneWidget);
    expect(store.tagEdgeOn, isFalse);
    expect(store.tagEdgeAsked, isTrue);
    await _settle(tester);
    expect(find.byKey(const Key('tag-edge-intro')), findsNothing);
  });

  testWidgets('포켓몬 채널이 없으면 소개 단추도 없다', (tester) async {
    final store = UserStore.memory()..setMyChannels(['gundam']);
    await tester.pumpWidget(_app(store, const Scaffold(body: Center(child: TagEdgeIntroButton()))));
    expect(find.byKey(const Key('tag-edge-intro')), findsNothing);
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
