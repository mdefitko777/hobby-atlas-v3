// 설정 › 서버에 있는 기록(K-6): FutureBuilder 4상태 — 로딩 · 오류(+다시 시도) · 빈 · 데이터.
// 그리고 다크패턴 예시(K-5b)는 처음에는 안 보이고, 켜면 나쁜 예 · 정직한 예가 같이 보이며 아무것도 저장하지 않는다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/purchase_repository.dart';
import 'package:hobby_atlas/screens/k_server_records.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: buildGpTheme(), home: home));
}

void main() {
  testWidgets('로딩 → 데이터: 서버 줄이 늦게 바꾼 것부터', (tester) async {
    final done = Completer<List<PurchaseRecord>>();
    await _pump(tester, ServerRecordsScreen(load: () => done.future));
    expect(find.byKey(const Key('server-loading')), findsOneWidget);
    done.complete(const [
      PurchaseRecord(
        kitId: 'a',
        purchasePrice: 22000,
        storage: '책장 2칸',
        boughtAt: '2026-12-20',
        updatedAt: '2026-12-20T01:00:00Z',
      ),
      PurchaseRecord(kitId: 'b', updatedAt: '2026-12-21T01:00:00Z'),
    ]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('server-list')), findsOneWidget);
    final ys = [
      for (final id in ['b', 'a']) tester.getTopLeft(find.byKey(ValueKey('server-$id'))).dy,
    ];
    expect(ys[0] < ys[1], isTrue);
    expect(find.text('2026.12.20 · 책장 2칸'), findsOneWidget);
  });

  testWidgets('오류 → 다시 시도하면 다시 받는다 · 빈 목록', (tester) async {
    var calls = 0;
    Future<List<PurchaseRecord>> load() async {
      calls++;
      if (calls == 1) throw const PurchaseServerException(500);
      return const [];
    }

    await _pump(tester, ServerRecordsScreen(load: load));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('server-error')), findsOneWidget);
    expect(find.text('서버가 500로 답했어요'), findsOneWidget);
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byKey(const Key('server-empty')), findsOneWidget);
  });

  testWidgets('다크패턴 예시: 나쁜 예는 미리 체크, 정직한 예는 비어 있음', (tester) async {
    expect(darkPatternDemoOn.value, isFalse); // 처음에는 꺼짐
    await _pump(tester, const Scaffold(body: SingleChildScrollView(child: DarkPatternDemo())));
    Checkbox box(String key) =>
        tester.widget<Checkbox>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Checkbox)).first);
    expect(box('dark-pattern-bad').value, isTrue);
    expect(box('dark-pattern-honest').value, isFalse);
    expect(find.text('다크패턴 예시 · 미리 체크된 선택'), findsOneWidget);
    expect(find.text('정직한 버전'), findsOneWidget);
  });
}
