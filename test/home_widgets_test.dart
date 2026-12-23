// 홈 화면 위젯: 칸 나누기 (HomeWidgets.kt WidgetGrid 와 같은 셈) · 기능 고르기 화면 · 새 기능 화면
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/home_widgets.dart';
import 'package:hobby_atlas/screens/y_whats_new.dart';
import 'package:hobby_atlas/screens/y_widget_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('widgetGrid', () {
    // 홈 화면 한 칸 ≈ 80dp 너비 · 80dp 높이 (판 안쪽 여백 12 를 뺀 크기로 부른다)
    test('2×1 에 여섯 개 = 두 줄 세 칸 (작아도 다 보인다)', () => expect(widgetGrid(6, 160, 68), (2, 3)));
    test('3×1 · 4×1 에 여섯 개 = 한 줄', () {
      expect(widgetGrid(6, 250, 68), (1, 6));
      expect(widgetGrid(6, 340, 68), (1, 6));
    });
    test('2×1 에 네 개 = 한 줄', () => expect(widgetGrid(4, 160, 68), (1, 4)));
    test('2×2 에 여섯 개 = 두 줄 세 칸 · 네 개 = 두 줄 두 칸', () {
      expect(widgetGrid(6, 160, 160), (2, 3));
      expect(widgetGrid(4, 160, 160), (2, 2));
    });
    test('하나 · 열여섯 개', () {
      expect(widgetGrid(1, 340, 68), (1, 1));
      final (r, c) = widgetGrid(16, 160, 68);
      expect(r * c >= 16, isTrue);
    });
  });

  test('기본 = 그 묶음 전부, 도구 줄 순서', () {
    expect(widgetDefaults(WidgetGroup.bb), ['bb-combo', 'bb-saved', 'bb-deck', 'bb-log', 'bb-stats', 'bb-camera']);
    expect(widgetDefaults(WidgetGroup.cam), ['cam-camera', 'cam-barcode', 'cam-album', 'search']);
    expect(PlacedWidget.fromMap({'id': 3, 'group': 'mz', 'tools': <String>[]})!.tools, widgetDefaults(WidgetGroup.mz));
    expect(
      PlacedWidget.fromMap({
        'id': 3,
        'group': 'bb',
        'tools': ['nope', 'mz-qr'],
      })!.tools,
      ['mz-qr'],
    );
  });

  testWidgets('고르기: 누르면 빠지고 다시 누르면 맨 뒤에 붙는다 · 다른 묶음도 넣는다 · 저장하면 통로로 보낸다', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('hobbyatlas/widgets'), (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('hobbyatlas/widgets'),
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    WidgetEditScreen(target: PlacedWidget(7, WidgetGroup.bb, widgetDefaults(WidgetGroup.bb))),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('widget-tool-bb-saved'))); // 빼기
    await tester.scrollUntilVisible(find.byKey(const ValueKey('widget-tool-mz-battle')), 200);
    await tester.tap(find.byKey(const ValueKey('widget-tool-mz-battle'))); // 다른 묶음 넣기
    await tester.tap(find.byKey(const ValueKey('widget-tool-bb-saved'), skipOffstage: false)); // 다시 넣기 → 맨 뒤
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('widget-save')));
    await tester.pumpAndSettle();
    final set = calls.singleWhere((c) => c.method == 'set');
    expect((set.arguments as Map)['id'], 7);
    expect((set.arguments as Map)['tools'], [
      'bb-combo',
      'bb-deck',
      'bb-log',
      'bb-stats',
      'bb-camera',
      'mz-battle',
      'bb-saved',
    ]);
    expect(find.byType(WidgetEditScreen), findsNothing); // 앱 안에서 열었으면 닫힌다
  });

  testWidgets('새 기능 화면: 세 가지 · 위젯 단추', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WhatsNewScreen()));
    expect(find.text('홈 화면에서 바로 열어요'), findsOneWidget);
    expect(find.text('베이블레이드 X 도 조합 · 배틀 기록 · 통계'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('블레이드를 찍으면 조합이 이어져요'), 200);
    expect(find.text('블레이드를 찍으면 조합이 이어져요'), findsOneWidget);
  });
}
