// 반반 화면(폴드 펼침) 칸 규칙 — 방금 연 화면의 맞은편 칸에 열고, 뒤로는 두 칸을 걸친 연 순서를 거꾸로 하나씩.
// 2026-12-27 주인: 배틀 추천을 연 뒤 설정을 누르면 배틀 추천이 사라졌고, 뒤로 가면 다 닫혔다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/clock.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/a_home_screen.dart' show HomeScreen;
import 'package:hobby_atlas/screens/r_mezastar_tools.dart' show EdgeToolRow;
import 'package:hobby_atlas/screens/s_app_shell.dart';
import 'package:hobby_atlas/tab_side.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets/split_view.dart';

import 'layout_test.dart' show fakeLoaders;

const _wide = Size(1100, 800), _phone = Size(390, 844);

/// 칸 안에 연 화면: 이름 열쇠 + 더 열기 · 값 돌려주기 단추
class _Page extends StatelessWidget {
  const _Page(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: ValueKey('page-$name'),
    appBar: AppBar(),
    body: Column(
      children: [
        TextButton(
          key: ValueKey('open-from-$name'),
          onPressed: () => openPage<void>(context, _Page('$name+')),
          child: const SizedBox(width: 40, height: 20),
        ),
        TextButton(
          key: ValueKey('done-$name'),
          onPressed: () => Navigator.pop(context, 7),
          child: const SizedBox(width: 40, height: 20),
        ),
      ],
    ),
  );
}

/// 앱 화면 자리 (왼쪽 칸 밑): 열 단추들
class _Main extends StatelessWidget {
  const _Main({this.results});
  final List<int?>? results;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('main'),
    body: Column(
      children: [
        for (final n in ['a', 'b', 'c'])
          TextButton(
            key: ValueKey('open-$n'),
            onPressed: () async {
              final r = await openPage<int>(context, _Page(n));
              results?.add(r);
            },
            child: const SizedBox(width: 40, height: 20),
          ),
      ],
    ),
  );
}

/// 앱 셸처럼: 넓으면 왼쪽 칸(앱 화면 위) · 오른쪽 칸, 좁으면 앱 화면만.
/// 아래 줄 = 손잡이 판의 도구 줄 (두 칸 위에 떠 있는 판 자리, 판을 다시 여는 onReturned 까지 그대로)
class _Shell extends StatelessWidget {
  const _Shell({this.results});
  final List<int?>? results;

