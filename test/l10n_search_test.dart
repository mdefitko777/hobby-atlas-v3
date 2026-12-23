// 중국어 화면 — 묶음 "search" (아래 탭 · 카메라 시트 · 채널 관리 · 홈 · 검색 도움말)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/l10n/l10n.dart';
import 'package:hobby_atlas/screens/a_home_screen.dart' show currentMonthTitle, homeSteps;
import 'package:hobby_atlas/screens/b_search_screen.dart' show searchTour;
import 'package:hobby_atlas/screens/c_channel_screen.dart';
import 'package:hobby_atlas/screens/s_app_shell.dart' show AddSheet;
import 'package:hobby_atlas/theme.dart';

void main() {
  setUp(() => L10n.debugSet(AppLang.zh));
  tearDown(() => L10n.debugSet(AppLang.ko));

  testWidgets('카메라 시트가 중국어로 나온다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        home: Scaffold(body: AddSheet(onPick: (_) {})),
      ),
    );
    // 이름은 명사: 카메라 · 바코드 · 앨범 (docs/terms.md 「찾기 · 화면」, 2026-12-23)
    expect(find.text('相机'), findsOneWidget);
    expect(find.text('条形码'), findsOneWidget);
    expect(find.text('相册'), findsOneWidget);
    expect(find.textContaining(RegExp(r'[가-힣]')), findsNothing);
  });

  testWidgets('채널 관리 — 묶음 이름과 채널 이름이 중국어', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        home: ChannelManagerScreen(initial: const ['gundam'], onChanged: (_) {}),
      ),
    );
    expect(find.text('我的频道'), findsOneWidget);
    expect(find.text('更多频道'), findsOneWidget);
    expect(find.text('高达'), findsOneWidget);
    expect(find.text('宝可梦'), findsOneWidget);
  });

  test('홈 · 검색 도움말과 이번 달 줄 제목이 언어를 따라간다', () {
    expect(homeSteps.map((s) => s.text), contains('在查看全部里可以切换网格和列表。'));
    expect(searchTour.steps.map((s) => s.text), contains('可以把同一机体的商品收在一行里看。'));
    expect(currentMonthTitle, endsWith('月发售'));
    L10n.debugSet(AppLang.ko);
    expect(searchTour.steps.map((s) => s.text), contains('같은 기체의 상품을 한 줄로 모아 볼 수 있어요.'));
    expect(currentMonthTitle, endsWith('월 발매'));
  });
}
