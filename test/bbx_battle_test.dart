// 베이 배틀 기록 · 통계 · 도구 줄 · 홈 화면 위젯 연결 (2026-12-23)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/api.dart';
import 'package:hobby_atlas/bbx/bbx.dart';
import 'package:hobby_atlas/data/bbx_builder_data.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/t_bbx_battle_screen.dart';
import 'package:hobby_atlas/screens/t_bbx_tools.dart';
import 'package:hobby_atlas/share/share_intake.dart';
import 'package:hobby_atlas/sync/device_state.dart';
import 'package:hobby_atlas/theme.dart';

const swordDran = 'BL-PRD-910381-00', r360 = 'RC-PRD-910381-00', bitF = 'BT-PRD-910381-00';

late BbxBuilderData data;

Map<String, Object?> _fixture() {
  final json = jsonDecode(File('test/fixtures/bbx-database.sample.json').readAsStringSync()) as Map<String, Object?>;
  for (final list in (json['parts']! as Map).values) {
    for (final p in list as List) {
      (p as Map)
        ..['image'] = ''
        ..['image_remote'] = ''
        ..['image_fallback'] = '';
    }
  }
  return json;
}

BbxBattle _b(String id, String combo, bool win, BbxFinish f, {int day = 1}) =>
    BbxBattle(id: id, at: DateTime.utc(2026, 12, day, 12), comboId: combo, win: win, finish: f);

Future<void> _pump(WidgetTester tester, UserStore store, Widget home) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(store: store, child: child!),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => data = BbxBuilderData.fromJson(_fixture()));

  test('점수: 스핀 1 · 오버 2 · 버스트 2 · 익스트림 3, 진 판은 0', () {
    expect([for (final f in BbxFinish.values) f.points], [1, 2, 2, 3]);
    expect(_b('a', 'c', true, BbxFinish.xtreme).myPoints, 3);
    expect(_b('a', 'c', false, BbxFinish.xtreme).myPoints, 0);
  });

  test('조합마다 합계: 승률 · 한 판 평균 점수 · 이긴 방법, 판 많은 조합부터', () {
    final t = bbxTally([
      _b('1', 'a', true, BbxFinish.xtreme),
      _b('2', 'a', true, BbxFinish.spin),
      _b('3', 'a', false, BbxFinish.burst),
      _b('4', 'a', true, BbxFinish.over),
      _b('5', 'b', false, BbxFinish.spin),
    ]);
    expect([for (final x in t) x.comboId], ['a', 'b']);
    final a = t.first;
    expect((a.games, a.wins, a.points), (4, 3, 6));
    expect(a.winRate, 0.75);
    expect(a.avgPoints, 1.5);
    expect(a.winsBy, {BbxFinish.xtreme: 1, BbxFinish.spin: 1, BbxFinish.over: 1});
    expect(t.last.winRate, 0);
  });

  test('저장 파일 local_state.bbx_battles 로 갔다 오기 · 새 판이 앞 · 지우기', () {
    final store = UserStore.memory()
      ..saveBbxBattle(_b('old', 'a', true, BbxFinish.spin, day: 1))
      ..saveBbxBattle(_b('new', 'a', false, BbxFinish.burst, day: 3))
      ..saveBbxBattle(_b('mid', 'a', true, BbxFinish.over, day: 2));
    expect([for (final b in store.bbxBattles) b.id], ['new', 'mid', 'old']);
    expect(store.bbxBattles.first.updatedAt, isNotEmpty);
    final file = jsonDecode(jsonEncode(store.toJson())) as Map<String, Object?>;
    final again = UserStore.memory()..debugLoadJson(file);
    expect(
      [for (final b in again.bbxBattles) (b.id, b.win, b.finish)],
      [('new', false, BbxFinish.burst), ('mid', true, BbxFinish.over), ('old', true, BbxFinish.spin)],
    );
    expect(again.deleteBbxBattle('mid')?.id, 'mid');
    expect(again.bbxBattles, hasLength(2));
    // 빈 기록은 파일에 적지 않는다 (저장 파일 모양 그대로)
    expect((UserStore.memory().toJson()['local_state']! as Map).containsKey('bbx_battles'), isFalse);
  });

  test('계정 기기 맞추기에 bbx_battles (판마다 늦은 쪽)', () {
    final s = builtInDeviceSections.where((s) => s.key == 'bbx_battles').single;
    expect(s.kind, DeviceSectionKind.records);
  });

  test('홈 화면 위젯 → {type: open, target} = SharedOpen', () {
    expect(
      sharedItemFrom({'type': 'open', 'target': 'bb-camera'}),
      isA<SharedOpen>().having((s) => s.target, 'target', 'bb-camera'),
    );
    expect(sharedItemFrom({'type': 'open', 'target': ''}), isNull);
  });

  testWidgets('배틀 기록: 조합 고르고 「이김 · 익스트림」 한 번 → 한 판 · 되돌리기', (tester) async {
    final store = UserStore.memory()
      ..saveBbxCombo(
        Combo(
          id: 'c1',
          arch: Arch.standard,
          parts: {Slot.blade: swordDran, Slot.ratchet: r360, Slot.bit: bitF},
          nickname: '내 드랜',
        ),
      )
      ..saveBbxCombo(Combo(id: 'c2', arch: Arch.standard, parts: {Slot.blade: swordDran}, nickname: '연습'));
    await _pump(tester, store, BbxBattleScreen(loaders: Loaders(bbxBuilder: () async => data)));
    await tester.tap(find.byKey(const ValueKey('bbx-battle-combo-c1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bbx-finish-win-xtreme')));
    await tester.pumpAndSettle();
    expect(store.bbxBattles.single.comboId, 'c1');
    expect(store.bbxBattles.single.win, isTrue);
    expect(store.bbxBattles.single.finish, BbxFinish.xtreme);
    expect(find.byKey(ValueKey('bbx-battle-${store.bbxBattles.single.id}')), findsOneWidget);

    await tester.tap(find.byKey(const Key('bbx-finish-lose-spin')));
    await tester.pumpAndSettle();
    expect(store.bbxBattles, hasLength(2));
    await tester.tap(find.text('실행 취소').last);
    await tester.pumpAndSettle();
    expect(store.bbxBattles, hasLength(1));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('통계: 조합마다 승률 % · 이긴 판/판', (tester) async {
    final store = UserStore.memory()
      ..saveBbxCombo(Combo(id: 'c1', arch: Arch.standard, parts: {Slot.blade: swordDran}, nickname: '내 드랜'))
      ..saveBbxBattle(_b('1', 'c1', true, BbxFinish.xtreme))
      ..saveBbxBattle(_b('2', 'c1', false, BbxFinish.spin));
    await _pump(tester, store, BbxStatsScreen(loaders: Loaders(bbxBuilder: () async => data)));
    expect(find.byKey(const ValueKey('bbx-tally-c1')), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1.5'), findsOneWidget);
    expect(find.text('한 판 평균'), findsOneWidget);
  });

  testWidgets('베이 도구 줄: 조합 · 저장 · 덱 · 배틀 기록 · 통계 · 카메라', (tester) async {
    await _pump(tester, UserStore.memory(), const Scaffold(body: BbxToolRow()));
    for (final k in ['combo', 'saved', 'deck', 'log', 'stats', 'camera']) {
      expect(find.byKey(Key('bbx-tool-$k')), findsOneWidget, reason: k);
    }
    expect(find.text('조합'), findsOneWidget);
    expect(find.text('카메라'), findsOneWidget);
  });
}
