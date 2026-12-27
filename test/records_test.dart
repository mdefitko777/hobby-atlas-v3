// 내 기록(구매일 · 보관 장소 · 메모) · 월별 지출 · 컬렉션 정렬 · 직접 연결한 바코드
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/api.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/l10n/l10n.dart';
import 'package:hobby_atlas/logic/collection_rules.dart';
import 'package:hobby_atlas/logic/preorder.dart';
import 'package:hobby_atlas/logic/spend.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/d_kit_detail_screen.dart';
import 'package:hobby_atlas/screens/e_camera_screen.dart';
import 'package:hobby_atlas/screens/f_collection_screen.dart';
import 'package:hobby_atlas/screens/i_spend_screen.dart';
import 'package:hobby_atlas/theme.dart';

import 'layout_test.dart' show fakeLoaders;
import 'real_features_test.dart' show kit;

Future<void> _show(WidgetTester tester, Widget screen, UserStore store, {Size size = const Size(390, 844)}) async {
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
      home: screen,
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  final today = DateTime(2026, 12, 20, 21);
  setUp(() => fixedNow = today);
  tearDown(() => fixedNow = null);

  group('구매일', () {
    test('구매함에 넣으면 오늘 · 값과 메모를 고쳐도 그대로 · 손으로 고친다', () {
      final me = UserStore.memory()..setStatus('a', CollectStatus.owned);
      expect(me.boughtDay('a'), '2026-12-20');
      fixedNow = DateTime(2027, 1, 5);
      me
        ..setPurchasePrice('a', 1000)
        ..setDetails('a', note: '선물')
        ..setQuantity('a', 2);
      expect(me.boughtDay('a'), '2026-12-20');
      me.setBoughtDay('a', '2026-11-03');
      expect(me.boughtDay('a'), '2026-11-03');
      me.setBoughtDay('a', '2026-02-30'); // 없는 날
      expect(me.boughtDay('a'), '2026-11-03');
    });

    test('구매일을 적기 전에 넣은 상품: 기록을 바꾼 날로 보이고, 고치기 전에 그날로 굳는다', () {
      const entry = {'status': 'owned', 'updated_at': '2026-03-04T12:00:00.000Z'};
      expect(boughtDayOf(null, entry), '2026-03-04');
      expect(boughtDayOf('2026-01-02', entry), '2026-01-02');
      expect(boughtDayOf(null, null), '');
    });

    test('뺐다가 다시 넣기: 되돌리기 · 휴지통은 앞의 날, 넣은 날 바로 뺀 것(잘못 누름)은 새 날', () {
      final me = UserStore.memory()
        ..setStatus('a', CollectStatus.owned)
        ..setBoughtDay('a', '2026-05-01')
        ..setStatus('a', CollectStatus.none)
        ..setStatus('a', CollectStatus.owned);
      expect(me.boughtDay('a'), '2026-05-01');
      me
        ..setBoughtDay('a', dayOfNow())
        ..setStatus('a', CollectStatus.none);
      fixedNow = DateTime(2027, 1, 9);
      me.setStatus('a', CollectStatus.owned);
      expect(me.boughtDay('a'), '2027-01-09');
    });

    test('합쳐진 상품: 구매일 · 연결한 바코드도 남은 id 로', () {
      final me = UserStore.memory()
        ..setStatus('old', CollectStatus.owned)
        ..setBoughtDay('old', '2026-05-01')
        ..linkBarcode('4900000000000', 'old')
        ..applyAliases({'old': 'new'});
      expect(me.boughtDay('new'), '2026-05-01');
      expect(me.barcodes['4900000000000'], 'new');
    });

    test('예약 도착 → 구매함 = 도착을 누른 날', () {
      final me = UserStore.memory()
        ..setStatus('a', CollectStatus.wanted)
        ..putPreorder('a', const Preorder(price: 5000))
        ..preorderArrived('a', toOwned: true);
      expect(me.boughtDay('a'), '2026-12-20');
    });
  });

  test('월별 지출: 구매일의 달 · 수량 · 정가 어림, 막대 달은 첫 구매부터 이번 달까지 빈 달도', () {
    final items = <String, Map<String, Object?>>{
      'a': {'status': 'owned', 'purchase_price': 10000, 'quantity': 2},
      'b': {'status': 'owned'},
      'c': {'status': 'wanted', 'purchase_price': 99999},
    };
    final day = {'a': '2026-10-31', 'b': '2026-12-01', 'c': '2026-12-01'};
    expect(spendByMonth(items, (id) => day[id]!, (id) => 3000), {'2026-10': 20000, '2026-12': 3000});
    expect(spendMonths(['2026-04', '2026-12'], today).first, '2026-04');
    expect(spendMonths(['2026-04', '2026-12'], today), hasLength(9));
    expect(spendMonths(const [], today), hasLength(6));
    expect(spendMonths(const ['2001-01'], today), hasLength(24));
  });

  test('컬렉션 정렬: 산 날 · 구매가 · 도착 · 발매일, 값 없는 것은 늘 뒤', () {
    final me = UserStore.memory();
    for (final id in ['a', 'b', 'c']) {
      me.setStatus(id, CollectStatus.owned);
    }
    me
      ..setBoughtDay('a', '2026-01-01')
      ..setBoughtDay('b', '2026-03-01')
      ..setBoughtDay('c', '2026-02-01')
      ..putPreorder('c', const Preorder(arrival: '2026-12'))
      ..putPreorder('a', const Preorder(arrival: '2027-02'));
    final kits = [kit('a', date: '2026-05'), kit('b'), kit('c', date: '2025-12')];
    final paid = {'a': 500, 'c': 900};
    List<String> by(CollectionSort s) => [for (final k in sortCollection(kits, s, me, paid: (k) => paid[k.id])) k.id];
    expect(by(CollectionSort.newest), ['a', 'b', 'c']);
    expect(by(CollectionSort.bought), ['b', 'c', 'a']);
    expect(by(CollectionSort.paidHigh), ['c', 'a', 'b']);
    expect(by(CollectionSort.paidLow), ['a', 'c', 'b']);
    expect(by(CollectionSort.arrival), ['c', 'a', 'b']);
    expect(by(CollectionSort.release), ['c', 'a', 'b']);
  });

  testWidgets('상세 › 내 기록: 네 칸을 적으면 줄에 보이고 되돌리기로 돌아간다', (tester) async {
    final store = UserStore.memory()..setStatus('gu06', CollectStatus.owned);
    final kits = await fakeLoaders.kits(const ['gundam']);
    await _show(
      tester,
      KitDetailScreen(
        kit: kits.firstWhere((k) => k.id == 'gu06'),
        loaders: Loaders(kits: fakeLoaders.kits, kitsByIds: fakeLoaders.kitsByIds),
      ),
      store,
    );
    // 내 기록 · 예약 · 내 사진은 상세의 「내 것」 칸 안 (2026-12-28 대개편 §14)
    await tester.tap(find.byKey(const ValueKey('detail-mine')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('chip-paid')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('paid-field')), '23,000');
    await tester.enterText(find.byKey(const Key('record-storage')), '책장 2단');
    await tester.enterText(find.byKey(const Key('record-note')), '생일 선물');
    await tester.tap(find.byKey(const Key('paid-save')));
    await _settle(tester);
    expect(store.entry('gu06')?['purchase_price'], 23000);
    expect(store.storagePlaces, ['책장 2단']);
    final row = find.byKey(const ValueKey('paid-row'));
    for (final t in ['23,000원', '2026.12.20 구매', '책장 2단', '생일 선물']) {
      expect(
        find.descendant(of: row, matching: find.text(t)),
        findsOneWidget,
        reason: t,
      );
    }
    await tester.tap(find.text('실행 취소'));
    await _settle(tester);
    expect(row, findsNothing);
    expect(store.entry('gu06')?.containsKey('storage'), isFalse);
  });

  testWidgets('월별 지출: 이번 달이 먼저, 막대를 누르면 그 달의 상품', (tester) async {
    final store = UserStore.memory()
      ..setStatus('x', CollectStatus.owned)
      ..setPurchasePrice('x', 12000)
      ..setStatus('y', CollectStatus.owned)
      ..setPurchasePrice('y', 30000)
      ..setBoughtDay('y', '2026-10-02');
    final kits = [kit('x', name: '이번 달 상품'), kit('y', name: '시월 상품')];
    for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 800)]) {
      await _show(
        tester,
        SpendScreen(
          key: ValueKey(size),
          loaders: Loaders(kitsByIds: (_) async => kits),
        ),
        store,
        size: size,
      );
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.text('이번 달 상품'), findsOneWidget);
      expect(find.text('시월 상품'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('spend-2026-10')));
      await _settle(tester);
      expect(find.text('시월 상품'), findsOneWidget);
      expect((tester.widget(find.byKey(const ValueKey('spend-month'))) as Text).data, '30,000원');
    }
  });

  testWidgets('컬렉션 정렬 단추: 고르면 기억 · 편집 중에는 그 자리가 휴지통', (tester) async {
    final store = UserStore.memory();
    await _show(
      tester,
      Scaffold(
        body: CollectionScreen(
          myChannels: const ['gundam'],
          onMyChannelsChanged: (_) {},
          onGoSearch: () {},
          loaders: fakeLoaders,
        ),
      ),
      store,
    );
    expect(find.byTooltip('휴지통'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('collection-sort')));
    await _settle(tester);
    await tester.tap(find.text('발매일순'));
    await _settle(tester);
    expect(store.collectionSort, {'liked': 'release'});
    await tester.tap(find.byTooltip('편집'));
    await _settle(tester);
    expect(find.byTooltip('휴지통'), findsOneWidget);
    expect(find.byKey(const ValueKey('collection-sort')), findsNothing);
  });

  testWidgets('모르는 바코드 → 상품을 골라 연결 → 다음에는 바로 상세 · 연결 해제', (tester) async {
    final hit = kit('hg-1', name: 'HG 테스트 건담');
    final loaders = Loaders(
      kits: (_) async => [hit, kit('hg-2', name: 'HG 다른 것')],
      kitsByJan: (_) async => const [],
      kitsByIds: (ids) async => [if (ids.contains('hg-1')) hit],
    );
    final store = UserStore.memory()..setStatus('hg-1', CollectStatus.wanted);
    Future<void> scan() async {
      late ValueChanged<String> read;
      await _show(
        tester,
        BarcodeScanScreen(
          key: UniqueKey(),
          loaders: loaders,
          onGoSearch: () {},
          preview: (_, onCode) {
            read = onCode;
            return const ColoredBox(color: Colors.black);
          },
        ),
        store,
      );
      read('4900000000000');
      await _settle(tester);
    }

    await scan();
    await tester.tap(find.byTooltip('상품 연결'));
    await _settle(tester);
    expect(find.text('HG 다른 것'), findsNothing, reason: '처음에는 내 상품만');
    await tester.tap(find.byKey(const ValueKey('pick-hg-1')));
    await _settle(tester);
    expect(store.barcodes, {'4900000000000': 'hg-1'});
    expect(find.byType(KitDetailScreen), findsOneWidget);

    store.setStatus('hg-1', CollectStatus.none); // 겹침 안내 없이
    await tester.pumpWidget(const SizedBox());
    await scan();
    expect(find.byType(KitDetailScreen), findsOneWidget);
    await tester.tap(find.text('연결 해제'));
    await _settle(tester);
    expect(store.barcodes, isEmpty);
  });

  testWidgets('중국어 · 360 dp: 내 기록 시트가 넘치지 않는다', (tester) async {
    L10n.debugSet(AppLang.zh);
    addTearDown(() => L10n.debugSet(AppLang.ko));
    final kits = await fakeLoaders.kits(const ['gundam']);
    await _show(
      tester,
      KitDetailScreen(
        kit: kits.firstWhere((k) => k.id == 'gu06'),
        loaders: Loaders(kits: fakeLoaders.kits, kitsByIds: fakeLoaders.kitsByIds),
      ),
      UserStore.memory()..setStatus('gu06', CollectStatus.owned),
      size: const Size(360, 640),
    );
    // 내 기록 · 예약 · 내 사진은 상세의 「내 것」 칸 안 (2026-12-28 대개편 §14)
    await tester.tap(find.byKey(const ValueKey('detail-mine')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('chip-paid')));
    await _settle(tester);
    expect(find.text('存放位置'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// 실제 시계의 오늘 (지운 때는 실제 시각으로 적힌다)
String dayOfNow() {
  final d = DateTime.now();
  return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
}