  @override
  Widget build(BuildContext context) {
    final main = _Main(results: results);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: isSplitWidth(context)
                ? SplitView(
                    left: LeftPaneView(child: main),
                    right: const DetailPaneView(),
                  )
                : main,
          ),
          EdgeToolRow(
            onReturned: () {},
            items: [
              (const ValueKey('tool-log'), Icons.edit_note_outlined, '배틀 기록', (_) => const _Page('log')),
              (const ValueKey('tool-rank'), Icons.leaderboard_outlined, '순위', (_) => const _Page('rank')),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _pump(WidgetTester tester, Size size, Widget home) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(
        store: UserStore.memory(),
        child: PaneHost(child: child!),
      ),
      home: home,
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await _settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await _settle(tester);
}

Finder _page(String name) => find.byKey(ValueKey('page-$name'));
Finder _inLeft(String name) => find.descendant(of: find.byType(LeftPaneView), matching: _page(name));
Finder _inRight(String name) => find.descendant(of: find.byType(DetailPaneView), matching: _page(name));
Finder get _emptyPane => find.byIcon(Icons.view_in_ar_outlined);

/// 앱 화면이 보이고 눌리나 (왼쪽 칸이 비었나)
void _mainShown(WidgetTester tester, bool shown) =>
    expect(leftPaneOpen(tester.element(find.byType(LeftPaneView))), !shown);

void main() {
  group('넓은 화면', () {
    testWidgets('처음은 오른쪽 · 다음은 방금 연 것의 맞은편(왼쪽, 앱 화면을 덮음) · 뒤로는 하나씩', (tester) async {
      await _pump(tester, _wide, const _Shell());
      expect(_emptyPane, findsOneWidget);

      await _tap(tester, 'open-a'); // 배틀 추천 자리
      expect(_inRight('a'), findsOneWidget);
      _mainShown(tester, true);

      await _tap(tester, 'open-b'); // 앱 화면에서 설정 → 배틀 추천은 그대로, 앱 화면 쪽 칸에
      expect(_inLeft('b'), findsOneWidget);
      expect(_inRight('a'), findsOneWidget);
      _mainShown(tester, false);

      await _back(tester); // 방금 연 설정만 닫힘 → 앱 화면이 다시
      expect(_page('b'), findsNothing);
      expect(_inRight('a'), findsOneWidget);
      _mainShown(tester, true);
      await _tap(tester, 'open-c'); // 앱 화면이 다시 눌린다 (배틀 추천이 마지막 → 왼쪽)
      expect(_inLeft('c'), findsOneWidget);
      await _back(tester);

      await _back(tester); // 배틀 추천 닫힘 → 빈 칸
      expect(_page('a'), findsNothing);
      expect(_emptyPane, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('칸 안에서 연 것도 맞은편 · 같은 칸이면 그 칸 안에 쌓기 · 뒤로는 연 순서 거꾸로', (tester) async {
      await _pump(tester, _wide, const _Shell());
      await _tap(tester, 'open-a'); // 오른쪽
      await _tap(tester, 'open-from-a'); // a 가 마지막 → 왼쪽
      expect(_inLeft('a+'), findsOneWidget);
      await _tap(tester, 'open-from-a+'); // a+ 가 마지막(왼쪽) → 오른쪽, a 위에
      expect(_inRight('a++'), findsOneWidget);
      expect(_inLeft('a+'), findsOneWidget);
      expect(_page('a'), findsNothing); // a 는 a++ 밑 (보이지 않음)

      await _back(tester);
      expect(_page('a++'), findsNothing);
      expect(_inRight('a'), findsOneWidget);
      expect(_inLeft('a+'), findsOneWidget);
      await _back(tester);
      expect(_page('a+'), findsNothing);
      _mainShown(tester, true);
      await _back(tester);
      expect(_emptyPane, findsOneWidget);
    });

    testWidgets('손잡이 판 도구: 배틀 기록이 마지막이면 순위는 맞은편 (판을 다시 열지 않고 칸에)', (tester) async {
      await _pump(tester, _wide, const _Shell());
      await _tap(tester, 'tool-log'); // 처음 → 오른쪽
      expect(_inRight('log'), findsOneWidget);
      await _tap(tester, 'tool-rank'); // 배틀 기록(오른쪽)이 마지막 → 왼쪽 (전에는 앱 전체를 덮는 쌓기였다)
      expect(_inLeft('rank'), findsOneWidget);
      expect(_inRight('log'), findsOneWidget);
      await _back(tester);
      await _back(tester);
      expect(_emptyPane, findsOneWidget);

      await _tap(tester, 'open-a'); // 오른쪽
      await _tap(tester, 'tool-log'); // a 의 맞은편 = 왼쪽
      await _tap(tester, 'tool-rank'); // 배틀 기록(왼쪽)이 마지막 → 오른쪽, a 위에
      expect(_inLeft('log'), findsOneWidget);
      expect(_inRight('rank'), findsOneWidget);
      await _back(tester);
      expect(_inRight('a'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppBar ‹ 는 그 화면만 · 값 돌려주기는 칸에서도', (tester) async {
      final results = <int?>[];
      await _pump(tester, _wide, _Shell(results: results));
      await _tap(tester, 'open-a'); // 오른쪽
      await _tap(tester, 'open-b'); // 왼쪽 (마지막)
      // 오른쪽 a 의 ‹ → a 만 닫힘, 왼쪽 b 는 그대로
      await tester.tap(find.descendant(of: find.byType(DetailPaneView), matching: find.byType(BackButton)));
      await _settle(tester);
      expect(_page('a'), findsNothing);
      expect(_inLeft('b'), findsOneWidget);
      expect(_emptyPane, findsOneWidget);
      await _tap(tester, 'done-b'); // Navigator.pop(context, 7)
      expect(results, [null, 7]);
      _mainShown(tester, true);
      // 다 닫혔으니 다음은 다시 오른쪽부터
      await _tap(tester, 'open-c');
      expect(_inRight('c'), findsOneWidget);
    });

    testWidgets('같은 것을 또 누르면 그대로 (칠해진 카드)', (tester) async {
      await _pump(tester, _wide, const _Shell());
      final ctx = tester.element(find.byKey(const ValueKey('main')));
      openPage<void>(ctx, const _Page('k1'), id: 'k1');
      await _settle(tester);
      expect(paneSelectedId(ctx), 'k1');
      openPage<void>(ctx, const _Page('k1'), id: 'k1');
      await _settle(tester);
      expect(_page('k1'), findsOneWidget);
      _mainShown(tester, true);
    });

    testWidgets('접으면 연 화면을 연 순서대로 폰 쌓기로 옮긴다', (tester) async {
      await _pump(tester, _wide, const _Shell());
      await _tap(tester, 'open-a'); // 오른쪽
      await _tap(tester, 'open-b'); // 왼쪽
      tester.view.physicalSize = _phone;
      await _settle(tester);
      expect(find.byType(DetailPaneView), findsNothing);
      expect(_page('b'), findsOneWidget); // 맨 위 = 마지막에 연 것
      await _back(tester);
      expect(_page('a'), findsOneWidget);
      await _back(tester);
      expect(find.byKey(const ValueKey('main')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('폰은 그대로 쌓기', (tester) async {
    final results = <int?>[];
    await _pump(tester, _phone, _Shell(results: results));
    expect(find.byType(DetailPaneView), findsNothing);
    await _tap(tester, 'tool-log'); // 손잡이 판 도구: 폰은 앱 전체 위에 쌓기
    expect(_page('log'), findsOneWidget);
    await _back(tester);
    expect(_page('log'), findsNothing);
    await _tap(tester, 'open-a');
    expect(_page('a'), findsOneWidget);
    await _tap(tester, 'done-a');
    expect(results, [7]);
  });

  group('앱 셸', () {
    setUp(() => fixedNow = DateTime(2026, 10, 25, 21));
    tearDown(() => TabPlace.debugSet(TabSide.bottom));

    for (final side in [TabSide.bottom, TabSide.left, TabSide.bottomFull]) {
      testWidgets('왼쪽 칸에 쌓인 화면 → 탭을 누르면 앱 화면 (${side.name})', (tester) async {
        TabPlace.debugSet(side);
        await _pump(tester, _wide, AppShell(loaders: fakeLoaders));
        final ctx = tester.element(find.byType(HomeScreen));
        openPage<void>(ctx, const _Page('a'));
        await _settle(tester);
        openPage<void>(ctx, const _Page('b'));
        await _settle(tester);
        expect(_inRight('a'), findsOneWidget);
        expect(_inLeft('b'), findsOneWidget);
        expect(tester.takeException(), isNull); // 아래 탭 바를 밑에 붙인 틀로 바꿔도 넘침 없음

        await tester.tap(find.byIcon(Icons.category_outlined).last);
        await _settle(tester);
        expect(_page('b'), findsNothing);
        expect(_inRight('a'), findsOneWidget); // 오른쪽은 그대로
        _mainShown(tester, true);
        await _back(tester);
        expect(_page('a'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  // 2027-01-02 주인: 폴드에서 반만 차지하는 도감 · 종류를 화면 전체로 (기기에 기억)
  for (final side in TabSide.values) {
    testWidgets('도감 · 종류 화면 전체 단추 (${side.name})', (tester) async {
      fixedNow = DateTime(2026, 10, 25, 21);
      TabPlace.debugSet(side);
      addTearDown(() {
        fixedNow = null;
        TabPlace.debugSet(TabSide.bottom);
      });
      await _pump(tester, _wide, AppShell(loaders: fakeLoaders));
      final store = Marks.read(tester.element(find.byType(HomeScreen))).store;
      final full = find.byKey(const ValueKey('pane-full')).hitTestable();
      final rail = side.rail ? 64.0 : 0.0;
      double left() => tester.getSize(find.byType(LeftPaneView)).width;
      await _settle(tester);
      expect(full, findsNothing); // 홈에는 없다
      for (final (icon, key) in [(Icons.menu_book_outlined, 'guide'), (Icons.category_outlined, 'type')]) {
        await tester.tap(find.byIcon(icon).last);
        await _settle(tester);
        expect(left(), lessThan(_wide.width * 0.6));
        await tester.tap(full);
        await _settle(tester);
        expect(store.paneFull, contains(key));
        expect(left(), greaterThan(_wide.width - rail - 30));
        expect(detailPaneKey.currentState, isNotNull); // 칸은 살아 있다
        // 연 화면은 오른쪽 반 위에, 닫으면 다시 전체
        detailPaneKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const _Page('over')));
        await _settle(tester);
        expect(find.byKey(const ValueKey('page-over')).hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(find.byKey(const ValueKey('page-over'))).dx, greaterThan(300));
        await tester.binding.handlePopRoute();
        await _settle(tester);
        expect(find.byKey(const ValueKey('page-over')), findsNothing);
        await tester.tap(full);
        await _settle(tester);
        expect(store.paneFull, isEmpty);
        expect(left(), lessThan(_wide.width * 0.6));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
