// V-6 상품 공유 카드 — 사진 칸 수 · 이름 · 정가 · 발매일 · QR (2026-12-15)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/vendor/qr/qr.dart';
import 'package:hobby_atlas/widgets.dart';
import 'package:hobby_atlas/widgets/qr_mark.dart';

void main() {
  test('사진 수 → 보일 장 수 · 한 줄 칸 수 (모두 같은 크기)', () {
    expect(KitShareCard.grid(0), (0, 1));
    expect(KitShareCard.grid(1), (1, 1));
    expect(KitShareCard.grid(2), (2, 2));
    expect(KitShareCard.grid(3), (3, 3));
    expect(KitShareCard.grid(5), (4, 2));
    expect(KitShareCard.grid(9), (6, 3));
  });

  test('QR: 상품 링크가 들어가고 크기가 정해진다', () {
    const link = 'https://mdefitko777.github.io/Gunpula/app/open.html?kit=tamashii-16258';
    final img = QrImage(QrCode(payload: QrPayload.fromString(link)));
    expect(img.moduleCount, greaterThanOrEqualTo(21));
    // 왼쪽 위 찾기 무늬(7 × 7 테두리)
    expect(img.isDark(0, 0), isTrue);
    expect(img.isDark(0, 6), isTrue);
    expect(img.isDark(1, 1), isFalse);
  });

  testWidgets('카드: 이름 · 정가 · 발매일 · 6칸 · QR, 넘침 없음', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: KitShareCard(
              image: '',
              gallery: ['a', 'b', 'c', 'd', 'e', 'f', 'g'],
              name: '건담큐리오스',
              subName: 'ガンダムキュリオス',
              date: '2027.06',
              price: '¥38,500',
              pbRange: 'PB 예약 2026.12.01 – 2026.12.20',
              handle: 'me',
              link: 'https://mdefitko777.github.io/Gunpula/app/open.html?kit=x',
            ),
          ),
        ),
      ),
    );
    expect(find.text('건담큐리오스'), findsOneWidget);
    expect(find.text('¥38,500'), findsOneWidget);
    expect(find.text('2027.06'), findsOneWidget);
    expect(find.text('@me'), findsOneWidget);
    expect(find.byType(QrMark), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
