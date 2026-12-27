// 상세 정가 아래 세 칸(D-5a: 시세 · 조립 설명서 · 내 것) + 「내 것」 화면(D-19: 내 기록 · 예약 · 내 사진 · 친구, 2026-12-28 대개편)
// 데이터는 test/fixtures/sample-db.json (layout_test 의 가짜 Loaders)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/api.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/l10n/l10n.dart';
import 'package:hobby_atlas/logic/preorder.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/d_kit_detail_screen.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show db, fakeLoaders;

Kit _kit(String id) => Kit.fromJson((db['kits']! as List).firstWhere((k) => (k as Map)['id'] == id))!;

const _chips = ValueKey('detail-chips');
const _market = ValueKey('chip-market');
const _preorder = ValueKey('chip-preorder');
const _paid = ValueKey('chip-paid');

Future<void> _pump(WidgetTester tester, UserStore store, Kit kit, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(
        store: store,
        child: PaneHost(child: child!),
      ),
      home: KitDetailScreen(
        kit: kit,
        loaders: Loaders(kits: fakeLoaders.kits, kitsByIds: fakeLoaders.kitsByIds),
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Finder _in(ValueKey<String> key, Finder f) => find.descendant(of: find.byKey(key), matching: f);

const _mine = ValueKey('detail-mine');

Future<void> _openMine(WidgetTester tester) async {
  await tester.tap(find.byKey(_mine));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(find.byType(MyKitScreen), findsOneWidget);
}

void main() {
  fixedNow = DateTime(2026, 10, 25, 21);

  testWidgets('상세: 정가 아래 세 칸 한 줄 (시세 · 내 것), 예약 · 구매가 칩은 상세에 없다', (tester) async {
    await _pump(tester, UserStore.memory(), _kit('gu03'));
    expect(find.byKey(_chips), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(_market)).dy, tester.getTopLeft(find.byKey(_mine)).dy);
    expect(find.byKey(_preorder), findsNothing);
    expect(find.byKey(_paid), findsNothing);
  });

  testWidgets('내 것 · 좋아요 · 예약 없음: 예약 + 칸 → 예약 시트, 빈 예약 줄은 없다', (tester) async {
    await _pump(tester, UserStore.memory(), _kit('gu03'));
    await _openMine(tester);
    expect(find.byKey(_preorder), findsOneWidget);
    expect(find.byKey(_paid), findsNothing);
    expect(find.byKey(const ValueKey('preorder-row')), findsNothing);
    await tester.tap(find.byKey(_preorder));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pre-shop')), findsOneWidget);
  });

  testWidgets('내 것 · 예약을 적었으면 예약 줄', (tester) async {
    final store = UserStore.memory()..putPreorder('gu03', const Preorder(shop: '동네 샵', price: 8800));
    await _pump(tester, store, _kit('gu03'));
    await _openMine(tester);
    expect(find.byKey(const ValueKey('preorder-row')), findsOneWidget);
    expect(find.byKey(_preorder), findsNothing);
  });

  testWidgets('내 것 · 구매함 · 구매가 없음: 내 기록 + 칸 → 입력 시트', (tester) async {
    final store = UserStore.memory()..setStatus('gu06', CollectStatus.owned);
    await _pump(tester, store, _kit('gu06'));
    await _openMine(tester);
    expect(find.byKey(_paid), findsOneWidget);
    expect(find.byKey(_preorder), findsNothing, reason: '구매함은 예약 칸이 없다');
    expect(find.byKey(const ValueKey('paid-row')), findsNothing);
    await tester.tap(find.byKey(_paid));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paid-field')), findsOneWidget);
  });

  testWidgets('내 것 · 구매함 · 구매가 있음: 구매가 줄 · + 칸 없음', (tester) async {
    await _pump(tester, UserStore.memory(), _kit('gu01')); // 구매함 · 41,000원
    await _openMine(tester);
    expect(find.byKey(const ValueKey('paid-row')), findsOneWidget);
    expect(find.byKey(_paid), findsNothing);
  });

  testWidgets('시세는 그래프 아이콘 — ↗ 는 공식 링크에만', (tester) async {
    await _pump(tester, UserStore.memory(), _kit('gu03'));
    expect(_in(_market, find.byIcon(marketIcon)), findsOneWidget);
    expect(marketIcon, isNot(Icons.north_east));
    expect(_in(_chips, find.byIcon(Icons.north_east)), findsNothing);
    expect(find.byIcon(Icons.north_east), findsWidgets); // 아래 고정 바 「공식」
    expect(detailTour.steps.where((h) => h.icon == marketIcon), hasLength(1));
  });

  for (final lang in AppLang.values) {
    testWidgets('360 dp 에서 넘치지 않는다 · 세 칸은 한 줄 · 내 것도 (${lang.name})', (tester) async {
      L10n.debugSet(lang);
      addTearDown(() => L10n.debugSet(AppLang.ko));
      const narrow = Size(360, 780);
      await _pump(tester, UserStore.memory()..setStatus('gu06', CollectStatus.owned), _kit('gu06'), size: narrow);
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(find.byKey(_market)).dy, tester.getTopLeft(find.byKey(_mine)).dy);
      await _openMine(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
