// 입력 칸 검사 규칙 (lib/logic/form_rules.dart) + 상세의 내 구매가 시트가 틀린 값을 막는지
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/api.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/logic/form_rules.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/d_kit_detail_screen.dart';
import 'package:hobby_atlas/theme.dart';

import 'layout_test.dart' show db, fakeLoaders;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Kit _kit(String id) => Kit.fromJson((db['kits']! as List).firstWhere((k) => (k as Map)['id'] == id))!;

void main() {
  group('내 구매가 칸', () {
    test('빈 칸 · 0 · 쉼표 숫자 · 1,000만 원은 통과', () {
      for (final ok in ['', '  ', '0', '38000', '38,000', ' 12000 ', '10000000']) {
        expect(purchasePriceProblem(ok), isNull, reason: ok);
      }
      expect(parsePurchasePrice('38,000'), 38000);
      expect(parsePurchasePrice(''), isNull);
    });

    test('글자 · 소수 · 음수 · 1,000만 원 넘음은 막는다', () {
      expect(purchasePriceProblem('삼만'), PriceProblem.notNumber);
      expect(purchasePriceProblem('12.5'), PriceProblem.notNumber);
      expect(purchasePriceProblem('-500'), PriceProblem.negative);
      expect(purchasePriceProblem('10000001'), PriceProblem.tooBig);
      expect(purchasePriceProblem('380000000'), PriceProblem.tooBig);
    });
  });

  group('서버 주소 칸', () {
    test('http(s) + 주소 + 포트는 통과, 끝 / 는 뗀다', () {
      for (final ok in [
        'http://localhost:3000',
        'http://192.168.0.5:3000/',
        'https://example.test',
        'http://10.0.2.2:3000',
      ]) {
        expect(serverUrlProblem(ok), isNull, reason: ok);
      }
      expect(normalizeServerUrl(' http://localhost:3000/ '), 'http://localhost:3000');
    });

    test('빈 칸 · 다른 scheme · 주소 없음 · 포트 범위 · 경로는 막는다', () {
      expect(serverUrlProblem(''), ServerUrlProblem.empty);
      expect(serverUrlProblem('localhost:3000'), ServerUrlProblem.scheme);
      expect(serverUrlProblem('ftp://localhost'), ServerUrlProblem.scheme);
      expect(serverUrlProblem('http://'), ServerUrlProblem.host);
      expect(serverUrlProblem('http://localhost:70000'), ServerUrlProblem.port);
      expect(serverUrlProblem('http://localhost:3000/purchases'), ServerUrlProblem.path);
      expect(serverUrlProblem('http://localhost:3000?x=1'), ServerUrlProblem.path);
    });
  });

  testWidgets('상세 › 구매가: 틀린 값이면 까닭이 뜨고 저장하지 않는다, 맞는 값은 저장', (tester) async {
    fixedNow = DateTime(2026, 10, 25, 21);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = UserStore.memory()..setStatus('gu01', CollectStatus.owned);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (context, child) => MarksHost(
          store: store,
          child: PaneHost(child: child!),
        ),
        home: KitDetailScreen(
          kit: _kit('gu01'),
          loaders: Loaders(kits: fakeLoaders.kits, kitsByIds: fakeLoaders.kitsByIds),
        ),
      ),
    );
    await _settle(tester);

    final open = find.byKey(const ValueKey('chip-paid')).evaluate().isNotEmpty
        ? find.byKey(const ValueKey('chip-paid'))
        : find.byKey(const ValueKey('paid-row'));
    await tester.ensureVisible(open);
    await tester.tap(open);
    await _settle(tester);

    await tester.enterText(find.byKey(const Key('paid-field')), '-500');
    await tester.tap(find.byKey(const Key('paid-save')));
    await _settle(tester);
    expect(find.text('0원보다 작을 수 없어요'), findsOneWidget);
    expect(find.byKey(const Key('paid-field')), findsOneWidget, reason: '시트가 닫히지 않는다');
    expect(store.entry('gu01')?['purchase_price'], isNull);

    await tester.enterText(find.byKey(const Key('paid-field')), '99999999');
    await _settle(tester);
    expect(find.text('1,000만 원까지 적을 수 있어요'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('paid-field')), '38,000');
    await tester.tap(find.byKey(const Key('paid-save')));
    await _settle(tester);
    expect(find.byKey(const Key('paid-field')), findsNothing);
    expect(store.entry('gu01')?['purchase_price'], 38000);
  });
}
