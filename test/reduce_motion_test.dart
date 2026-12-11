// 휴대폰의 「애니메이션 제거」(MediaQuery.disableAnimations) — 켜져 있으면 화면 넘김 없이 바로 (lib/widgets/routes.dart)
import 'package:flutter/cupertino.dart' show CupertinoPageTransition;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

Future<void> _open(WidgetTester tester, {required bool reduce, required bool slide}) async {
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey((reduce, slide)), // 부를 때마다 새 앱 — 앞에서 연 화면이 남지 않게
      theme: buildGpTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            slide
                ? GpSlideRoute<void>(builder: (_) => const Text('next'))
                : MaterialPageRoute<void>(builder: (_) => const Text('next')),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump(); // 한 프레임만
  await tester.pump(const Duration(milliseconds: 16));
}

void main() {
  testWidgets('쌓기(GpSlideRoute): 보통은 밀려 들어오고, 애니메이션 제거면 넘김 없이', (tester) async {
    await _open(tester, reduce: false, slide: true);
    expect(find.byType(CupertinoPageTransition), findsWidgets);

    await _open(tester, reduce: true, slide: true);
    expect(find.text('next'), findsOneWidget);
    expect(find.ancestor(of: find.text('next'), matching: find.byType(CupertinoPageTransition)), findsNothing);
  });

  testWidgets('MaterialPageRoute(테마 넘김): 애니메이션 제거면 첫 프레임에 다 보인다', (tester) async {
    await _open(tester, reduce: true, slide: false);
    expect(find.text('next'), findsOneWidget);
    // 넘김 위젯(Fade · Slide · Scale) 없이 바로 그려졌는지 — 새 화면 위쪽에 넘김 위젯이 없다
    for (final t in [FadeTransition, SlideTransition, ScaleTransition]) {
      final above = find.ancestor(of: find.text('next'), matching: find.byType(t));
      final opacities = tester.widgetList(above).whereType<FadeTransition>().map((f) => f.opacity.value);
      expect(opacities.every((o) => o == 1), isTrue, reason: '$t');
    }
  });
}
