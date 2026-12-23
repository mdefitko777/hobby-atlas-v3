// 설정 › 탭 자리 (넓은 화면 탭을 아래 · 왼쪽 · 오른쪽에) — 그림을 누르면 바뀐다
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/screens/k_settings_screen.dart';
import 'package:hobby_atlas/tab_side.dart';

void main() {
  testWidgets('탭 자리 그림을 누르면 그쪽으로', (tester) async {
    TabPlace.debugSet(TabSide.bottom);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: TabSidePicker())));
    await tester.tap(find.byKey(const ValueKey('settings-tab-side-left')));
    await tester.pump();
    expect(TabPlace.side, TabSide.left);
    await tester.tap(find.byKey(const ValueKey('settings-tab-side-right')));
    await tester.pump();
    expect(TabPlace.side, TabSide.right);
    await tester.tap(find.byKey(const ValueKey('settings-tab-side-bottomFull')));
    await tester.pump();
    expect(TabPlace.side, TabSide.bottomFull);
    await tester.tap(find.byKey(const ValueKey('settings-tab-side-bottomRight')));
    await tester.pump();
    expect(TabPlace.side, TabSide.bottomRight);
    TabPlace.debugSet(TabSide.bottom);
  });

  testWidgets('좁은 칸에서는 그림이 제목 아래 줄로 (넘침 없이)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(width: 300, child: TabSidePicker())),
      ),
    );
    expect(tester.takeException(), isNull);
    final title = tester.getTopLeft(find.text('탭 자리'));
    final pick = tester.getTopLeft(find.byKey(const ValueKey('settings-tab-side-left')));
    expect(pick.dy, greaterThan(title.dy + 10));
  });
}
