// 홈 화면 위젯: 칸 나누기 (HomeWidgets.kt WidgetGrid 와 같은 셈) · 기능 고르기 화면 · 새 기능 화면
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/blob_store.dart';
import 'package:hobby_atlas/data/mezastar_qr.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/home_widgets.dart';
import 'package:image/image.dart' as img;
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

  testWidgets('새 기능 화면: 포켓몬 도감 · 카드 · 한국 출시 알림 · 가로 세로', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WhatsNewScreen()));
    expect(find.text('포켓몬 1025마리를 도감에서 봐요'), findsOneWidget);
    for (final t in ['한국 · 일본 · 대만 · 미국 포켓몬 카드', '기다리던 메자스타 태그가 한국에 나오면 알려 줘요', '도감 목록을 가로 · 세로로 바꿔요']) {
      await tester.scrollUntilVisible(find.text(t), 200);
      expect(find.text(t), findsOneWidget);
    }
  });

  // 2026-12-26 주인: 위젯 QR 창에 트레이너 ID 와 서포트 티켓을 같이 (티켓은 이름 옆 ▾ 로 고른다)
  test('위젯 QR 창의 서포트 티켓: 내 사진이 있으면 그것, 없으면 공식 그림 · 그림을 못 받으면 다음에 다시', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const ch = MethodChannel('hobbyatlas/widgets');
    final sent = <Object?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      if (c.method == 'qrTickets') sent.add(c.arguments);
      return null;
    });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null),
    );
    final dir = Directory.systemTemp.createTempSync('ha_wq');
    addTearDown(() => dir.deleteSync(recursive: true));
    BlobStore.debugDirectory = dir;
    MzQrStore.instance.debugReset();
    final png = img.encodePng(img.Image(width: 20, height: 20));
    TagCard card(String id) => TagCard(
      id: id,
      tagId: id,
      game: TagGame.mezastar,
      region: 'KR',
      number: id,
      name: id,
      setIds: const ['mz-support:current'],
      image: 'https://x/$id.png',
    );
    final cards = [card('a'), card('b')];
    var online = false;
    Future<Uint8List?> bytesOf(String url) async => online || url.endsWith('a.png') ? png : null;
    await HomeWidgets.pushTickets(cards, bytesOf: bytesOf, findQr: (_) async => null);
    var tickets = ((sent.last! as Map)['tickets'] as List).cast<Map>();
    expect([for (final t in tickets) t['id']], ['a']);
    online = true;
    await HomeWidgets.pushTickets(cards, bytesOf: bytesOf, findQr: (_) async => null);
    tickets = ((sent.last! as Map)['tickets'] as List).cast<Map>();
    expect([for (final t in tickets) t['id']], ['a', 'b']);
    expect((sent.last! as Map)['account'], '내 트레이너 ID');
    final n = sent.length;
    await HomeWidgets.pushTickets(cards, bytesOf: bytesOf, findQr: (_) async => null);
    expect(sent.length, n); // 같으면 다시 보내지 않는다
  });
}
