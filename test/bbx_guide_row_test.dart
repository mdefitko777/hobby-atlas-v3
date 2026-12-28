// G-6 베이 도감 위 줄 블레이더 그림 (2026-12-28 대개편 §4 A) — 세로 묶음 목록 대신 한 줄, 누르면 그 블레이더의 베이만

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/api.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/guide/bbx_guide.dart';
import 'package:hobby_atlas/screens/guide/guide_parts.dart';
import 'package:hobby_atlas/theme.dart';

BbxTop _top(String id, String kit) =>
    BbxTop(id: id, line: 'BX', name: id, image: '', owned: 0, total: 1, parts: const [], kitIds: [kit]);

World _blader(String id, String label, List<String> kits) =>
    World(id: id, franchiseId: 'beyblade', label: label, subtitle: '드림즈', image: '', total: 0, owned: 0, kitIds: kits);

void main() {
  testWidgets('블레이더 줄: 전체 + 블레이더 · 누르면 그 블레이더의 베이만 · 두 번 누르면 세로 목록', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final loaders = Loaders(
      bbxTops: () async => [_top('BX-01', 'k1'), _top('BX-02', 'k2'), _top('BX-03', 'k3')],
      worlds: (_) async => [
        _blader('beyblade-bx', 'BX', ['k1', 'k2', 'k3']), // 라인 묶음은 블레이더가 아니다
        _blader('blader-kun', '쿵', ['k1', 'k3']),
        _blader('blader-ryu', '류크롬', ['k2']),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (context, child) => MarksHost(
          store: UserStore.memory(),
          child: PaneHost(child: child!),
        ),
        home: Scaffold(
          body: BbxGuide(loaders: loaders, find: GuideFind('')),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    // 처음은 가로 줄 (세로 목록 = 두 번 누르기)
    expect(find.byKey(guideDirKey), findsOneWidget);
    expect(find.byKey(guideDirHandleKey), findsNothing);
    expect(find.byKey(const ValueKey('guide-bey-all')), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-blader-beyblade-bx')), findsNothing);
    expect(find.byKey(const ValueKey('top-BX-02')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('guide-blader-blader-kun')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('top-BX-01')), findsOneWidget);
    expect(find.byKey(const ValueKey('top-BX-03')), findsOneWidget);
    expect(find.byKey(const ValueKey('top-BX-02')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('guide-bey-all')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('top-BX-02')), findsOneWidget);

    // 고른 칸(전체)을 두 번 누르면 옛 세로 목록 (손잡이가 생긴다)
    await tester.tap(find.byKey(const ValueKey('guide-bey-all')));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const ValueKey('guide-bey-all')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(guideDirHandleKey), findsOneWidget);
    expect(find.byKey(const ValueKey('guide-blader-blader-kun')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
