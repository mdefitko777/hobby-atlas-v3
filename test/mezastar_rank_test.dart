// 메자스타 순위 — 룰렛 칸 고르기 · 한 방 · 방어(n번) · 목표 · 뽑기 추천 계산과, 화면 네 탭(폰 · 넓은 화면)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/logic/mezastar_battle.dart';
import 'package:hobby_atlas/logic/mezastar_rank.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart' show CollectStatus;
import 'package:hobby_atlas/screens/r_rank_parts.dart';
import 'package:hobby_atlas/screens/r_heart_screen.dart';
import 'package:hobby_atlas/screens/r_rank_screen.dart';
import 'package:hobby_atlas/screens/r_mezastar_screen.dart' show TagFilter;
import 'package:hobby_atlas/screens/r_mezastar_tools.dart' show MzData, fighterOf, loadMzData;
import 'package:hobby_atlas/screens/r_tag_facts.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart' show SplitView;

MzFighter _f(
  String id,
  List<String> types, {
  int hp = 200,
  int atk = 100,
  int def = 100,
  String move = 'Normal',
  MzGimmick gimmick = MzGimmick.none,
  List<int> wheel = const [],
  int grade = 5,
}) => MzFighter(
  id: id,
  types: types,
  hp: hp,
  atk: atk,
  def: def,
  spa: atk,
  spd: def,
  spe: 100,
  energy: 100,
  grade: grade,
  gimmick: gimmick,
  wheel: wheel,
  moves: [
    MzMove(name: '$id-move', type: move, category: 'Physical'),
    if (gimmick != MzGimmick.none) MzMove(name: '$id-g', type: move, category: 'Physical', gimmick: true),
  ],
);

/// 한국판에 탄 둘 (1탄 셋 · 3탄 둘) — fixtures 에 배틀 수치를 붙이고 3탄에 한국 발매를 넣는다
Object? _data() {
  final raw = jsonDecode(File('test/fixtures/mezastar-intl.sample.json').readAsStringSync()) as Map<String, Object?>;
  Map<String, Object?> b(int hp, int atk, int def, String name, String type, String ko) => {
    'stats': {'hp': hp, 'atk': atk, 'def': def, 'spa': atk, 'spd': def, 'spe': 100, 'energy': 100},
    'move': {'name': name, 'type': type, 'category': 'Special', 'ar': 100, 'ko': ko},
  };
  final battle = {
    'mz-intl:1-1-001': {
      ...b(100, 190, 110, 'Psystrike', 'Psychic', '사이코브레이크'),
      'gimmick': 'Mega Evolution',
      'wheel': [10, 20, 35],
    },
    'mz-intl:1-1-002': b(170, 120, 120, 'Psychic', 'Psychic', '사이코키네시스'),
    'mz-intl:1-1-003': b(190, 170, 130, 'Behemoth Blade', 'Steel', '거대한 칼'),
    'mz-intl:1-3-001': b(300, 110, 160, 'Aeroblast', 'Flying', '에어로블라스트'),
    'mz-intl:1-3-002': b(120, 150, 110, 'Sacred Fire', 'Fire', '성스러운 불꽃'),
  };
  for (final t in (raw['tags']! as List).cast<Map<String, Object?>>()) {
    t.addAll(battle[t['id']] ?? const {});
    t.remove('dex');
    for (final p in (t['printings']! as List).cast<Map<String, Object?>>()) {
      p.removeWhere((k, _) => k.startsWith('img')); // 인터넷 그림 없이
      if ('${t['id']}'.contains(':1-3-') && p['region'] == 'TC') {
        p['region'] = 'KR';
        p['id'] = '${t['id']}@KR';
      }
    }
  }
  for (final s in (raw['sets']! as List).cast<Map<String, Object?>>()) {
    for (final r in (s['releases'] as List? ?? const []).cast<Map<String, Object?>>()) {
      r.removeWhere((k, _) => k.startsWith('checklist'));
      if (s['id'] == 'mz-intl:stardust-3' && r['region'] == 'TC') r['region'] = 'KR';
    }
  }
  return raw;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _pump(
  WidgetTester tester,
  UserStore store, {
  Size size = const Size(390, 1500),
  Widget home = const RankScreen(),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(
        store: store,
        child: PaneHost(child: child!),
      ),
      home: home,
    ),
  );
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await _settle(tester);
}

Finder _k(String key) => find.byKey(ValueKey(key));

MzData? _lastData;

void main() {
  group('순위 계산', () {
    test('룰렛: 고른 칸이 없으면 그보다 작은 칸 중 가장 큰 것', () {
      const wheel = [10, 20, 35];
      expect(rollOn(wheel, 35, mid: 20), 35);
      expect(rollOn(wheel, 50, mid: 20), 35);
      expect(rollOn(wheel, 25, mid: 20), 20);
      expect(rollOn(wheel, 5, mid: 20), 10);
      expect(rollOn(wheel, mzRollMin, mid: 20), 10);
      expect(rollOn(wheel, mzRollMax, mid: 20), 35);
    });

    test('한 방: 끈 기믹은 안 쓰고 · Z기술은 룰렛을 안 돌린다', () {
      final z = _f('z', ['Fire'], move: 'Fire', gimmick: MzGimmick.zMove, wheel: const [10, 20]);
      final d = _f('d', ['Grass']);
      final on = bestBlow(z, d, roll: mzRollMax), off = bestBlow(z, d, roll: mzRollMax, on: const {});
      expect(on.gimmick, MzGimmick.zMove);
      expect(on.strike.roulette, 0);
      expect(off.gimmick, MzGimmick.none);
      expect(off.strike.roulette, 20);
      expect(on.damage, greaterThan(off.damage));
    });

    test('태그 기술: 처음 한 번만 둘이 이어서 치고 룰렛이 없다, 그 뒤로는 주인공 기술만', () {
      const tag = MzFighter(
        id: 'tag',
        types: ['Electric'],
        hp: 125,
        atk: 79,
        def: 59,
        spa: 73,
        spd: 73,
        spe: 127,
        energy: 108,
        grade: 5,
        gimmick: MzGimmick.tag,
        wheel: [10, 20, 35],
        moves: [
          MzMove(name: 'Thunderbolt', type: 'Electric', category: 'Special', ar: 90),
          MzMove(name: 'Fusion Bolt', type: 'Electric', category: 'Physical', gimmick: true),
        ],
      );
      final d = _f('d', ['Water'], hp: 2000);
      final b = bestBlow(tag, d, roll: mzRollMax), off = bestBlow(tag, d, roll: mzRollMax, on: const {});
      expect(b.gimmick, MzGimmick.tag);
      expect(b.strike.roulette, 0);
      expect(b.strike.own, closeTo(20 * 73 / 100 * 0.9 * 1.2 * 1.6, 0.01));
      expect(b.strike.second!.damage, closeTo(20 * 79 / 100 * 1.2 * 1.6, 0.01));
      expect(b.damage, closeTo(b.strike.own + b.strike.second!.damage, 0.01));
      expect(off.strike.second, isNull);
      expect(b.damage, greaterThan(off.damage));

      // 판 계획: 1턴 태그 기술(서포트 +10 없음) → 쉬고 → 3턴은 보통 기술
      final p = simulate(
        [
          tag,
          _f('x', ['Normal']),
        ],
        MzSetup(foes: [d]),
        const [0, 1, 0],
        const {0: 0},
      );
      final first = p.turns[0].ours!, again = p.turns[2].ours!;
      expect((first.noWheel, first.bonus, first.second?.name), (true, 0, 'Fusion Bolt'));
      expect(first.damage.single, closeTo(b.damage, 0.5));
      expect((again.noWheel, again.bonus, again.second), (false, mzSupportBonus, null));
      // 계획을 짜면 태그 기술을 꼭 쓴다
      expect(bestForTeam([tag], MzSetup(foes: [d]))!.gimmickTurn, isNotEmpty);
    });

    test('태그 기술 데이터: 둘째 기술의 물리 · 특수와 위력을 채운다', () {
      final b = TagBattle.fromJson(const {
        'stats': {'hp': 1, 'atk': 1, 'def': 1, 'spa': 1, 'spd': 1, 'spe': 1, 'energy': 1},
        'gimmick': 'Tag Move',
        'move': {'name': 'Psychic', 'type': 'Psychic', 'category': 'Special', 'ar': 90},
        'move2': {'name': 'Psycho Cut', 'type': 'Psychic'},
      })!;
      expect(gimmickOf(b.gimmick), MzGimmick.tag);
      final m = b.moves.last;
      expect((m.gimmick, m.category, m.ar, m.arGuess), (true, 'Physical', 70, false));
    });

    test('방어: 3턴을 가장 잘 싸워도 많이 남는 상대부터 — 자기 자신은 빼고, 다이맥스는 한 판에 한 번', () {
      final pool = [
        _f('a', ['Fire'], move: 'Fire', atk: 180, gimmick: MzGimmick.dynamax),
        _f('b', ['Grass'], hp: 150),
        _f('c', ['Water'], hp: 400, def: 160),
        _f('e', ['Normal'], atk: 140, gimmick: MzGimmick.dynamax),
      ];
      final walls = wallRank(pool, pool);
      expect(walls.first.foe.id, 'c');
      for (final w in walls) {
        final p = w.now!;
        expect(p.team.map((f) => f.id), isNot(contains(w.foe.id)));
        expect(p.gimmickTurn.length, lessThanOrEqualTo(1));
        // 보이는 피해를 빼면 보이는 남은 HP
        if (p.winTurn == 0) expect(w.foe.hp - p.total, w.left);
      }
      for (var i = 1; i < walls.length; i++) {
        expect(walls[i].left, lessThanOrEqualTo(walls[i - 1].left));
      }
      // 내 태그로 볼 때는 같은 태그도 낸다
      expect(wallRank([pool[1]], [pool[1]], self: true).single.now, isNotNull);
      expect(wallRank([pool[1]], [pool[1]]).single.now, isNull);
    });

    test('목표 · 뽑기 추천: 하나 더하면 이기는 것 먼저, 이미 이기면 더 권하지 않는다', () {
      final own = [
        _f('weak', ['Normal'], atk: 60),
      ];
      final foe = _f('foe', ['Grass'], hp: 180, def: 130);
      final strong = _f('strong', ['Fire'], move: 'Fire', atk: 260, hp: 400);
      final meh = _f('meh', ['Water'], move: 'Water', atk: 90);
      final g = goalPlans([foe], own, [meh, strong]).single;
      expect(g.wins, isFalse);
      expect(g.left, greaterThan(0));
      expect(g.more.first.tag.id, 'strong');
      expect(g.more.first.wins, isTrue);
      final pulls = pullRank([foe], own, [meh, strong]).where((p) => p.beats.isNotEmpty);
      expect(pulls.single.tag.id, 'strong');
      expect(pulls.single.beats.single.id, 'foe');
      // 그 태그를 가지면 이긴다 → 더 권하지 않고, 뽑기 추천에서도 빠진다
      expect(goalPlans([foe], [...own, strong], [meh]).single.more, isEmpty);
      expect(pullRank([foe], [...own, strong], [meh]), isEmpty);
    });

    test('뽑기 추천: 혼자서는 못 이겨도 남는 HP 를 크게 깎는 태그는 이기는 것 뒤에', () {
      final own = [
        _f('weak', ['Normal'], atk: 70),
      ];
      final foe = _f('foe', ['Grass'], hp: 420, def: 130), easy = _f('easy', ['Grass'], hp: 190, def: 130);
      final big = _f('big', ['Fire'], move: 'Fire', atk: 230);
      final win = _f('win', ['Fire'], move: 'Fire', atk: 400, hp: 900);
      final same = _f('same', ['Normal'], atk: 70);
      final rows = pullRank([foe, easy], own, [same, big, win]);
      expect(rows.first.tag.id, 'win');
      expect(rows.map((p) => p.tag.id), isNot(contains('same'))); // 조금만 낫거나 그대로면 안 나온다
      final cut = rows.firstWhere((p) => p.tag.id == 'big').cuts.firstWhere((c) => c.foe.id == 'foe');
      expect(cut.from, soloPlan(own, foe)!.topHp);
      expect(cut.to, plusPlan(own, foe, big)!.topHp);
      expect(cut.to, greaterThan(0));
      expect(cut.cut / cut.from, greaterThanOrEqualTo(mzBigCut));
      for (final (i, p) in rows.indexed) {
        if (i > 0 && p.beats.isNotEmpty) expect(rows[i - 1].beats, isNotEmpty);
      }
    });

    test('추천: 지금 잡을 수 있는 태그(✓)가 못 잡는 ★6 보다 먼저', () {
      final own = [
        _f('weak', ['Normal'], atk: 70),
      ];
      final foe = _f('foe', ['Grass'], hp: 900, def: 130);
      final six = _f('six', ['Fire'], move: 'Fire', atk: 220, hp: 900, grade: 6);
      final five = _f('five', ['Fire'], move: 'Fire', atk: 180, hp: 20);
      final more = goalPlans([foe], own, [six, five]).single.more;
      expect(more.map((x) => (x.tag.id, x.ready)), [('five', true), ('six', false)]);
      expect(more.first.plan.topHp, greaterThan(more.last.plan.topHp)); // 남는 HP 는 ★6 쪽이 적다
    });

    test('추천: 2장 가진 태그는 더할 때도 두 번 낸다', () {
      final own = [
        _f('two', ['Fire'], move: 'Fire', atk: 150),
      ];
      final foe = _f('foe', ['Grass'], hp: 900, def: 130);
      final c = _f('c', ['Fire'], move: 'Fire', atk: 200);
      const rules = MzRules(limit: MzLimit(copies: {'two': 2}, strict: true));
      final p = goalPlans([foe], own, [c], rules: rules).single.more.single.plan;
      expect(p.team.map((f) => f.id), ['c', 'two', 'two']);
    });

    test('목표의 조합 = 배틀 추천에서 그 상대를 고른 것', () {
      final own = [
        for (final (i, t) in ['Fire', 'Water', 'Ground', 'Fighting', 'Ice'].indexed)
          _f('o$i', [t], move: t, atk: 90 + i * 17, hp: 150 + i * 9),
      ];
      final foe = _f('foe', ['Electric'], hp: 320);
      final rank = soloPlans(own, foe);
      final battle = bestPlans(
        own,
        MzSetup(foes: [foe], foeOrder: const [0]),
        same: const MzLimit(strict: true),
      );
      expect(rank.map((p) => p.foughtKey), battle.map((p) => p.foughtKey));
      expect(goalPlans([foe], own, const []).single.now!.foughtKey, rank.first.foughtKey);
    });

    test('계산식: 공격 + 기믹 + 룰렛 + 서포트를 나눠 쓴다', () {
      final a = _f('a', ['Fire'], move: 'Fire', atk: 143, gimmick: MzGimmick.mega), d = _f('d', ['Grass'], def: 95);
      final s = strike(a.evolved, a.main, d, roulette: 30);
      expect(calcOf(s, bonus: 10), '20 × (143 + 20 + 20 + 10) ÷ 95 × 1.2 × 1.6');
      expect(calcOf(strike(a, a.main, d, roulette: 0)), '20 × 143 ÷ 95 × 1.2 × 1.6');
    });

    test('태그가 하나도 없어도 뽑기 추천이 나온다', () {
      final foe = _f('foe', ['Grass'], hp: 60);
      final hit = _f('hit', ['Fire'], move: 'Fire', atk: 260);
      expect(pullRank([foe], const [], [hit]).single.beats.single.id, 'foe');
      expect(goalPlans([foe], const [], const []).single.left, 60);
    });
  });

  group('순위 화면', () {
    setUp(() {
      rankInline = true;
      final raw = _data();
      TagAtlas.source = (file) async => file == mezastarIntlFile ? raw : null;
    });

    testWidgets('공격: 상대 · 룰렛 · 기믹을 고르면 순위가 바뀌고 다시 열어도 그대로', (tester) async {
      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-002@KR', true);
      await _pump(tester, store);
      expect(_k('rank-row-mz-intl:1-1-001'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing); // 포켓몬을 안 골랐다

      await _tap(tester, _k('rank-type-Grass'));
      await _tap(tester, _k('rank-type-Ice'));
      await _tap(tester, _k('rank-roll-20'));
      await _tap(tester, _k('rank-gim-mega'));
      expect(store.mzRank['types'], ['Grass', 'Ice']);
      expect(store.mzRank['roll'], 20);
      expect(store.mzRank['gims'], isNot(contains('mega')));

      // 1–3위 그림 줄에서 불꽃(칠색조)이 첫째
      RankPic top() => tester.widget<RankPic>(
        find
            .descendant(
              of: find.byWidgetPredicate((w) => '${w.key}'.contains('rank-row-')).first,
              matching: find.byType(RankPic),
            )
            .first,
      );
      expect(top().card.tagId, 'mz-intl:1-3-002');

      await _pump(tester, store);
      expect(top().card.tagId, 'mz-intl:1-3-002');

      // 줄 → 한 방 풀이 → 그림 → 도감 시트
      await _tap(tester, _k('rank-row-mz-intl:1-3-002'));
      expect(find.byKey(const Key('rank-strike')), findsOneWidget);
      await _tap(
        tester,
        find.descendant(of: find.byKey(const Key('rank-strike')), matching: find.byType(RankPic)).first,
      );
      expect(find.byKey(const ValueKey('tag-image')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('탄: 하나는 늘 남고, 끈 탄에만 있는 이름을 찾으면 그 탄을 켤 수 있다', (tester) async {
      final store = UserStore.memory();
      await _pump(tester, store);
      await _tap(tester, _k('rank-set-mz-intl:stardust-3'));
      expect(store.mzRank['off'], ['mz-intl:stardust-3']);
      expect(_k('rank-row-mz-intl:1-3-002'), findsNothing);
      await _tap(tester, _k('rank-set-mz-intl:stardust-1')); // 마지막 하나는 안 꺼진다
      expect(store.mzRank['off'], ['mz-intl:stardust-3']);

      await _tap(tester, find.byKey(const Key('rank-search-toggle')));
      await tester.enterText(find.byType(TextField), '칠색조');
      await _settle(tester);
      expect(_k('rank-row-mz-intl:1-3-002'), findsNothing);
      await _tap(tester, _k('rank-set-mz-intl:stardust-3').last);
      expect(_k('rank-row-mz-intl:1-3-002'), findsOneWidget);
      expect(store.mzRank['off'], isNull);
    });

    testWidgets('방어: 조합 · 남은 HP → 상세(추천 · 카운터) → 리본 = 내 태그', (tester) async {
      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-002@KR', true);
      await _pump(tester, store);
      await _tap(tester, _k('rank-tab-defense'));
      final first = tester.widget<RankPic>(find.byType(RankPic).first);
      expect(first.card.tagId, 'mz-intl:1-3-001'); // HP · 방어가 가장 높은 루기아
      expect(find.byType(TotalHit), findsNWidgets(5));

      await _tap(tester, _k('rank-wall-mz-intl:1-3-001'));
      expect(find.byKey(const Key('rank-foe-detail')), findsOneWidget);
      expect(_k('rank-plan-0'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('카운터'),
        200,
        scrollable: find
            .descendant(of: find.byKey(const Key('rank-foe-detail')), matching: find.byType(Scrollable))
            .first,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('rank-detail-mine')),
        -300,
        scrollable: find
            .descendant(of: find.byKey(const Key('rank-foe-detail')), matching: find.byType(Scrollable))
            .first,
      );
      await _settle(tester);
      await _tap(tester, find.byKey(const Key('rank-detail-mine')));
      expect(_k('rank-plan-0'), findsOneWidget);
      // 턴마다 계산식도 숨어 있다 — 빨간 숫자를 눌러야 나온다
      expect(find.textContaining(' ÷ '), findsNothing);
      await _tap(tester, find.descendant(of: _k('rank-plan-0'), matching: find.byType(RankHit)).first);
      expect(find.textContaining(' ÷ '), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await _settle(tester);
      // 총피해 = 계산식 말풍선만 (작은 글은 숨어 있다, 2027-01-02). 순서는 줄의 나머지를 눌러서
      final total = find.descendant(of: _k('rank-plan-0'), matching: find.byType(TotalHit));
      final calc = totalCalc(tester.widget<TotalHit>(total).plan);
      expect(find.text(calc), findsNothing);
      await _tap(tester, find.descendant(of: total, matching: find.byType(CalcTip)));
      expect(find.text(calc), findsOneWidget);
      expect(find.byKey(const Key('rank-order')), findsNothing);
      await tester.pump(const Duration(seconds: 8));
      await _settle(tester);
      expect(find.text(calc), findsNothing);
      final row = tester.getRect(_k('rank-plan-0'));
      await tester.tapAt(Offset(row.right - 24, tester.getCenter(total).dy));
      await _settle(tester);
      // 한 장뿐이면 잇달아 못 친다 → 1턴 · 3턴
      expect(find.byKey(const Key('rank-order')), findsOneWidget);
      expect(_k('rank-step-1'), findsOneWidget);
      expect(_k('rank-step-2'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('목표: 배틀 추천에서 거른 태그는 여기서도 빠진다', (tester) async {
      final store = UserStore.memory()
        ..setTagOwned('mz-intl:1-1-002@KR', true)
        ..setTagOwned('mz-intl:1-1-003@KR', true)
        ..setTagStatus('mz-intl:1-3-001@KR', CollectStatus.wanted);
      await _pump(tester, store, home: const HeartScreen());
      await _tap(tester, _k('heart-tab-goal')); // 2027-01-02 순위 → 하트 화면
      await _tap(
        tester,
        find.descendant(of: _k('rank-goal-row-mz-intl:1-3-001'), matching: find.byType(RankLeft)).first,
      ); // 가운데는 총피해 숫자
      Set<String> team() => {
        for (final w in tester.widgetList<RankPlanRow>(find.byType(RankPlanRow))) ...w.plan.team.map((f) => f.id),
      };
      expect(team(), {'mz-intl:1-1-002', 'mz-intl:1-1-003'});
      store.setMzBattle({'pool': (TagFilter()..types.add('Steel')).toJson()});
      await _settle(tester);
      expect(team(), {'mz-intl:1-1-003'});
    });

    testWidgets('한 방 풀이: 룰렛 칸 · 기술 상성 · 양쪽 약점', (tester) async {
      await _pump(tester, UserStore.memory()..setMzRank({'foe': 'mz-intl:1-3-001'}), size: const Size(390, 3000));
      await _tap(tester, find.byWidgetPredicate((w) => '${w.key}'.contains('rank-row-')).first);
      final sheet = find.byKey(const Key('rank-strike'));
      Finder inSheet(Type t) => find.descendant(of: sheet, matching: find.byType(t));
      expect(inSheet(TagWheels), findsOneWidget);
      expect(inSheet(MoveMatch), findsOneWidget);
      expect(inSheet(TypeMatch), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('목표: 좋아요한 태그가 모이고, 도감에서 구매함에 넣으면 바로 다시 계산', (tester) async {
      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-002@KR', true);
      await _pump(tester, store, home: const HeartScreen());
      await _tap(tester, _k('heart-tab-goal')); // 2027-01-02 순위 → 하트 화면
      expect(find.text('좋아요를 누른 태그가 여기에 모여요'), findsOneWidget);
      store.setTagStatus('mz-intl:1-3-001@KR', CollectStatus.wanted);
      await _settle(tester);
      expect(_k('rank-goal-row-mz-intl:1-3-001'), findsOneWidget);

      await _tap(
        tester,
        find.descendant(of: _k('rank-goal-row-mz-intl:1-3-001'), matching: find.byType(RankLeft)).first,
      ); // 가운데는 총피해 숫자
      double left() => tester.widget<RankPlanRow>(_k('rank-plan-0')).plan.topHp;
      final before = left();
      expect(_k('rank-more-mz-intl:1-1-003'), findsOneWidget);
      store.setTagOwned('mz-intl:1-1-003@KR', true);
      await _settle(tester);
      expect(left(), lessThan(before));
      expect(_k('rank-more-mz-intl:1-1-003'), findsNothing);
    });

    testWidgets('뽑기 추천: +n → 상대 목록 → 순서', (tester) async {
      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-002@KR', true);
      await _pump(tester, store, home: const HeartScreen());
      await _tap(tester, _k('heart-tab-pull')); // 2027-01-02 순위 → 하트 화면
      final row = find.byWidgetPredicate((w) => '${w.key}'.contains('rank-pull-row-'));
      expect(row, findsWidgets);
      await _tap(tester, row.first);
      final beat = find.byWidgetPredicate((w) => '${w.key}'.contains('rank-beat-'));
      expect(beat, findsWidgets);
      await _tap(tester, find.descendant(of: beat.first, matching: find.byType(RankLeft)));
      expect(find.byKey(const Key('rank-order')), findsOneWidget);
      expect(find.byType(RankDot), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('설정은 배틀 추천과 같은 것: 상대와 같은 태그 · 지금 못 구하는 태그', (tester) async {
      final store = UserStore.memory()
        ..setMzBattle({'mine': true, 'star': 5})
        ..setMzRank({'tab': 'defense'});
      await _pump(tester, store);
      RankPool pool() => tester.widgetList<RankPic>(find.byType(RankPic)).isEmpty
          ? throw StateError('줄 없음')
          : RankPool(_lastData!, _lastData!.krFighters, store);
      _lastData = await loadMzData();
      const lugia = 'mz-intl:1-3-001';
      Future<Set<String>> team() async => {
        for (final p in await pool().plans(fighterOf(_lastData!.byTag[lugia]!)!, all: true)) ...p.team.map((f) => f.id),
      };
      store.setMzBattle({'mine': true});
      expect(await team(), contains(lugia));

      await _tap(tester, find.byKey(const Key('rank-settings')));
      await _tap(tester, find.descendant(of: find.byKey(const Key('battle-self')), matching: find.text('숨김')));
      expect(store.mzBattle, {'mine': true, 'self': false}); // 배틀 추천의 다른 값은 그대로
      expect(await team(), isNot(contains(lugia)));

      store.setTagGone('mz-intl:1-3-002@KR', true);
      await _tap(tester, find.descendant(of: find.byKey(const Key('battle-gone')), matching: find.text('숨김')));
      expect(store.tagGoneHidden, isTrue);
      expect(await team(), isNot(contains('mz-intl:1-3-002')));
      expect(_k('rank-wall-mz-intl:1-3-002'), findsNothing);
      store.setTagOwned('mz-intl:1-3-002@KR', true); // 가진 태그는 늘 보인다
      await _settle(tester);
      expect(_k('rank-wall-mz-intl:1-3-002'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('내려 읽으면 고른 것이 한 줄로 붙고, 누르면 맨 위로', (tester) async {
      await _pump(tester, UserStore.memory(), size: const Size(390, 300));
      expect(find.byKey(const Key('rank-pinned')), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -620));
      await _settle(tester);
      expect(find.byKey(const Key('rank-pinned')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('rank-pinned')));
      expect(find.byKey(const Key('rank-pinned')), findsNothing);
    });

    testWidgets('넓은 화면: 공격은 고르기 | 순위, 방어는 목록 | 상세', (tester) async {
      await _pump(tester, UserStore.memory(), size: const Size(820, 900));
      expect(find.byType(SplitView), findsOneWidget);
      expect(tester.getCenter(_k('rank-type-Fire')).dx, lessThan(410));
      expect(tester.getCenter(_k('rank-row-mz-intl:1-1-001')).dx, greaterThan(369));
      await _tap(tester, _k('rank-tab-defense'));
      expect(find.byKey(const Key('rank-foe-detail')), findsOneWidget);
      await _tap(tester, _k('rank-wall-mz-intl:1-1-003'));
      expect(tester.widget<FoeDetail>(find.byType(FoeDetail)).card.tagId, 'mz-intl:1-1-003');
      expect(tester.takeException(), isNull);
    });
  });
}
