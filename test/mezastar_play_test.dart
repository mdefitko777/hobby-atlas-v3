// 메자스타 도구 — 배틀 계산(피로 · 기절 · 기믹 한 번) · 배틀 기록 · 통계 · 입력 검사 · 저장 · QR 틀 · 화면 4개
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/blob_store.dart';
import 'package:hobby_atlas/data/mezastar_qr.dart';
import 'package:hobby_atlas/data/my_place.dart';
import 'package:hobby_atlas/data/mz_stores.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/logic/mezastar_battle.dart';
import 'package:hobby_atlas/logic/mezastar_play.dart';
import 'package:hobby_atlas/logic/mz_shops.dart';
import 'package:hobby_atlas/logic/photo_crop.dart' show fullCrop;
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/ml/mz_tag_vectors.dart';
import 'package:hobby_atlas/models.dart' show CollectStatus;
import 'package:hobby_atlas/screens/e_photo_crop_screen.dart' show PhotoCropScreen;
import 'package:hobby_atlas/screens/r_battle_arena.dart';
import 'package:hobby_atlas/screens/r_battle_parts.dart';
import 'package:hobby_atlas/screens/r_battle_screen.dart';
import 'package:hobby_atlas/screens/r_heart_screen.dart';
import 'package:hobby_atlas/screens/r_mezastar_screen.dart' show MissingTag, TagFilter, pokemonGen;
import 'package:hobby_atlas/screens/r_mezastar_screen.dart' show MissingTag, TagStats;
import 'package:hobby_atlas/screens/r_mezastar_tools.dart';
import 'package:hobby_atlas/screens/r_play_log_screen.dart';
import 'package:hobby_atlas/screens/r_play_stats_screen.dart';
import 'package:hobby_atlas/screens/r_qr_wallet.dart';
import 'package:hobby_atlas/screens/r_rank_screen.dart';
import 'package:hobby_atlas/screens/r_tag_facts.dart';
import 'package:hobby_atlas/screens/r_tagstar_screen.dart';
import 'package:hobby_atlas/screens/t_photo_screen.dart' show photoPicker;
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart' show SplitView, showGpSheet;
import 'package:hobby_atlas/widgets/buttons.dart' show TogglePill;

MzFighter _f(
  String id,
  List<String> types, {
  int hp = 300,
  int atk = 100,
  int def = 100,
  int spe = 100,
  String move = 'Normal',
  MzGimmick gimmick = MzGimmick.none,
  int grade = 3,
}) => MzFighter(
  id: id,
  types: types,
  hp: hp,
  atk: atk,
  def: def,
  spa: atk,
  spd: def,
  spe: spe,
  energy: 100,
  grade: grade,
  gimmick: gimmick,
  moves: [
    MzMove(name: '$id-move', type: move, category: 'Physical'),
    if (gimmick != MzGimmick.none) MzMove(name: '$id-g', type: move, category: 'Physical', gimmick: true),
  ],
);

MzPlay _play(
  String id,
  DateTime at, {
  String store = '잠실',
  int start = 1500,
  List<int> foeGrades = const [],
  List<MzCapture> caps = const [],
}) => MzPlay(
  id: id,
  at: at,
  store: store,
  startPrice: start,
  foes: [for (var i = 0; i < foeGrades.length; i++) 'mz-intl:x-$i'],
  foeGrades: foeGrades,
  captures: caps,
);

/// 작은 fixtures 에 배틀 수치 · 서포트 티켓을 붙인다 (실제 데이터 모양 — data/atlas/mezastar-intl.json)
Object? _withBattle() {
  final raw = jsonDecode(File('test/fixtures/mezastar-intl.sample.json').readAsStringSync()) as Map<String, Object?>;
  Map<String, Object?> move(String name, String type, String ko) => {
    'name': name,
    'type': type,
    'category': 'Special',
    'ar': 100,
    'ko': ko,
  };
  final battle = <String, Map<String, Object?>>{
    'mz-intl:R-1-1': {
      'stats': {'hp': 200, 'atk': 90, 'def': 70, 'spa': 90, 'spd': 70, 'spe': 160, 'energy': 60},
      'move': move('Thunderbolt', 'Electric', '10만볼트'),
    },
    'mz-intl:1-1-001': {
      'stats': {'hp': 320, 'atk': 140, 'def': 120, 'spa': 190, 'spd': 120, 'spe': 150, 'energy': 120},
      'move': move('Psystrike', 'Psychic', '사이코브레이크'),
      'move2': move('Mega Psystrike', 'Psychic', '메가 사이코브레이크'),
      'gimmick': 'Mega Evolution',
      'wheel': [10, 20, 35],
    },
    'mz-intl:1-1-002': {
      'stats': {'hp': 300, 'atk': 120, 'def': 120, 'spa': 120, 'spd': 120, 'spe': 120, 'energy': 110},
      'move': move('Psychic', 'Psychic', '사이코키네시스'),
    },
    'mz-intl:1-1-003': {
      'stats': {'hp': 310, 'atk': 170, 'def': 130, 'spa': 100, 'spd': 130, 'spe': 160, 'energy': 120},
      'move': move('Behemoth Blade', 'Steel', '거대한 칼'),
    },
  };
  for (final t in (raw['tags']! as List).cast<Map<String, Object?>>()) {
    final b = battle[t['id']];
    if (b != null) t.addAll(b);
    // 화면 테스트: 인터넷 그림 주소를 지운다
    for (final p in (t['printings']! as List).cast<Map<String, Object?>>()) {
      p.removeWhere((k, _) => k.startsWith('img'));
    }
    t.remove('dex');
  }
  raw['support_tickets'] = [
    {
      'id': 'mz-support:KR:1',
      'region': 'KR',
      'name': '따라큐',
      'status': 'current',
      'move': '섀도볼',
      'type': 'Ghost',
      'set': 1,
    },
    {
      'id': 'mz-support:KR:2',
      'region': 'KR',
      'name': '거북왕',
      'status': 'current',
      'move': '하이드로펌프',
      'type': 'Water',
      'set': 2,
    },
  ];
  for (final s in (raw['sets']! as List).cast<Map<String, Object?>>()) {
    for (final r in (s['releases'] as List? ?? const []).cast<Map<String, Object?>>()) {
      r.remove('checklist');
    }
  }
  return raw;
}

Future<void> _pump(WidgetTester tester, Widget home, UserStore store, {Size size = const Size(390, 1600)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// 상대 셋을 골라 둔 배틀 추천 상태
UserStore _battleStore({String? mode, List<String>? mate}) => UserStore.memory()
  ..setMzBattle({
    'foes': mode == 'duo' ? ['mz-intl:1-1-001', null, null] : ['mz-intl:1-1-001', 'mz-intl:1-1-002', 'mz-intl:1-1-003'],
    'order': [0, 1, 2],
    'mode': ?mode,
    'mate': ?mate,
  });

/// 배틀 추천의 세로 목록
Finder _mainList() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

void main() {
  group('배틀 계산', () {
    test('타입 배율: 두 타입이면 곱한다 · 효과 없음은 0.4', () {
      expect(typeMult('Fire', ['Grass', 'Bug']), closeTo(2.56, 1e-9));
      expect(typeMult('Water', ['Fire']), mzSuper);
      expect(typeMult('Fire', ['Water']), mzNotVery);
      expect(typeMult('Normal', ['Ghost']), mzImmune);
      expect(typeMult('Electric', ['Ground']), mzImmune);
      expect(typeMult('Normal', ['Normal']), 1);
    });

    test('피로: 바로 앞 턴에 친 태그는 못 치고 · 그다음 턴엔 다시 친다 (A→B→A)', () {
      final orders = attackOrders(3, 3);
      expect(orders, hasLength(12));
      for (final o in orders) {
        for (var i = 1; i < o.length; i++) {
          expect(o[i], isNot(o[i - 1]));
        }
      }
      expect(orders, anyElement(equals([0, 1, 0])));
      expect(attackOrders(1, 3), [
        [0, -1, 0],
      ]);
    });

    test('같은 타입 기술은 ×1.2 · 계산 줄의 값이 피해와 맞는다', () {
      final a = _f('a', ['Fire'], move: 'Fire');
      final b = _f('b', ['Water'], move: 'Fire');
      final foe = _f('foe', ['Grass']);
      final sa = strike(a, a.main, foe), sb = strike(b, b.main, foe);
      expect(sa.stab, mzStab);
      expect(sb.stab, 1);
      expect(sa.damage / sb.damage, closeTo(mzStab, 1e-9));
      expect(sa.damage, closeTo(mzDamageScale * (sa.off + sa.roulette) / sa.defStat * sa.type * sa.stab, 1e-9));
    });

    test('우리 태그도 기절한다 — 기절한 칸은 다음 턴에 치지 않는다', () {
      final glass = _f('glass', ['Grass'], hp: 40, spe: 10);
      final mates = [
        _f('m1', ['Normal'], spe: 10),
        _f('m2', ['Normal'], spe: 10),
      ];
      final foe = _f('foe', ['Fire'], atk: 300, spe: 200, move: 'Fire');
      final plan = simulate([glass, ...mates], MzSetup(foes: [foe]), [0, 1, 0], const {});
      expect(plan.teamLeft[0], 0);
      expect(plan.oursDown, greaterThanOrEqualTo(1));
      // 1턴: 상대가 빨라 먼저 치고 glass 가 쓰러져 우리 쪽은 아무도 못 친다
      expect(plan.turns.first.usFirst, isFalse);
      expect(plan.turns.first.ours, isNull);
    });

    test('추천: 상대에게 굉장한 타입을 고르고 · 같은 기믹은 한 판 한 번', () {
      final foes = [
        _f('f1', ['Fire']),
        _f('f2', ['Fire']),
        _f('f3', ['Rock']),
      ];
      final mine = [
        _f('water', ['Water'], move: 'Water'),
        _f('grass', ['Grass'], move: 'Grass'),
        _f('mega1', ['Normal'], gimmick: MzGimmick.mega),
        _f('mega2', ['Normal'], gimmick: MzGimmick.mega),
        _f('bug', ['Bug'], move: 'Bug'),
      ];
      final plans = bestPlans(mine, MzSetup(foes: foes));
      expect(plans, isNotEmpty);
      expect(plans.first.team.map((f) => f.id), contains('water'));
      for (final p in plans) {
        final megas = p.turns.where((t) => t.ours?.gimmick == MzGimmick.mega).length;
        expect(megas, lessThanOrEqualTo(1));
      }
    });

    // 2026-12-26 주인: 배틀 추천 「하트」 — 하트 많은 태그부터, 같은 하트면 센 쪽
    test('하트 조합: 하트 합이 큰 팀 먼저 · 하트 태그가 모자라면 채운다 · 하트가 없으면 가장 센 조합', () {
      final foes = [
        _f('foe', ['Fire'], hp: 400),
      ];
      final pool = [
        _f('water', ['Water'], move: 'Water', atk: 160),
        _f('rock', ['Rock'], move: 'Rock', atk: 150),
        _f('bug1', ['Bug'], move: 'Bug', atk: 60),
        _f('bug2', ['Grass'], move: 'Grass', atk: 60),
        _f('bug3', ['Ice'], move: 'Ice', atk: 60),
      ];
      final s = MzSetup(foes: foes);
      final loved = heartPlans(pool, {'bug1': 3, 'bug2': 2, 'bug3': 1}, s);
      expect(loved.first.team.map((f) => f.id), unorderedEquals(['bug1', 'bug2', 'bug3']));
      final one = heartPlans(pool, {'bug1': 3}, s);
      expect(one.first.team.map((f) => f.id), contains('bug1'));
      expect(one.first.team.map((f) => f.id), contains('water')); // 빈 칸은 센 태그로
      // 같은 하트면 하트 모음 순서가 먼저 (2026-12-27) — 약한 bug3 을 1번으로 두면 하트 2 둘 중 bug3 이 들어간다
      final tie = heartPlans(
        pool,
        {'bug1': 3, 'bug2': 2, 'bug3': 2, 'water': 2},
        s,
        top: 2,
        ranks: {'bug3': 0, 'water': 1},
      );
      expect(tie.first.team.map((f) => f.id), containsAll(['bug1', 'bug3']));
      // 2027-01-02: 이기는 조합이 먼저, 쉬는 칸의 하트는 세지 않는다 · 「이번 판」 은 하트가 하나여도 꼭 친다
      final hard = MzSetup(
        foes: [
          _f('boss', ['Fire'], hp: 200),
        ],
      );
      final plans = heartPlans(pool, {'bug1': 3, 'bug2': 3, 'bug3': 1}, hard);
      final wins = [for (final p in plans) p.winTurn > 0];
      expect(wins, contains(true));
      expect(!wins.contains(false) || wins.lastIndexOf(true) < wins.indexOf(false), isTrue);
      // 하트를 써도 이길 수 있으면 하트가 치는 조합이 앞
      final easy = MzSetup(
        foes: [
          _f('boss', ['Fire'], hp: 150),
        ],
      );
      final soft = heartPlans(pool, {'bug1': 3}, easy).first;
      expect(soft.winTurn, greaterThan(0));
      expect(soft.attackers.map((i) => soft.team[i].id), contains('bug1'));
      final pins = heartPlans(pool, {'bug1': 3, 'bug2': 3, 'bug3': 1}, hard, pins: const ['bug3']);
      expect(pins, isNotEmpty);
      for (final p in pins) {
        expect(p.attackers.map((i) => p.team[i].id), contains('bug3'));
      }
      final three = heartPlans(pool, const {}, hard, pins: const ['bug1', 'bug2', 'bug3']);
      expect(three.single.attackers.toSet(), {0, 1, 2});
      // 내 3장의 빈 칸: 「하트」 면 하트 태그부터 (다 못 이기는 판), 아니면 센 태그부터
      final wall = MzSetup(
        foes: [
          _f('wall', ['Fire'], hp: 9000),
        ],
      );
      List<String> filled(Map<String, int> h) => [
        for (final f in fillTeams([pool[0]], pool, wall, hearts: h).first.team.skip(1)) f.id,
      ];
      expect(filled({'bug1': 3, 'bug2': 2}), contains('bug1'));
      expect(filled(const {}), contains('rock'));
      final none = heartPlans(pool, const {}, s);
      expect(none.first.team.map((f) => f.id).toSet(), bestPlans(pool, s).first.team.map((f) => f.id).toSet());
    });

    test('좋은 볼 노리기: ★6 를 끝까지 남기는 쪽 점수가 오른다', () {
      final foe = _f('foe', ['Normal'], hp: 900, atk: 10);
      final team = [
        _f('a', ['Normal'], grade: 6),
        _f('b', ['Normal']),
        _f('c', ['Normal']),
      ];
      final off = simulate(team, MzSetup(foes: [foe]), [0, 1, 0], const {});
      final on = simulate(team, MzSetup(foes: [foe], highBalls: true), [0, 1, 0], const {});
      expect(on.score, greaterThan(off.score));
    });

    test('서포트 추천: 상대 타입에 잘 듣는 티켓부터', () {
      final ranked = rankSupports(
        const [MzSupport(id: 'ghost', type: 'Ghost'), MzSupport(id: 'water', type: 'Water')],
        [
          _f('f1', ['Fire']),
          _f('f2', ['Rock']),
        ],
      );
      expect(ranked.first.$1.id, 'water');
    });

    test('태그 데이터 → 배틀 수치: stats · move · move2(기믹) · wheel', () {
      final b = TagBattle.fromJson({
        'stats': {'hp': 320, 'atk': 140, 'def': 120, 'spa': 190, 'spd': 120, 'spe': 150, 'energy': 120},
        'move': {'name': 'Psystrike', 'type': 'Psychic', 'category': 'Special', 'ar': 110, 'ko': '사이코브레이크'},
        'move2': {'name': 'Mega Psystrike', 'type': 'Psychic', 'category': 'Special'},
        'gimmick': 'Mega Evolution',
        'wheel': [10, 20, 35],
      })!;
      expect(b.hp, 320);
      expect(b.moves, hasLength(2));
      expect(b.moves.first.ar, 110);
      expect(b.moves.last.gimmick, isTrue);
      expect(b.wheel, [10, 20, 35]);
      expect(TagBattle.fromJson(const {'names': {}}), isNull);
    });
  });

  group('배틀 기록 · 통계', () {
    final d1 = DateTime(2026, 12, 10, 15), d2 = DateTime(2026, 12, 11, 14);
    final plays = [
      _play(
        'b',
        d2,
        store: '롯데마트',
        foeGrades: [6, 4, 3],
        caps: const [
          MzCapture(price: 1500, target: 'mz-intl:1-1-001', targetGrade: 6, ball: MzBall.great, caught: false),
          MzCapture(
            price: 1500,
            target: 'mz-intl:1-1-001',
            targetGrade: 6,
            ball: MzBall.ultra,
            caught: true,
            got: 'mz-intl:1-1-001@KR',
            gotGrade: 6,
          ),
        ],
      ),
      _play(
        'a',
        d1,
        foeGrades: [5, 3, 3],
        caps: const [
          MzCapture(price: 1500, target: 'mz-intl:1-1-002', targetGrade: 5, ball: MzBall.great, caught: false),
        ],
      ),
      _play('c', d1, start: 0),
    ];

    test('합계: 시작 · 포획 금액 따로 · 잡은 수', () {
      final t = MzTotals.of(plays);
      expect(t.games, 3);
      expect(t.startSpend, 3000);
      expect(t.captureSpend, 4500);
      expect(t.spend, 7500);
      expect((t.captures, t.tries, t.caught, t.bought), (3, 3, 1, 1));
    });

    test('날짜마다 · 가게마다 · 기간 · 가게 거르기', () {
      expect([for (final (d, t) in mzByDay(plays)) (d, t.games)], [('2026-12-11', 1), ('2026-12-10', 2)]);
      expect({for (final (s, t) in mzByStore(plays)) s: t.spend}, {'잠실': 3000, '롯데마트': 4500});
      expect(mzFilter(plays, from: DateTime(2026, 12, 11)).map((p) => p.id), ['b']);
      expect(mzFilter(plays, store: '잠실').map((p) => p.id), ['a', 'c']);
      expect(mzStores(plays), ['롯데마트', '잠실']);
    });

    test('볼: 나온 횟수 · 잡은 횟수', () {
      final b = mzBalls(plays);
      expect(b[MzBall.great], (count: 2, tries: 2, caught: 0));
      expect(b[MzBall.ultra], (count: 1, tries: 1, caught: 1));
      expect(b[MzBall.master], (count: 0, tries: 0, caught: 0));
    });

    test('★6 · ★5: 나온 비율은 상대를 적은 판 기준 · 잡은 비율은 그 등급 포획 기준', () {
      final six = mzGradeRate(plays, 6);
      expect((six.gamesSeen, six.gamesWithFoes), (1, 2));
      expect(six.appearRate, 0.5);
      expect((six.tries, six.caught), (2, 1));
      expect(six.catchRate, 0.5);
      final five = mzGradeRate(plays, 5);
      expect(five.catchRate, 0);
      expect(mzGradeRate(const [], 6).appearRate, isNull);
    });

    test('포켓몬마다 놓친 횟수 — 많이 놓친 순', () {
      final rows = mzByTarget(plays);
      expect(rows.first.tag, 'mz-intl:1-1-001');
      expect((rows.first.tries, rows.first.fails, rows.first.spend), (2, 1, 3000));
    });

    test('한 번에 여러 마리: 산 것 · 안 산 것 모두 한 번씩 센다 · 교환 찬스는 따로', () {
      MzPlay one(String id, List<MzCatch> got, {MzTrade? trade, int price = 0}) => MzPlay(
        id: id,
        at: d2,
        store: '잠실',
        startPrice: 1500,
        foes: const ['mz-intl:1-1-001', 'mz-intl:1-1-002', 'mz-intl:1-1-003'],
        foeGrades: const [6, 4, 4],
        captures: [
          MzCapture(
            price: price,
            target: 'mz-intl:1-1-001',
            targetGrade: 6,
            ball: MzBall.ultra,
            catches: got,
            trade: trade,
          ),
        ],
      );
      const a = MzCatch(tag: 'mz-intl:1-1-001@KR', grade: 6);
      const b = MzCatch(tag: 'mz-intl:1-1-002@KR', grade: 4, bought: true);
      final list = [
        one(
          'p',
          const [a, b],
          price: 1500,
          trade: const MzTrade(gave: 'mz-intl:1-1-002@KR', gaveGrade: 4, got: 'mz-intl:1-1-003@KR', gotGrade: 5),
        ),
        one('q', const []),
        one('r', const [b], price: 1500, trade: const MzTrade()),
      ];
      final t = MzTotals.of(list);
      expect((t.captures, t.tries, t.caught, t.bought, t.captureSpend), (3, 9, 3, 2, 3000));
      expect(mzBalls(list)[MzBall.ultra], (count: 3, tries: 9, caught: 3));
      final six = mzGradeRate(list, 6), four = mzGradeRate(list, 4);
      expect((six.tries, six.caught), (3, 1)); // 안 산 ★6 도 잡은 것
      expect((four.tries, four.caught), (6, 2));
      expect((mzByTarget(list).single.tries, mzByTarget(list).single.fails), (3, 2));
      expect(mzTrades(list), (chances: 2, seen: 2, done: 1, same: 0, up: 1)); // 다 놓친 판은 교환 기회가 없다
      expect(mzTradeList(list).single.gotGrade, 5);
      // JSON 왕복 · 옛 앱이 읽는 칸(caught · got)도 같이
      final back = MzPlay.fromJson(jsonDecode(jsonEncode(list.first.toJson())))!;
      expect(back.toJson(), list.first.toJson());
      expect(back.captures.single.catches, hasLength(2));
      expect((list.first.toJson()['captures']! as List).single, containsPair('got', 'mz-intl:1-1-002@KR'));
    });

    test('가진 장 수: 1장은 안 적고 · 2장부터 적는다 · 빼면 지워진다 · 지역 인쇄를 더한다', () {
      final s = UserStore.memory()..setTagOwned('mz-intl:1-1-001@KR', true);
      expect(s.tagCount('mz-intl:1-1-001@KR'), 1);
      expect((s.toJson()['local_state']! as Map).containsKey('tag_counts'), isFalse);
      s
        ..setTagCount('mz-intl:1-1-001@KR', 3)
        ..setTagCount('mz-intl:1-1-001@HK', 1);
      expect(s.tagCountAll('mz-intl:1-1-001'), 4);
      final again = UserStore.memory()..debugLoadJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(again.tagCount('mz-intl:1-1-001@KR'), 3);
      s.setTagCount('mz-intl:1-1-001@KR', 0);
      expect(s.tagOwned, {'mz-intl:1-1-001@HK'});
      expect(s.tagCounts, isEmpty);
      s
        ..setTagCount('x', 2)
        ..setTagMark('x', liked: true);
      expect((s.tagCount('x'), s.tagCounts.containsKey('x')), (0, false));
    });

    test('공식 가게 목록: 지역 · 시군구 · 찾기 · 가까운 순', () {
      expect(mzShops.length, greaterThan(300));
      expect({for (final s in mzShops) s.name}, hasLength(mzShops.length));
      expect(mzShops.every((s) => mzStoreProblem(s.name) == null), isTrue);
      expect(mzShops.every((s) => s.lat > 33 && s.lat < 39 && s.lng > 124 && s.lng < 132), isTrue);
      expect(mzAreas, hasLength(17));
      expect(mzCities('경기'), contains('부천시'));
      expect(mzCities('서울'), contains('강동구'));
      for (final a in mzAreas) {
        final n = mzCities(a).fold(0, (n, c) => n + mzShops.where((s) => s.area == a && mzCityOf(s) == c).length);
        expect(n, mzShops.where((s) => s.area == a).length, reason: a);
      }
      expect(mzFindShops('이마트 명일'), isNotEmpty);
      final s = mzShops.first;
      final near = mzNearest(s.lat, s.lng, limit: 3);
      expect(near.first.$2, lessThan(1));
      expect(near[1].$2, greaterThanOrEqualTo(near[0].$2));
      expect([mzDistanceLabel(324), mzDistanceLabel(1440), mzDistanceLabel(23400)], ['320m', '1.4km', '23km']);
      // 서울역 ↔ 부산역 약 320 km (위도 · 경도가 뒤바뀌지 않았는지)
      expect(mzDistance(37.5547, 126.9707, 35.1152, 129.0422) / 1000, closeTo(327, 10));
    });

    test('입력 검사: 금액 숫자 0–100,000 · 쉼표 · 원 허용 / 가게 1–30자', () {
      expect(mzPriceProblem(''), MzPriceProblem.empty);
      expect(mzPriceProblem('abc'), MzPriceProblem.notNumber);
      expect(mzPriceProblem('-500'), MzPriceProblem.notNumber);
      expect(mzPriceProblem('100001'), MzPriceProblem.tooBig);
      expect(mzPriceProblem('1,500원'), isNull);
      expect(mzPriceProblem('0'), isNull);
      expect(mzParsePrice('1,500 원'), 1500);
      expect(mzStoreProblem('   '), MzStoreProblem.empty);
      expect(mzStoreProblem('가' * 31), MzStoreProblem.tooLong);
      expect(mzStoreProblem('롯데마트 잠실점'), isNull);
    });

    test('기록 JSON 이 그대로 돌아온다 · 인쇄 id 에서 태그 id', () {
      final back = MzPlay.fromJson(jsonDecode(jsonEncode(plays.first.toJson())))!;
      expect(back.toJson(), plays.first.toJson());
      expect(back.captures.last.ball, MzBall.ultra);
      expect(mzTagOf('mz-intl:1-1-001@KR'), 'mz-intl:1-1-001');
      expect(mzTagOf('mz-intl:R-1-1@KR:stardust-1'), 'mz-intl:R-1-1');
    });

    test('UserStore: 새 판이 앞 · 고치기 · 지우기(되돌리기) · 비면 저장 파일에 안 적힌다', () {
      final s = UserStore.memory();
      expect((s.toJson()['local_state']! as Map).containsKey('mz_plays'), isFalse);
      expect((s.toJson()['local_state']! as Map).containsKey('mz_prices'), isFalse);
      s
        ..saveMzPlay(plays[1])
        ..saveMzPlay(plays[0]);
      expect(s.mzPlays.map((p) => p.id), ['b', 'a']);
      s.saveMzPlay(_play('a', d1, store: '  홍대  '));
      expect(s.mzPlay('a')!.store, '홍대');
      expect(s.mzPlays, hasLength(2));
      final again = UserStore.memory()..debugLoadJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(again.mzPlays.map((p) => p.id), ['b', 'a']);
      final gone = s.deleteMzPlay('b')!;
      expect(s.mzPlays.map((p) => p.id), ['a']);
      s.saveMzPlay(gone);
      expect(s.mzPlays.map((p) => p.id), ['b', 'a']);
      s.setMzPrices(start: 2000);
      expect((s.toJson()['local_state']! as Map)['mz_prices'], {'start': 2000, 'capture': 1500});
    });
  });

  group('QR', () {
    test('QR 네 모서리 → 둘레 여백 틀 · 사진 밖으로 안 나간다', () {
      final b = qrBoxFrom(const [(100, 100), (300, 100), (300, 300), (100, 300)], 1000, 500);
      expect(b.left, closeTo(0.076, 1e-9));
      expect(b.right, closeTo(0.324, 1e-9));
      expect(b.top, closeTo(0.152, 1e-9));
      expect(b.bottom, closeTo(0.648, 1e-9));
      final edge = qrBoxFrom(const [(0, 0), (50, 0), (50, 50), (0, 50)], 100, 100);
      expect((edge.left, edge.top), (0.0, 0.0));
      expect(qrBoxFrom(const [], 100, 100), (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0));
      // 옛 버전이 저장한 0 크기 틀 → 사진 전체 (빈 칸이 보이지 않게)
      expect(usableBox((left: 0.5, top: 0.5, right: 0.5, bottom: 0.5)), fullCrop);
    });
  });

  group('화면', () {
    late Directory dir;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('ha_mz');
      BlobStore.debugDirectory = dir;
      MzQrStore.instance.debugReset();
      final raw = _withBattle();
      TagAtlas.source = (file) async => file == mezastarIntlFile ? raw : null;
      battlePlanner = (m, s, n, h) async => bestPlans(m, s, same: n, hearts: h, limit: 6);
      heartPlanner = (m, h, r, s, n, p) async => heartPlans(m, h, s, ranks: r, same: n, pins: p, limit: 6);
      battleUpgrader = (o, a, s, n) async => upgrades(o, a, s, same: n);
      battleFiller = (u, m, s, n, h, r) async => fillTeams(u, m, s, same: n, hearts: h, ranks: r, limit: 6);
      slotOptioner = (t, k, u, m, s, n, _) async => slotOptions(t, k, u, m, s, same: n);
      ticketBytes = (_) async => null;
    });
    tearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // 쓰는 중인 임시 파일 — 남아도 그만
      }
    });

    testWidgets('입구 줄 6칸이 각 화면을 연다', (tester) async {
      await _pump(tester, const Scaffold(body: MzToolRow()), UserStore.memory());
      for (final (key, screen) in [
        ('mz-tool-battle', BattleScreen),
        ('mz-tool-rank', RankScreen),
        ('mz-tool-log', PlayLogScreen),
        ('mz-tool-stats', PlayStatsScreen),
        ('mz-tool-qr', QrWalletScreen),
        ('mz-tool-hearts', HeartScreen),
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await _settle(tester);
        expect(find.byType(screen), findsOneWidget, reason: key);
        await tester.pageBack();
        await _settle(tester);
      }
    });

    testWidgets('배틀 추천: 도감 전체에서 추천 · 없는 태그 표시 · 저장 → 배틀 기록 · 칸 눌러 순서 · 3턴 · 다시 열면 그대로', (tester) async {
      final empty = UserStore.memory();
      await _pump(tester, const BattleScreen(), empty);
      await tester.tap(find.byKey(const ValueKey('battle-pick-mine')));
      await _settle(tester);
      expect(find.text('구매함에 메자스타 태그를 넣으면 추천해 드려요'), findsOneWidget);

      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-001@KR', true);
      await _pump(tester, const SizedBox(), store);
      await _pump(tester, const BattleScreen(), store);
      expect(find.byKey(const Key('battle-id-qr')), findsOneWidget);
      expect(find.byKey(const Key('battle-turns')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('battle-foe-0')));
      await _settle(tester);
      expect(find.byKey(const Key('mz-pick-filter')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-002')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-team-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-team-2')), findsOneWidget);
      expect(find.byType(MissingTag), findsWidgets); // 구매함에 없는 태그도 추천
      expect(find.byKey(const ValueKey('battle-turn-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-turn-3')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-turn-4')), findsNothing);
      expect(find.byKey(const ValueKey('battle-arena-1'), skipOffstage: false), findsOneWidget);
      expect(find.byKey(const Key('battle-support')), findsOneWidget);

      expect(find.byKey(const Key('battle-why')), findsOneWidget);

      // 아래 붙박이 버튼: 이 판 기록하기 → 볼 적기
      expect(find.byKey(const Key('battle-log')), findsNothing);
      await tester.tap(find.byKey(const Key('battle-save')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-save')), findsNothing);
      expect(find.byKey(const Key('battle-log')), findsOneWidget);
      expect(store.mzPlays, hasLength(1));
      expect(store.mzPlays.single.foes, ['mz-intl:1-1-002']);
      // 상대 하나 더 → 숫자로 상대가 치는 순서 (둘째 칸을 1번으로)
      await tester.tap(find.byKey(const ValueKey('battle-foe-1')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-003')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-foe-order-1')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-foe-order-1-1')).last);
      await _settle(tester);
      expect(store.mzBattle['order'], [1, 0]);
      // 다시 저장해도 같은 판을 고친다
      await tester.tap(find.byKey(const Key('battle-save')));
      await _settle(tester);
      expect(store.mzPlays, hasLength(1));
      expect(store.mzPlays.single.foes, hasLength(2));

      // 두 줄을 A · B 로 → 비교 화면 (가로 배열: 작은 칸을 눌러 고른 줄만 크게)
      await tester.ensureVisible(find.byKey(const ValueKey('battle-cmp-r0')));
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 200)); // 맨 위 줄에 가리지 않게
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-cmp-r0')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-compare')), findsNothing);
      expect(find.byKey(const ValueKey('battle-row-r1')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('battle-card-r1')));
      await _settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('battle-cmp-r1')));
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 200));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-cmp-r1')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('battle-compare')));
      await _settle(tester);
      expect(find.byType(BattleCompareScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-compare-team-1')), findsOneWidget);
      // 턴 줄 → A · B 피해 풀이
      await tester.ensureVisible(find.byKey(const ValueKey('battle-compare-turn-0')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-compare-turn-0')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-hit-why')), findsOneWidget);
      expect(find.text('위력'), findsNWidgets(2));
      await tester.tapAt(const Offset(10, 10)); // 시트 닫기
      await _settle(tester);
      await tester.pageBack();
      await _settle(tester);

      // ★ 높은 쪽만 켜고 끄기
      await tester.scrollUntilVisible(find.byKey(const Key('battle-goal')), -200, scrollable: _mainList());
      await _settle(tester);
      await tester.ensureVisible(find.byKey(const Key('battle-goal')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('battle-goal')));
      await _settle(tester);
      expect(store.mzBattle['goal'], 'top');
      expect(tester.widgetList<TagTile>(find.byType(TagTile)).where((t) => t.frame != null), hasLength(1));
      await tester.tap(find.byKey(const Key('battle-goal')));
      await _settle(tester);
      expect(store.mzBattle['goal'], isNull); // 기본값은 적지 않는다
      // 처음 만든 화면과 같은 기능이 다 있나 (그림 위주로 바꾸며 글자만 뺐다)
      for (final k in [
        'battle-new',
        'battle-support-pick',
        'battle-settings',
        'battle-pool-filter',
        'battle-log',
        'battle-why',
      ]) {
        expect(find.byKey(Key(k), skipOffstage: false), findsWidgets, reason: k);
      }

      // 덱 저장 → 내 덱 시트에 내 3장 + 그때 상대 (1위를 다시 골라 크게)
      await tester.scrollUntilVisible(find.byKey(const ValueKey('battle-card-r0')), 200, scrollable: _mainList());
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 200));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-card-r0')));
      await _settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('battle-deck-save-r0')));
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 200));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-deck-save-r0')));
      await _settle(tester);
      final decks = store.mzBattle['decks']! as List;
      expect(decks, hasLength(1));
      expect((decks.single as Map)['foes'], hasLength(2));
      await tester.tap(find.byKey(const Key('battle-decks')));
      await _settle(tester);
      final deckId = (decks.single as Map)['id'];
      expect(find.byKey(ValueKey('battle-deck-$deckId')), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('battle-deck-foes-$deckId')));
      await _settle(tester);
      expect(store.mzBattle['my'], hasLength(3)); // 덱 → 내 3장
      expect(find.byKey(const ValueKey('battle-cmp-my')), findsOneWidget); // 1위와 같은 3장 → 차이 글 없음

      // 내 3장 칸 바꾸기 → 1위와 비교
      await tester.tap(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      expect(find.byType(TagStats), findsOneWidget); // 채운 칸 → 도감 상세, 거기서 바꾸기
      await tester.ensureVisible(find.byKey(const Key('battle-tag-change')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('battle-tag-change')));
      await _settle(tester);
      // 바꾸기도 빈 칸과 같은 시트 (2027-01-02) → 마지막 줄이 도감 전체
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('battle-slot-all')),
        200,
        scrollable: find
            .ancestor(of: find.byKey(const ValueKey('battle-slot-0')), matching: find.byType(Scrollable))
            .first,
      );
      await tester.tap(find.byKey(const ValueKey('battle-slot-all')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-001')));
      await _settle(tester);
      expect((store.mzBattle['my']! as List).first, 'mz-intl:1-1-001');

      // 기술 · 위력 → 피해 풀이
      await tester.scrollUntilVisible(find.byKey(const ValueKey('battle-move-0')), 200, scrollable: _mainList());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-move-0')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-hit-why')), findsOneWidget);
      expect(find.textContaining('20 × '), findsWidgets);
      await tester.tapAt(const Offset(10, 10)); // 시트 닫기
      await _settle(tester);

      // 나온 룰렛 → 남은 턴 다시 짜기 · 지우기
      final roulette = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('battle-roulette-1-'),
      );
      await tester.scrollUntilVisible(find.byType(RouletteBar), 200, scrollable: _mainList());
      await _settle(tester);
      await tester.tap(roulette.last);
      await _settle(tester);
      expect(find.byKey(const Key('battle-roulette-clear')), findsOneWidget);
      await tester.tap(find.byKey(const Key('battle-roulette-clear')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-roulette-clear')), findsNothing);

      // 빗나감 → 남은 턴 다시 짜기, 다시 누르면 처음 계획
      await tester.scrollUntilVisible(find.byType(LuckBar), 200, scrollable: _mainList());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-miss-1')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-roulette-clear'), skipOffstage: false), findsOneWidget);
      expect(tester.widget<LuckBar>(find.byType(LuckBar)).missed, isTrue);
      await tester.tap(find.byKey(const ValueKey('battle-miss-1')));
      await _settle(tester);
      expect(tester.widget<LuckBar>(find.byType(LuckBar)).missed, isFalse);

      // 상대 HP 막대 → 실제 결과 적기
      final hit = find.byKey(const ValueKey('battle-turn-1-ours-hit-0'));
      await tester.scrollUntilVisible(hit, 200, scrollable: _mainList());
      await tester.tap(hit);
      await _settle(tester);
      await tester.tap(find.byKey(const Key('battle-record-down')));
      await _settle(tester);
      expect(store.mzBattle['calib'], hasLength(1));

      // 고른 조합(불러온 덱 = 내 3장)의 큰 카드 → 도감 상세 · 주는 피해
      await tester.scrollUntilVisible(find.byKey(const ValueKey('battle-my-0')), -200, scrollable: _mainList());
      await tester.tap(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      expect(find.byType(TagStats), findsOneWidget);
      expect(find.textContaining('×'), findsWidgets);
      // 룰렛 · 기술 상성 · 약한 타입
      expect(find.byType(TagWheels), findsOneWidget);
      expect(find.byType(MoveMatch), findsWidgets);
      expect(find.byType(TypeMatch), findsOneWidget);
      await tester.tapAt(const Offset(10, 10)); // 시트 닫기
      await _settle(tester);

      // 뒤로 갔다 다시 열어도 상대 · 저장 상태 그대로
      await _pump(tester, const SizedBox(), store);
      await _pump(tester, const BattleScreen(), store);
      expect(find.byKey(const ValueKey('battle-foe-order-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-team-0')), findsOneWidget);

      // 둘이서: 보스 1칸 · 같이 하는 사람 3칸 · 서포트 없음
      await tester.tap(find.text('태그 배틀'));
      await _settle(tester);
      expect(store.mzBattle['mode'], 'duo');
      expect(find.byKey(const ValueKey('battle-foe-1')), findsNothing);
      expect(find.byKey(const Key('battle-support')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('battle-mate-0')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-003')));
      await _settle(tester);
      expect((store.mzBattle['mate']! as List).first, 'mz-intl:1-1-003');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('battle-turn-1-mate')), 200, scrollable: _mainList());
    });

    testWidgets('배틀 추천: 내려 읽으면 상대 · 고른 조합이 맨 위 줄로 → 시트에서 바꾸기 · 턴 탭', (tester) async {
      final store = _battleStore();
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      expect(find.byKey(const Key('battle-pin-foes')), findsNothing);
      // 한 번에 휙 — 상대 칸이 목록에서 치워질 만큼
      await tester.drag(_mainList(), const Offset(0, -3000));
      await _settle(tester);
      expect(find.byKey(const Key('battle-pin-foes')), findsOneWidget);

      // 턴 탭 → 그 턴의 대전
      await tester.scrollUntilVisible(find.byKey(const ValueKey('battle-turn-2')), -200, scrollable: _mainList());
      await tester.drag(_mainList(), const Offset(0, 200)); // 맨 위 줄에 가리지 않게
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-turn-2')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-arena-2')), findsOneWidget);

      // 오른쪽 → 총순위 시트: 내 3장은 맨 아래, 고르면 닫힌다
      await tester.tap(find.byKey(const Key('battle-pin-team')));
      await _settle(tester);
      final sheet = find.byKey(const Key('battle-ranks-sheet'));
      expect(sheet, findsOneWidget);
      Finder inSheet(String key) => find.descendant(of: sheet, matching: find.byKey(ValueKey(key)));
      expect(tester.getTopLeft(inSheet('battle-my-0')).dy, greaterThan(tester.getTopLeft(inSheet('battle-row-r1')).dy));
      await tester.tap(inSheet('battle-row-r1'));
      await _settle(tester);
      expect(sheet, findsNothing);

      // 왼쪽 → 맨 위로
      await tester.tap(find.byKey(const Key('battle-pin-foes')));
      await _settle(tester);
      expect(find.byKey(const Key('battle-pin-foes')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('배틀 추천: 내 3장에 하나만 고르면 나머지를 채우고, 채운 칸은 저장하지 않는다', (tester) async {
      final store = _battleStore();
      store.setMzBattle({
        ...store.mzBattle,
        'my': ['', 'mz-intl:1-1-002', ''],
      });
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      await tester.drag(_mainList(), const Offset(0, 3000)); // 맨 위로
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-card-my')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-my-auto-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-my-auto-1')), findsNothing); // 고른 칸
      expect(find.byKey(const ValueKey('battle-my-auto-2')), findsOneWidget);
      expect((store.mzBattle['my']! as List)[0], '');
      // 큰 그림도 칸 순서 그대로 (고른 것이 가운데)
      final big = tester.widget<BattleTeamCards>(find.byType(BattleTeamCards));
      expect(big.cards[1].tagId, 'mz-intl:1-1-002');

      // 다른 조합 줄 — 채운 태그가 다른 조합을 고르면 내 3장 칸이 바뀐다 (고른 칸은 그대로)
      expect(find.byKey(const Key('battle-my-alts')), findsOneWidget);

      // 채운(점선) 칸 → 그 칸 후보 시트 (전체 · 보유 · 하트) → 「전체 태그」: 그때부터 고른 칸
      await tester.ensureVisible(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 160)); // 맨 위 줄에 가리지 않게
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-slot-pick-hearts')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-slot-0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('battle-slot-all')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-001')));
      await _settle(tester);
      expect(store.mzBattle['my'], ['mz-intl:1-1-001', 'mz-intl:1-1-002', '']);
      expect(find.byKey(const ValueKey('battle-my-auto-0')), findsNothing);
      expect(find.byKey(const ValueKey('battle-my-auto-2')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('배틀 추천: 가진 태그가 3장이면 처음부터 내 태그만 · 없는 태그 등급은 가진 ★6 을 막지 않는다', (tester) async {
      final store = UserStore.memory();
      for (final n in ['1-1-001', '1-1-002', '1-1-003']) {
        store.setTagOwned('mz-intl:$n@KR', true);
      }
      store.setMzBattle({
        'foes': ['mz-intl:1-1-002', '', ''],
      });
      final pools = <List<MzFighter>>[];
      battlePlanner = (m, s, n, h) async {
        pools.add(m);
        return bestPlans(m, s, same: n, limit: 6);
      };
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      expect(pools.last, hasLength(3)); // 내 태그만
      expect(store.mzBattle['pick'], isNull); // 고른 적 없음

      await tester.tap(find.byKey(const ValueKey('battle-pick-all')));
      await _settle(tester);
      expect(store.mzBattle['pick'], 'all'); // 전체로 바꾼 것도 기억한다
      final all = pools.last.length;
      expect(all, greaterThan(3));

      await tester.tap(find.byKey(const Key('battle-settings')));
      await _settle(tester);
      await tester.tap(find.descendant(of: find.byKey(const Key('battle-max-star')), matching: find.text('★3')));
      await _settle(tester);
      expect(store.mzBattle['star'], 3);
      expect(pools.last.map((f) => f.id), containsAll(['mz-intl:1-1-001', 'mz-intl:1-1-002', 'mz-intl:1-1-003']));
      expect(pools.last.where((f) => f.grade > 3).every((f) => f.id.startsWith('mz-intl:1-1-00')), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('배틀 추천: 볼까지 적은 판에서 상대를 바꾸면 새 판으로 — 적은 것을 덮지 않는다', (tester) async {
      final store = _battleStore();
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      await tester.tap(find.byKey(const Key('battle-save')));
      await _settle(tester);
      final first = store.mzPlays.single;
      store.saveMzPlay(
        MzPlay(
          id: first.id,
          at: first.at,
          store: '',
          startPrice: first.startPrice,
          foes: first.foes,
          foeGrades: first.foeGrades,
          captures: const [MzCapture(price: 0, ball: MzBall.great, target: 'mz-intl:1-1-002', targetGrade: 5)],
        ),
      );
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-foe-clear-1')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('battle-save')));
      await _settle(tester);
      expect(store.mzPlays, hasLength(2));
      expect(store.mzPlay(first.id)!.foes, first.foes);
      expect(store.mzPlay(first.id)!.captures, hasLength(1));
    });

    testWidgets('넓은 화면: 배틀 추천 · 배틀 기록 · 통계가 왼쪽 · 오른쪽으로', (tester) async {
      final store = _battleStore();
      await _pump(tester, const BattleScreen(), store, size: const Size(820, 900));
      expect(find.byType(SplitView), findsOneWidget);
      double x(Finder f) => tester.getCenter(f).dx;
      expect(x(find.byKey(const ValueKey('battle-foe-0'))), lessThan(410));
      expect(x(find.byKey(const ValueKey('battle-arena-1'))), greaterThan(369));
      expect(find.byKey(const Key('battle-pin-foes')), findsNothing);
      await tester.tap(find.byKey(const Key('battle-save')));
      await _settle(tester);

      // 기록: 오른쪽에 가장 새 판, ＋ 는 오른쪽에 새 판
      await _pump(tester, const PlayLogScreen(), store, size: const Size(820, 900));
      expect(find.byType(SplitView), findsOneWidget);
      expect(tester.widget<PlayEditScreen>(find.byType(PlayEditScreen)).play?.id, store.mzPlays.single.id);
      await tester.tap(find.byKey(const Key('play-add')));
      await _settle(tester);
      expect(tester.widget<PlayEditScreen>(find.byType(PlayEditScreen)).play, isNull);

      await _pump(tester, const PlayStatsScreen(), store, size: const Size(820, 900));
      expect(find.byType(SplitView), findsOneWidget);
      expect(x(find.byKey(const Key('stats-range'))), lessThan(410));
      expect(tester.takeException(), isNull);
    });

    testWidgets('반쯤 접은 폴드: 접힘선 위 = 대전, 아래 = 턴 · 룰렛 · 기록', (tester) async {
      final store = _battleStore();
      const hinge = Rect.fromLTWH(0, 440, 820, 20);
      await _pump(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              displayFeatures: const [
                DisplayFeature(
                  bounds: hinge,
                  type: DisplayFeatureType.hinge,
                  state: DisplayFeatureState.postureHalfOpened,
                ),
              ],
            ),
            child: const BattleScreen(),
          ),
        ),
        store,
        size: const Size(820, 900),
      );
      expect(tester.getBottomLeft(find.byKey(const ValueKey('battle-arena-1'))).dy, lessThanOrEqualTo(hinge.top));
      for (final k in ['battle-turn-1', 'battle-save']) {
        expect(tester.getTopLeft(find.byKey(ValueKey(k))).dy, greaterThanOrEqualTo(hinge.bottom), reason: k);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('둘이서: 보스 위 · 왼쪽 나 · 오른쪽 같이 하는 사람', (tester) async {
      final store = _battleStore(mode: 'duo', mate: ['mz-intl:1-1-003', 'mz-intl:1-1-002']);
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      await tester.scrollUntilVisible(find.byKey(const Key('battle-arena')), 200, scrollable: _mainList());
      await _settle(tester);
      final me = tester.getCenter(find.byKey(const ValueKey('battle-turn-1-ours')));
      final mate = tester.getCenter(find.byKey(const ValueKey('battle-turn-1-mate')));
      final boss = tester.getCenter(find.byKey(const ValueKey('battle-turn-1-ours-hit-0')));
      expect(me.dx, lessThan(206));
      expect(mate.dx, greaterThan(206));
      expect(boss.dy, lessThan(me.dy));
      expect(tester.takeException(), isNull);
    });

    test('두 팀 비교: 피해 차이가 5%p 안이고 이긴 턴이 다르지 않으면 비슷하다', () {
      MzPlan plan({required double left, int win = 0}) => MzPlan(
        team: const [],
        turns: const [],
        score: 0,
        foeLeft: [left],
        teamLeft: const [],
        order: const [],
        mateOrder: const [],
        gimmickTurn: const {},
        winTurn: win,
      );
      expect(plansClose(plan(left: 0, win: 3), plan(left: 0.04)), isTrue);
      expect(plansClose(plan(left: 0, win: 3), plan(left: 0.2)), isFalse);
      expect(plansClose(plan(left: 0, win: 2), plan(left: 0, win: 3)), isFalse);
    });

    test('기술 위력: 표에 없는 기술은 본편 위력으로 (다이맥스 · Z기술은 100)', () {
      TagMove m(String name, {num? ar}) => TagMove.fromJson({'name': name, 'type': 'Fire', 'ar': ?ar})!;
      expect(m('Flame Charge').ar, 50);
      expect(m('Outrage', ar: 120).ar, 120);
      expect(m('Max Quake').ar, 100);
    });

    test('피해 풀이: 남긴 숫자로 다시 계산하면 깎인 HP 와 같다 (우리 · 상대)', () {
      final foes = [
        _f('a', ['Grass'], hp: 150, grade: 5),
        _f('b', ['Water'], hp: 400, grade: 4),
      ];
      final team = [
        for (var i = 0; i < 3; i++) _f('t$i', ['Fire'], move: 'Fire', hp: 200),
      ];
      final p = simulate(team, MzSetup(foes: foes), [0, 1, 0], const {});
      var checked = 0;
      for (final t in p.turns) {
        for (final h in [?t.ours, ?t.theirs]) {
          for (final (i, s) in h.strikes.indexed) {
            if (s == null) {
              expect(h.damage[i], 0);
              continue;
            }
            // HP 는 정수로 깎인다
            final raw = (mzDamageScale * (s.off + s.roulette) / s.defStat * s.type * s.stab * (s.ar / 100) * h.scale)
                .roundToDouble();
            expect(h.damage[i], closeTo(h.left[i] <= 0 ? h.damage[i] : raw, 1e-6));
            expect(raw, greaterThanOrEqualTo(h.damage[i] - 1e-6));
            checked++;
          }
        }
      }
      expect(checked, greaterThan(4));
    });

    test('고른 1–2장은 그대로 두고 빈 칸만 채운다 — 고른 태그는 약해도 한 번은 친다', () {
      final foes = [
        _f('x', ['Fire'], grade: 6),
        _f('y', ['Fire'], grade: 4),
      ];
      final weak = _f('weak', ['Grass'], atk: 40, move: 'Grass');
      final pool = [
        weak,
        for (var i = 0; i < 6; i++) _f('w$i', ['Water'], atk: 110 + i * 10, move: 'Water'),
        _f('n', ['Normal'], atk: 60),
      ];
      final s = MzSetup(foes: foes);
      expect(bestPlans(pool, s).first.team.map((f) => f.id), isNot(contains('weak')));

      final one = fillTeam([weak], pool, s)!;
      expect(one.team.map((f) => f.id).toList(), hasLength(3));
      expect(one.team.first.id, 'weak');
      expect(one.order, contains(0));
      expect(one.team.skip(1).every((f) => f.id.startsWith('w')), isTrue);

      final two = fillTeam([weak, pool.last], pool, s)!;
      expect(two.team.take(2).map((f) => f.id), ['weak', 'n']);
      expect(two.team, hasLength(3));
      expect(two.order, containsAll([0, 1]));

      // 채울 것이 하나뿐 · 없음 → 있는 만큼만
      expect(fillTeam([weak], [weak, pool[1]], s)!.team.map((f) => f.id), ['weak', 'w0']);
      expect(fillTeam([weak], [weak], s)!.team.map((f) => f.id), ['weak']);
      expect(fillTeam(const [], pool, s), isNull);

      // 2026-12-27 여러 조합: 첫째 = fillTeam, 점수 순, 같은 팀은 한 번, 고른 태그는 늘 들어 있다
      final alts = fillTeams([weak], pool, s, limit: 5);
      expect(alts.length, greaterThan(1));
      expect(alts.first.team.map((f) => f.id), one.team.map((f) => f.id));
      for (var i = 1; i < alts.length; i++) {
        expect(alts[i].score, lessThanOrEqualTo(alts[i - 1].score));
      }
      expect(alts.every((p) => p.team.any((f) => f.id == 'weak')), isTrue);
      expect({
        for (final p in alts) ([for (final f in p.team) f.id]..sort()).join(),
      }, hasLength(alts.length));
      expect(fillTeams([weak, pool[1], pool[2]], pool, s), isEmpty); // 다 고름 = 채울 것 없음

      // 점선 칸 하나만 바꾸기: 그 칸만 다른 태그, 총점 순, 팀에 있던 태그는 후보가 아니다
      final k = 1;
      final opts = slotOptions(one.team, k, const [0], pool, s);
      expect(opts, isNotEmpty);
      for (final (f, p) in opts) {
        expect(one.team.map((t) => t.id), isNot(contains(f.id)));
        expect(p.team[0].id, 'weak');
        expect(p.team.map((t) => t.id), contains(f.id));
        expect(p.attackers, contains(k)); // 후보도 꼭 친다 (예전엔 벤치에 앉아 총피해가 다 같았다)
      }
      expect({for (final (_, p) in opts) p.total}.length, greaterThan(1));
      // 아직 고른 것이 없으면(-1) 팀은 곁에 설 뿐 — 팀에 있던 태그도 후보
      final first = slotOptions(one.team, -1, const [], pool, s);
      expect(first.map((o) => o.$1.id), containsAll(one.team.map((t) => t.id)));
      expect(first.every((o) => o.$2.team.first.id == o.$1.id && o.$2.attackers.contains(0)), isTrue);
      for (var i = 1; i < opts.length; i++) {
        expect(opts[i].$2.score, lessThanOrEqualTo(opts[i - 1].$2.score));
      }
    });

    test('다이 · Z 기술의 위력 · 물리/특수는 바탕 기술 것 (약 표시), 메가는 그대로', () {
      MzMove second(String gimmick) {
        final b = TagBattle.fromJson({
          'stats': {'hp': 100, 'atk': 90, 'def': 70, 'spa': 80, 'spd': 70, 'spe': 60, 'energy': 90},
          'move': {'name': 'Shadow Ball', 'type': 'Ghost', 'category': 'Special', 'ar': 80},
          'move2': {'name': 'Never-Ending Nightmare', 'type': 'Ghost'},
          'gimmick': gimmick,
        })!;
        return fighterOf(
          TagCard(
            id: 'x@KR',
            tagId: 'x',
            game: TagGame.mezastar,
            region: 'KR',
            number: '1',
            name: 'x',
            setIds: const ['s'],
            battle: b,
          ),
        )!.special!;
      }

      final z = second('Z-Move');
      expect((z.ar, z.category, z.guess), (80, 'Special', true));
    });

    test('Z기술 턴엔 공격 룰렛 · 서포트가 없고, 다이맥스는 +100 을 룰렛에 또 더하지 않는다', () {
      final foes = [
        _f('a', ['Grass'], hp: 9000, grade: 5),
      ];
      MzHit first(MzGimmick g, {Map<int, int> roulette = const {}}) => simulate(
        [
          _f('t', ['Fire'], move: 'Fire', hp: 2000, gimmick: g),
          _f('u', ['Fire'], move: 'Fire', hp: 2000),
          _f('v', ['Fire'], move: 'Fire', hp: 2000),
        ],
        MzSetup(foes: foes),
        [0, 1, 0],
        const {0: 0},
        roulette: roulette,
      ).turns.first.ours!;
      final z = first(MzGimmick.zMove, roulette: const {0: 50});
      expect((z.strikes.single!.extra, z.strikes.single!.roulette, z.chance, z.bonus), (mzZPower, 0, 0, 0));
      final d = first(MzGimmick.dynamax);
      expect((d.strikes.single!.extra, d.strikes.single!.roulette - d.bonus), (mzDynaStat, 35));
      expect(first(MzGimmick.dynamax, roulette: const {0: 70}).strikes.single!.roulette - d.bonus, 70);
      expect(mzDynaWheel, [20, 35, 70]);
      expect(mzDynaSeen, containsAll(mzDynaWheel));
    });

    test('메가진화하면 그 포켓몬의 메가 능력치 · 타입 · 룰렛으로 — 그 뒤에 맞는 피해와 스피드도 바뀐다', () {
      final b = TagBattle.fromJson(const {
        'stats': {'hp': 127, 'atk': 75, 'def': 71, 'spa': 66, 'spd': 66, 'spe': 93, 'energy': 100},
        'gimmick': 'Mega Evolution',
        'wheel': [10, 20, 50],
        'move': {'name': 'Hurricane', 'type': 'Flying', 'category': 'Special', 'ar': 110},
        'mega': {
          'types': ['Normal', 'Dragon'],
          'stats': {'hp': 127, 'atk': 75, 'def': 75, 'spa': 123, 'spd': 75, 'spe': 111, 'energy': 118},
          'wheel': [10, 20, 60],
        },
      })!;
      final t = MzFighter(
        id: 't',
        types: const ['Normal', 'Flying'],
        hp: b.hp,
        atk: b.atk,
        def: b.def,
        spa: b.spa,
        spd: b.spd,
        spe: b.spe,
        energy: b.energy,
        gimmick: gimmickOf(b.gimmick),
        wheel: b.wheel,
        mega: b.mega,
        moves: const [MzMove(name: 'Hurricane', type: 'Flying', category: 'Special', ar: 110)],
      );
      final m = t.evolved;
      expect((m.hp, m.spa, m.energy), (127, 123, 118));
      expect(m.types, ['Normal', 'Dragon']);
      expect(m.wheelValues, [10, 20, 60]);
      expect(m.evolved, same(m)); // 두 번 오르지 않는다

      final foe = _f('foe', ['Rock'], hp: 9000, atk: 40, spe: 100, move: 'Dragon', grade: 5);
      final p = simulate(
        [
          t,
          _f('u', ['Fire'], hp: 2000),
        ],
        MzSetup(foes: [foe], foeOrder: const [0]),
        [0, 1, 0],
        const {0: 0},
      );
      // 켠 턴의 순서는 진화 전 스피드(93 < 100), 그다음부터 111
      expect([p.turns.first.usFirst, p.turns.last.usFirst], [false, true]);
      for (final h in [p.turns.first.ours!, p.turns.last.ours!]) {
        expect((h.strikes.single!.off, h.strikes.single!.extra), (123, 57));
      }
      final before = p.turns.first.theirs!.strikes.first!, after = p.turns[1].theirs!.strikes.first!;
      expect((before.defStat, after.defStat), (71, 75));
      expect(after.type, greaterThan(before.type));
      final hi = simulate([t], MzSetup(foes: [foe]), [0], const {0: 0}, wheel: (f) => f.wheelValues.last);
      expect(hi.turns.single.ours!.strikes.single!.roulette - hi.turns.single.ours!.bonus, 60);
    });

    test('메가 자료가 없으면 아는 태그들의 평균만큼 오른 것으로 본다', () {
      final t = _f('t', ['Fire'], gimmick: MzGimmick.mega);
      expect((t.evolved.atk, t.evolved.def, t.evolved.hp), (100 + mzMegaGuess, 100 + mzMegaGuess, t.hp));
      expect(_f('n', ['Fire']).evolved.atk, 100); // 메가 태그가 아니면 그대로
    });

    test('순위: 빨리 이기는 팀 → 총피해 — 조금만 남았어도 더 세게 치는 태그가 마무리한다', () {
      final boss = [
        _f('boss', ['Normal'], hp: 60, atk: 10, grade: 6),
      ];
      final plans = bestPlans(
        [
          // 첫 턴에 거의 다 깎으면 나머지는 누가 쳐도 이긴다 → 센 쪽
          _f('a', ['Fire'], atk: 250),
          for (var i = 0; i < 5; i++) _f('t$i', ['Water'], atk: 60 + i * 20, hp: 400 - i * 60),
        ],
        MzSetup(foes: boss, mode: MzMode.boss),
        limit: 8,
      );
      expect(plans.first.winTurn, 2);
      expect(plans.first.attackers.map((i) => plans.first.team[i].id).toSet(), {'a', 't4'});
      // 준 피해는 남은 HP 로 자르지 않는다
      expect(plans.first.total, greaterThan(60));
      for (var i = 1; i < plans.length; i++) {
        final a = plans[i - 1], b = plans[i];
        if (a.winTurn == b.winTurn && a.foesDown == b.foesDown) {
          expect(a.total, greaterThanOrEqualTo(b.total - 0.5), reason: '$i');
        }
      }
    });

    test('순위: 총피해가 커도 하나도 못 쓰러뜨리면, 쓰러뜨리는 팀이 먼저', () {
      final foes = [
        _f('wall', ['Normal'], hp: 900, atk: 10, grade: 6),
        _f('weak', ['Ghost'], hp: 70, atk: 10, grade: 3),
      ];
      final s = MzSetup(foes: foes);
      // 격투: 벽에게 세지만 고스트에게는 거의 안 통한다 · 악: 고스트를 쓰러뜨린다
      final big = bestForTeam([
        _f('fight', ['Fighting'], move: 'Fighting', atk: 220),
      ], s)!;
      final ko = bestForTeam([
        _f('dark', ['Dark'], move: 'Dark', atk: 100),
      ], s)!;
      expect(big.foesDown, 0);
      expect(ko.foesDown, 1);
      expect(big.total, greaterThan(ko.total));
      expect(ko.score, greaterThan(big.score));
    });

    test('둘이서 룰렛: 두 사람 중 높은 쪽이 둘 다에 걸린다 · 같이 하는 사람의 메가도 켠다', () {
      final boss = [
        _f('boss', ['Normal'], hp: 5000, atk: 10, grade: 6),
      ];
      final me = [
        _f('a', ['Fighting'], move: 'Fighting'),
        _f('b', ['Normal']),
      ];
      final mate = [
        _f('c', ['Fighting'], move: 'Fighting'),
        _f('d', ['Normal']),
      ];
      MzPlan run(Map<int, int> roulette) => simulate(
        me,
        MzSetup(foes: boss, partner: mate, mode: MzMode.duo),
        [0, 1, 0],
        const {},
        mateOrder: const [0, 1, 0],
        roulette: roulette,
      );
      final low = run(const {0: 0}), high = run(const {0: 100});
      expect(high.turns.first.ours!.damage.first, greaterThan(low.turns.first.ours!.damage.first));
      expect(high.turns.first.mate!.damage.first, greaterThan(low.turns.first.mate!.damage.first));
      expect(high.turns.first.theirs!.mateLeft, hasLength(2));
    });

    test('서포트 확률 1/3 → 2/4 → 3/5 · 3 대 3 은 가장 높은 등급이 쓰러지면 끝', () {
      expect([supportChance(0), supportChance(1), supportChance(2)], [1 / 3, 2 / 4, 3 / 5]);
      expect(
        [supportLabel(1 / 3), supportLabel(2 / 4), supportLabel(3 / 5), supportLabel(0)],
        ['1/3', '2/4', '3/5', ''],
      );
      final foes = [
        _f('tough', ['Normal'], hp: 5000, grade: 3),
        _f('boss', ['Fire'], hp: 60, grade: 5),
      ];
      final team = [
        _f('w', ['Water'], move: 'Water', atk: 200),
        _f('g', ['Grass'], move: 'Grass'),
      ];
      final p = simulate(team, MzSetup(foes: foes), [0, 1, 0], const {});
      expect(p.winTurn, 1);
      expect(p.turns, hasLength(1)); // 이기면 판이 끝난다
      expect(p.foeLeft[0], greaterThan(0)); // 낮은 등급은 남아도 이김
      // 서포트: 첫 공격은 1/3
      expect(p.turns.first.ours!.chance, closeTo(1 / 3, 1e-9));
    });

    test('둘이서: 두 사람이 턴마다 친다 · 서포트 없음 · 보스 HP 배수', () {
      final boss = [
        _f('boss', ['Normal'], hp: 2000, atk: 10, grade: 6),
      ];
      final me = [
        _f('a', ['Fighting'], move: 'Fighting'),
        _f('b', ['Normal']),
      ];
      final mate = [
        _f('m1', ['Fighting'], move: 'Fighting'),
        _f('m2', ['Normal']),
      ];
      final duo = bestForTeam(me, MzSetup(foes: boss, mode: MzMode.duo, partner: mate))!;
      expect(duo.turns.every((t) => t.mate != null), isTrue);
      expect(duo.turns.first.ours!.chance, 0);
      final solo = bestForTeam(me, MzSetup(foes: boss, mode: MzMode.boss))!;
      final duoAlone = bestForTeam(me, MzSetup(foes: boss, mode: MzMode.duo))!;
      // 혼자 · 서포트 +10 없음 · HP 2배 → 깎는 비율이 절반보다 작다
      expect(duoAlone.dealt, lessThan(solo.dealt / 2 + 1e-9));
      expect(duo.dealt, greaterThan(duoAlone.dealt));
    });

    test('기록으로 맞추기: 3건부터 중앙값 · 0.4–2.5 로 자름', () {
      expect(calibScale([(0.2, 0.3), (0.2, 0.4)]), 1);
      expect(calibScale([(0.2, 0.3), (0.2, 0.4), (0.2, 0.2)]), closeTo(1.5, 1e-9));
      expect(calibScale([(0.1, 1), (0.1, 1), (0.1, 1)]), 2.5);
    });

    test('한 장만 더 있으면: 없는 태그로 바꾸면 빨리 이기는 것만', () {
      final foes = [
        _f('boss', ['Fire'], hp: 400, grade: 5),
      ];
      final owned = [
        _f('n1', ['Normal']),
        _f('n2', ['Normal'], atk: 90),
        _f('n3', ['Normal'], atk: 80),
      ];
      final all = [
        ...owned,
        _f('water', ['Water'], move: 'Water', atk: 220),
        _f('bug', ['Bug'], move: 'Bug', atk: 20),
      ];
      final ups = upgrades(owned, all, MzSetup(foes: foes));
      expect(ups.map((u) => u.tag.id), contains('water'));
      expect(ups.map((u) => u.tag.id), isNot(contains('bug')));
      expect(ups.first.plan.dealt, greaterThan(ups.first.base.dealt));
    });

    test('한 장만 더: 효과가 비슷하면 낮은 등급부터, 훨씬 나은 것은 그대로 먼저', () {
      final s = MzSetup(
        foes: [
          _f('boss', ['Fire'], hp: 2000, grade: 6),
        ],
      );
      final owned = [
        for (var i = 0; i < 3; i++) _f('n$i', ['Normal'], atk: 80),
      ];
      MzFighter w(String id, int atk, int grade) => _f(id, ['Water'], move: 'Water', atk: atk, grade: grade);
      final near = upgrades(owned, [...owned, w('six', 205, 6), w('four', 200, 4)], s);
      expect(near.map((u) => u.tag.id), ['four', 'six']);
      final far = upgrades(owned, [...owned, w('six', 420, 6), w('four', 150, 4)], s);
      expect(far.first.tag.id, 'six');
      // ★6 이 아무리 많아도 ★5 아래를 본다
      final many = upgrades(owned, [...owned, for (var i = 0; i < 12; i++) w('s$i', 206 + i, 6), w('four', 200, 4)], s);
      expect(many.first.tag.id, 'four');
    });

    test('못 이기면 끝내야 할 상대에게 남은 HP 를 안다', () {
      final team = [
        _f('a', ['Normal'], atk: 60),
      ];
      final p = bestForTeam(
        team,
        MzSetup(
          foes: [
            _f('low', ['Normal'], hp: 10, grade: 3),
            _f('top', ['Normal'], hp: 900, grade: 6),
          ],
        ),
      )!;
      expect(p.winTurn, 0);
      expect(p.topHp, closeTo(p.foeLeft[1] * 900, 1e-6));
    });

    test('두 계획 차이 글 · 덱 JSON · 사진 칸 · 벡터 파일', () {
      final a = MzPlan(
        team: const [],
        turns: const [],
        score: 0,
        foeLeft: const [0.0],
        teamLeft: const [1.0],
        winTurn: 2,
      );
      final b = MzPlan(
        team: const [],
        turns: const [],
        score: 0,
        foeLeft: const [0.5],
        teamLeft: const [0.0],
        winTurn: 3,
      );
      expect(planGap(a, b), ['-1턴', '기절 -1']);
      final foe = [
        _f('foe', ['Normal'], hp: 5000, atk: 10),
      ];
      MzPlan hit(int atk) => simulate(
        [
          _f('a$atk', ['Fire'], atk: atk),
        ],
        MzSetup(foes: foe),
        [0],
        const {},
      );
      final more = hit(200), less = hit(100);
      expect(planGap(more, less), ['총피해 +${more.total - less.total}']);
      final d = MzDeck(
        id: 'd1',
        name: '물 덱',
        tags: const ['x', 'y'],
        foes: const ['f'],
        mode: MzMode.boss,
        at: DateTime(2026, 12, 12),
      );
      final back = MzDeck.fromJson(jsonDecode(jsonEncode(d.toJson())))!;
      expect(
        [back.name, back.tags, back.foes, back.mode],
        [
          '물 덱',
          ['x', 'y'],
          ['f'],
          MzMode.boss,
        ],
      );
      expect(screenSlots(3)[1], (left: 1 / 3, top: 0.0, right: 2 / 3, bottom: 1.0));
      final table = {
        'a': Float32List.fromList([1, 0]),
        'b': Float32List.fromList([0, 1]),
      };
      expect(rankByVector(Float32List.fromList([0.1, 0.9]), table).first.$1, 'b');
      final dec = decodeVectors(encodeVectors('m', table))!;
      expect(dec.model, 'm');
      expect(dec.table['b'], [0, 1]);
    });

    test('필터 세대 · 탄: 도감 번호 → 세대 · JSON 으로 남겼다 되살림', () {
      expect(
        [pokemonGen(25), pokemonGen(150), pokemonGen(152), pokemonGen(888), pokemonGen(1000), pokemonGen(0)],
        [1, 1, 2, 8, 9, 0],
      );
      final f = TagFilter(gens: {1}, sets: {'mz-intl:stardust-1'});
      final back = TagFilter.fromJson(jsonDecode(jsonEncode(f.toJson())));
      expect(back.gens, {1});
      expect(back.sets, {'mz-intl:stardust-1'});
      expect(back.count, 2);
    });

    test('룰렛을 넣으면 그 턴까지는 그대로 · 큰 칸이면 피해가 커진다', () {
      final foes = [
        _f('f1', ['Fire'], hp: 900),
      ];
      final team = [
        _f('a', ['Water'], move: 'Water'),
        _f('b', ['Grass'], move: 'Grass'),
        _f('c', ['Normal']),
      ];
      final s = MzSetup(foes: foes);
      final base = bestForTeam(team, s)!;
      final hi = bestForTeam(team, s, fixed: base.order.take(1).toList(), roulette: {0: 70})!;
      expect(hi.order.first, base.order.first);
      expect(hi.turns.first.ours!.damage.first, greaterThan(base.turns.first.ours!.damage.first));
    });

    test('같은 포켓몬 최대: 1 이면 셋 다 다른 포켓몬 · 2 면 같은 태그 두 장까지', () {
      final foes = [
        _f('f1', ['Fire']),
      ];
      final mine = [
        _f('water', ['Water'], move: 'Water'),
        _f('grass', ['Grass'], move: 'Grass'),
        _f('bug', ['Bug'], move: 'Bug'),
        _f('normal', ['Normal']),
      ];
      for (final p in bestPlans(mine, MzSetup(foes: foes))) {
        expect(p.team.map((f) => f.id).toSet(), hasLength(3));
      }
      final two = bestPlans(mine, MzSetup(foes: foes), same: const MzLimit(maxSame: 2));
      expect(two.first.team.where((f) => f.id == 'water').length, 2);
      for (final p in two) {
        final counts = <String, int>{};
        for (final f in p.team) {
          counts[f.id] = (counts[f.id] ?? 0) + 1;
        }
        expect(counts.values.every((n) => n <= 2), isTrue);
      }
    });

    test('가진 장 수만큼 같은 태그를 두 번 · 내 태그만이면 그보다 많이는 못 쓴다', () {
      final a = _f('water', ['Water']), b = _f('grass', ['Grass']), c = _f('bug', ['Bug']);
      const one = MzLimit(copies: {'water': 1, 'grass': 1}, strict: true);
      const two = MzLimit(copies: {'water': 2, 'grass': 1}, strict: true);
      expect(
        [
          fitsSame([a, a, b], one),
          fitsSame([a, a, b], two),
          fitsSame([a, a, a], two),
        ],
        [false, true, false],
      );
      // 설정이 3마리여도 한 장뿐이면 한 번만
      expect(fitsSame([a, a, b], const MzLimit(maxSame: 3, copies: {'water': 1}, strict: true)), isFalse);
      expect(fitsSame([a, a, b], const MzLimit(maxSame: 2)), isTrue);
      expect(fitsSame([a, b, c], const MzLimit()), isTrue);
      final foes = [
        _f('f1', ['Fire']),
      ];
      final p = bestPlans(
        [
          _f('water', ['Water'], move: 'Water'),
          b,
          c,
        ],
        MzSetup(foes: foes),
        same: two,
      ).first;
      expect(p.team.where((f) => f.id == 'water').length, 2);
    });

    test('카드 상세의 기믹 기술은 기믹을 켠 피해 — 다이맥스가 보통 기술보다 약해 보이지 않는다', () {
      const normal = MzMove(name: 'a', type: 'Normal', category: 'Physical', ar: 120);
      const max = MzMove(name: 'b', type: 'Normal', category: 'Physical', ar: 100, gimmick: true);
      final foe = _f('x', ['Fire']);
      MzFighter me(MzGimmick g) => MzFighter(
        id: 'm',
        types: const ['Normal'],
        hp: 250,
        atk: 130,
        def: 80,
        spa: 80,
        spd: 130,
        spe: 40,
        energy: 120,
        grade: 6,
        gimmick: g,
        wheel: const [],
        species: 'm',
        moves: const [normal, max],
      );
      final d = me(MzGimmick.dynamax);
      expect(gimmickStrike(d, max, foe).damage, greaterThan(gimmickStrike(d, normal, foe).damage));
      expect(gimmickStrike(d, normal, foe).damage, strike(d, normal, foe).damage);
      // Z기술: 룰렛 없이 공격 +60 → 룰렛 20 을 맞힌 보통 공격의 1.2–1.3배쯤
      final z = gimmickStrike(me(MzGimmick.zMove), max, foe);
      expect(z.roulette, 0);
      expect(z.damage / strike(d, max, foe).damage, closeTo(190 / 150, 0.01));
    });

    test('한 번도 안 치는 태그만 다른 조합은 하나로 — 순위마다 싸움이 다르다', () {
      final foes = [
        _f('f1', ['Fire'], hp: 900),
        _f('f2', ['Ground'], hp: 900),
        _f('f3', ['Rock'], hp: 900),
      ];
      final mine = [
        _f('w1', ['Water'], move: 'Water'),
        _f('w2', ['Grass'], move: 'Grass'),
        _f('n1', ['Normal']),
        _f('n2', ['Bug']),
        _f('n3', ['Dark']),
      ];
      final plans = bestPlans(mine, MzSetup(foes: foes), limit: 6);
      expect(plans.length, greaterThan(1));
      expect({for (final p in plans) p.foughtKey}, hasLength(plans.length));
      expect(plans.first.bench, hasLength(1)); // A → B → A 라 셋째는 쉰다
      expect(plans.first.attackers, hasLength(3));
    });

    test('빗나감 · 급소: 그 턴 피해가 0 · 2배, 남은 턴은 다시 고른다', () {
      final foes = [
        _f('foe', ['Grass'], hp: 400),
      ];
      final team = [
        _f('a', ['Fire'], move: 'Fire'),
        _f('b', ['Fire'], move: 'Fire', gimmick: MzGimmick.zMove),
        _f('c', ['Normal']),
      ];
      final s = MzSetup(foes: foes);
      final p = bestForTeam(team, s)!;
      final fixed = p.order.take(1).toList();
      final g = {
        for (final e in p.gimmickTurn.entries)
          if (e.value == 0) 0: e.key,
      };
      MzPlan at(double v) => bestForTeam(team, s, fixed: fixed, fixedGimmick: g, luck: {0: v})!;
      final plain = p.turns.first.ours!, miss = at(0).turns.first.ours!, crit = at(mzCrit).turns.first.ours!;
      expect(miss.missed, isTrue);
      expect((miss.raw(0), miss.left.first), (0.0, 1.0));
      expect(crit.raw(0), closeTo(plain.raw(0) * 2, 1));
      expect(crit.strikes.first!.crit, isTrue);
      // 빗나간 공격도 쓴 기믹 · 피로는 그대로
      expect(at(0).order.first, isNot(at(0).order[1]));
    });

    test('못 끝냈을 때: 남은 턴에 칠 태그를 정해 두고, 쉬는 칸에는 그때 가장 세게 칠 태그를 데려간다', () {
      final foe = _f('foe', ['Grass'], hp: 70);
      final mine = [
        _f('a', ['Fire'], move: 'Fire'),
        _f('b', ['Fire'], move: 'Fire', gimmick: MzGimmick.zMove),
        _f('weak', ['Water'], move: 'Water'),
        _f('z', ['Ghost'], move: 'Fire'),
      ];
      final p = bestPlans(mine, MzSetup(foes: [foe])).first;
      expect(p.winTurn, inInclusiveRange(1, 2));
      final spare = p.spareTurns;
      expect([for (final (b, i) in spare) b.turns[i].turn], [for (var t = p.winTurn + 1; t <= 3; t++) t]);
      // 바로 앞 턴에 친 태그는 쉰다 · 앞 턴까지는 같은 순서
      for (final (b, i) in spare) {
        expect(b.turns[i].ours!.attacker, isNot(b.turns[i - 1].ours!.attacker));
        expect(b.turns[i - 1].ours!.missed, isTrue);
      }
      expect(p.team.map((f) => f.id), isNot(contains('weak')));
      // 3턴에 이기거나 못 이기는 계획에는 남는 턴이 없다
      expect(
        bestPlans(
          mine,
          MzSetup(
            foes: [
              _f('wall', ['Water'], hp: 900),
            ],
          ),
        ).first.spareTurns,
        isEmpty,
      );
    });

    testWidgets('배틀 기록: 가게 · 금액 검사 → 볼 → 잡은 두 마리 중 하나만 사기 → 교환 · 구매함 · 되돌리기', (tester) async {
      final store = UserStore.memory();
      await _pump(tester, const PlayLogScreen(), store);
      expect(find.text('판이 끝나면 여기에 적어 두세요'), findsOneWidget);
      await tester.tap(find.byKey(const Key('play-add')));
      await _settle(tester);
      Future<void> tap(Key k) async {
        await tester.scrollUntilVisible(find.byKey(k), 120, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.byKey(k));
        await _settle(tester);
        await tester.tap(find.byKey(k));
        await _settle(tester);
      }

      await tester.enterText(find.byKey(const Key('play-start')), '1,5OO');
      await tap(const Key('play-save'));
      expect(find.text('숫자만 적어 주세요'), findsOneWidget);
      expect(store.mzPlays, isEmpty);
      await tester.enterText(find.byKey(const Key('play-start')), '1500');

      // 가게: 지역 → 시군구 → 가게
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 900));
      await _settle(tester);
      expect(find.text('가게를 골라 주세요'), findsOneWidget);
      await tester.tap(find.byKey(const Key('play-store')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-area-서울')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-city-강동구')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('shop-이마트 명일점')));
      await _settle(tester);
      expect(find.text('이마트 명일점'), findsOneWidget);
      expect(find.text('가게를 골라 주세요'), findsNothing);

      // 만난 상대 둘 · 노린 것은 그중 하나
      for (final (i, id) in [(0, '001'), (1, '002')]) {
        await tap(ValueKey('play-foe-$i'));
        await tester.tap(find.byKey(ValueKey('mz-pick-mz-intl:1-1-$id')));
        await _settle(tester);
      }
      await tap(const ValueKey('play-target-0'));
      expect(find.byKey(const ValueKey('play-cap-0-catch-0')), findsNothing); // 볼을 고르면 나온다
      await tap(const ValueKey('play-cap-0-ultra'));
      await tap(const ValueKey('play-cap-0-catch-0'));
      await tap(const ValueKey('play-cap-0-catch-1'));
      await tap(const ValueKey('play-cap-0-buy-1'));
      await tester.scrollUntilVisible(
        find.byKey(const Key('play-save')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('3,000'), findsWidgets); // 시작 1500 + 산 한 마리 1500
      await tap(const Key('play-save'));

      final p = store.mzPlays.single, c = p.captures.single;
      expect((p.store, p.startPrice, p.captureSpend), ('이마트 명일점', 1500, 1500));
      expect((c.ball, c.target, c.hitTarget), (MzBall.ultra, 'mz-intl:1-1-001', true));
      expect(
        [for (final x in c.catches!) (mzTagOf(x.tag), x.bought)],
        [('mz-intl:1-1-001', false), ('mz-intl:1-1-002', true)],
      );
      expect(store.tagOwned.map(mzTagOf), ['mz-intl:1-1-002']); // 산 것만 구매함에
      expect(find.byKey(ValueKey('play-row-${p.id}')), findsOneWidget);

      await tester.tap(find.text('실행 취소'));
      await _settle(tester);
      expect(store.mzPlays, isEmpty);
      expect(store.tagOwned, isEmpty);
    });

    testWidgets('배틀 기록: 교환 찬스 → 내준 것은 안 넣고 받은 것만 · 손대지 않은 옛 기록은 그대로', (tester) async {
      const old = MzCapture(
        price: 1500,
        target: 'mz-intl:1-1-001',
        targetGrade: 6,
        ball: MzBall.great,
        got: 'mz-intl:1-1-003@KR',
        gotGrade: 3,
      );
      final store = UserStore.memory()..saveMzPlay(_play('old', DateTime.now(), caps: const [old]));
      await _pump(tester, const PlayLogScreen(), store);
      await tester.tap(find.byKey(const ValueKey('play-row-old')));
      await _settle(tester);
      Future<void> tap(Key k) async {
        await tester.scrollUntilVisible(find.byKey(k), 120, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.byKey(k));
        await _settle(tester);
        await tester.tap(find.byKey(k));
        await _settle(tester);
      }

      await tap(const Key('play-save'));
      expect(store.mzPlay('old')!.captures.single.toJson(), old.toJson());
      expect(store.tagOwned, isEmpty);

      final fresh = UserStore.memory()
        ..saveMzPlay(
          MzPlay(
            id: 'n',
            at: DateTime.now(),
            store: '잠실',
            startPrice: 1500,
            foes: const ['mz-intl:1-1-002'],
            foeGrades: const [4],
          ),
        );
      await _pump(tester, const SizedBox(), fresh);
      await _pump(tester, const PlayLogScreen(), fresh);
      await tester.tap(find.byKey(const ValueKey('play-row-n')));
      await _settle(tester);
      await tap(const ValueKey('play-cap-0-great'));
      await tap(const ValueKey('play-cap-0-catch-0'));
      await tap(const ValueKey('play-cap-0-buy-0'));
      await tap(const ValueKey('play-cap-0-trade'));
      await tap(const ValueKey('play-cap-0-got'));
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-001')));
      await _settle(tester);
      await tap(const Key('play-save'));
      final t = fresh.mzPlay('n')!.captures.single.trade!;
      expect((mzTagOf(t.gave), mzTagOf(t.got), t.done), ('mz-intl:1-1-002', 'mz-intl:1-1-001', true));
      expect(fresh.tagOwned.map(mzTagOf), ['mz-intl:1-1-001']);
    });

    testWidgets('가장 가까운 가게로: 위치 버튼 한 번 · 권한이 없으면 알림', (tester) async {
      final s = mzShops.firstWhere((s) => s.area == '부산');
      placeReader = () async => ((lat: s.lat, lng: s.lng), null);
      await _pump(tester, const PlayEditScreen(), UserStore.memory());
      await tester.tap(find.byKey(const Key('play-near')));
      await _settle(tester);
      expect(find.text(s.name), findsOneWidget);
      await tester.tap(find.byKey(const Key('play-store')));
      await _settle(tester);
      placeReader = () async => (null, PlaceProblem.denied);
      await tester.tap(find.byKey(const Key('shop-near')));
      await _settle(tester);
      expect(find.text('위치 권한이 없어요'), findsOneWidget);
    });

    testWidgets('배틀 추천에서 장 수 바꾸기: 없음 → + 로 구매함 · 한 장 더 → 2장 · 시트는 아래 줄을 피한다', (tester) async {
      final store = UserStore.memory();
      await _pump(tester, const BattleScreen(), store);
      await tester.tap(find.byKey(const ValueKey('battle-foe-0')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('mz-pick-mz-intl:1-1-002')));
      await _settle(tester);
      final tag = tester.widget<BattleTeamCards>(find.byType(BattleTeamCards)).cards[0].tagId;
      // 장 수는 카드를 눌러 나오는 상세에서 (2027-01-02 — 추천 화면의 그림 아래에서 뺐다)
      await tester.tap(find.byKey(const ValueKey('battle-team-0')));
      await _settle(tester);
      final plus = find.byKey(ValueKey('tag-count-plus-$tag'));
      expect(plus, findsNothing); // 안 가진 태그는 구매함부터
      final own = find.byWidgetPredicate((w) => w is TogglePill && w.label == '구매함');
      for (final (n, f) in [(1, own), (2, plus)]) {
        await tester.ensureVisible(f);
        await _settle(tester);
        await tester.tap(f);
        await _settle(tester);
        expect(store.tagCountAll(tag), n);
      }
      expect(find.text('2장'), findsWidgets);
    });

    testWidgets('통계: 이름 앞부분이 같은 가게도 끝까지 보이고 고른 가게만 센다', (tester) async {
      MzPlay at(String id, String shop) =>
          MzPlay(id: id, at: DateTime.now(), store: shop, startPrice: 1500, foes: const [], foeGrades: const []);
      final store = UserStore.memory()
        ..saveMzPlay(at('1', '이마트 명일점'))
        ..saveMzPlay(at('2', '이마트 천호점'))
        ..saveMzPlay(at('3', '이마트 천호점'));
      await _pump(tester, const PlayStatsScreen(), store);
      expect(find.text('4,500원'), findsWidgets);
      Future<void> open() async {
        await tester.tap(find.byKey(const Key('stats-store')));
        await _settle(tester);
      }

      await open();
      expect(find.text('3,000원'), findsOneWidget); // 가게마다 쓴 돈
      await tester.tap(find.byKey(const ValueKey('stats-store-이마트 천호점')));
      await _settle(tester);
      expect(find.text('3,000원'), findsWidgets);
      expect(find.text('4,500원'), findsNothing);
      await open();
      final label = tester.renderObject<RenderParagraph>(find.text('이마트 명일점'));
      expect(label.size.width, greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity)));
      await tester.tap(find.byKey(const ValueKey('stats-store-모든 가게')));
      await _settle(tester);
      expect(find.text('4,500원'), findsWidgets);
    });

    testWidgets('아래 시트는 내비게이션 줄 높이만큼 늘 띄운다', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 150);
      tester.view.viewPadding = const FakeViewPadding(bottom: 150);
      addTearDown(tester.view.reset);
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showGpSheet<void>(
              context,
              builder: (_) => const SizedBox(key: Key('sheet-body'), height: 100, width: double.infinity),
            ),
            child: const Text('열기'),
          ),
        ),
        UserStore.memory(),
      );
      await tester.tap(find.text('열기'));
      await _settle(tester);
      final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(
        tester.getBottomLeft(find.byKey(const Key('sheet-body'))).dy,
        closeTo(screen - 150 / tester.view.devicePixelRatio, 1),
      );
    });

    testWidgets('통계: 판 수 · 쓴 돈 · 볼 · ★6 · 노린 포켓몬', (tester) async {
      final store = UserStore.memory()
        ..saveMzPlay(
          _play(
            'x',
            DateTime.now(),
            foeGrades: [6, 3, 3],
            caps: const [
              MzCapture(price: 1500, target: 'mz-intl:1-1-001', targetGrade: 6, ball: MzBall.great, caught: false),
            ],
          ),
        );
      await _pump(tester, const PlayStatsScreen(), store);
      expect(find.text('3,000원'), findsWidgets);
      expect(find.byKey(const ValueKey('stats-ball-great')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-grade-6')), findsOneWidget);
      expect(find.text('출현 100%'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('stats-grade-6')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('stats-grade-6')));
      await _settle(tester);
      expect(find.text('출현 100%'), findsOneWidget); // 누르면 나온 비율
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('stats-target-mz-intl:1-1-001')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('stats-target-mz-intl:1-1-001')), findsOneWidget);
    });

    testWidgets('QR 지갑: 사진 → QR 자동 틀 → 저장 · 크게 보기 · 지우기 되돌리기 · 서포트 티켓 n탄', (tester) async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      photoPicker = (_) async => Uint8List.fromList(png);
      qrFinder = (_) async => (left: 0.1, top: 0.1, right: 0.9, bottom: 0.9);
      await _pump(tester, const QrWalletScreen(), UserStore.memory());
      expect(find.text('따라큐'), findsOneWidget);
      expect(find.textContaining('2탄'), findsOneWidget);
      // 서포트 티켓: 사진 없이 공식 그림 크게
      await tester.tap(find.byKey(const ValueKey('qr-support-mz-support:KR:1')));
      await _settle(tester);
      expect(find.byType(TicketFullScreen), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await _settle(tester);

      await tester.tap(find.byKey(const Key('qr-account')));
      await _settle(tester);
      await tester.tap(find.text('갤러리'));
      await _settle(tester);
      expect(MzQrStore.instance.has(mzAccountQr), isTrue);
      expect(MzQrStore.instance[mzAccountQr]!.box.left, 0.1);

      await tester.tap(find.byKey(const Key('qr-account')));
      await _settle(tester);
      expect(find.byType(QrFullScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('qr-full-remove')));
      await _settle(tester);
      expect(MzQrStore.instance.has(mzAccountQr), isFalse);
      await tester.tap(find.text('실행 취소'));
      await _settle(tester);
      expect(MzQrStore.instance.has(mzAccountQr), isTrue);

      // 2026-12-26 주인: 넣은 QR 사진도 바로 범위 조정
      expect(find.byKey(const Key('qr-account-crop')), findsOneWidget);
      await tester.tap(find.byKey(const Key('qr-account-crop')));
      await _settle(tester);
      expect(find.byType(PhotoCropScreen), findsOneWidget);
      expect(find.text('QR 범위'), findsOneWidget);
    });

    // 2026-12-26 주인: 태그 하트 3단계 (구매함 · 갖고 싶음과 따로) · 하트 모음 · 배틀 추천 「하트」
    testWidgets('하트: 상세에서 누를 때마다 1 → 2 → 3 → 없음 · 구매함과 같이 · 하트 모음 단계별 수', (tester) async {
      final store = UserStore.memory()..setTagOwned('mz-intl:1-1-001@KR', true);
      store.setTagHeart('mz-intl:1-1-002@KR', 1);
      await _pump(tester, const HeartScreen(), store);
      expect(find.byKey(const ValueKey('heart-level-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('heart-tag-mz-intl:1-1-002')), findsNothing); // 고른 단계는 3
      await tester.tap(find.byKey(const ValueKey('heart-level-1')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('heart-tag-mz-intl:1-1-002')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('heart-tag-mz-intl:1-1-002')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await _settle(tester);
      expect(store.tagHeart('mz-intl:1-1-002@KR'), 2);
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await _settle(tester);
      expect(store.tagHeart('mz-intl:1-1-002@KR'), 0);
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await tester.tap(find.byKey(const ValueKey('tag-heart')));
      await _settle(tester);
      expect(store.tagHeart('mz-intl:1-1-002@KR'), 3);
      // 구매함 · 갖고 싶음은 그대로 따로
      await tester.tap(find.byKey(const ValueKey('tag-want')));
      await _settle(tester);
      expect(store.tagStatus('mz-intl:1-1-002@KR'), CollectStatus.wanted);
      expect(store.tagHeart('mz-intl:1-1-002@KR'), 3);
      expect((store.toJson()['local_state']! as Map)['tag_hearts'], {'mz-intl:1-1-002': 3});
    });

    testWidgets('배틀 추천 「하트」: 하트 지도를 넘기고 고른 것을 기억한다', (tester) async {
      final store =
          _battleStore(mode: 'duo') // 상대는 1-1-001 하나 — 나머지 둘이 내 태그
            ..setTagOwned('mz-intl:1-1-002@KR', true)
            ..setTagOwned('mz-intl:1-1-003@KR', true)
            ..setTagHeart('mz-intl:1-1-003@KR', 3);
      Map<String, int>? sent;
      var pins = <String>[];
      heartPlanner = (m, h, r, s, n, p) async {
        sent = h;
        pins = p;
        return heartPlans(m, h, s, ranks: r, same: n, pins: p, limit: 6);
      };
      await _pump(tester, const BattleScreen(), store, size: const Size(412, 915));
      await tester.tap(find.byKey(const ValueKey('battle-pick-hearts')));
      await _settle(tester);
      expect(store.mzBattle['pick'], 'hearts');
      expect(sent, isNotNull);
      expect(sent!['mz-intl:1-1-003'], 3);
      // 2027-01-02 「이번 판」: 하트 태그를 누르면 꽂히고(하트 수는 그대로) 추천에 꼭 들어간다, 다시 누르면 빠진다
      final pin = find.byKey(const ValueKey('battle-pin-mz-intl:1-1-003'));
      await tester.ensureVisible(pin);
      await tester.tap(pin);
      await _settle(tester);
      expect(store.mzBattle['pins'], ['mz-intl:1-1-003']);
      expect(pins, ['mz-intl:1-1-003']);
      expect(store.tagHeart('mz-intl:1-1-003@KR'), 3);
      await tester.drag(_mainList(), const Offset(0, 3000)); // 맨 위로
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-card-my')));
      await _settle(tester);
      // 빈 칸을 누르면 같은 시트 — 하트 탭에 「이번 판」 묶음, 압정으로 뺀다
      await tester.ensureVisible(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      await tester.drag(_mainList(), const Offset(0, 160)); // 맨 위 줄에 가리지 않게
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('battle-my-0')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-slot-pins')), findsOneWidget);
      expect(find.byKey(const ValueKey('battle-slot-hearts-3')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('battle-slot-pin-mz-intl:1-1-003')));
      await _settle(tester);
      expect(store.mzBattle['pins'], isNull);
      expect(find.byKey(const ValueKey('battle-slot-hearts-3')), findsOneWidget);
      // 전체 탭 = 가진 태그에 리본 · 압정 없음, 고르면 그 칸에
      await tester.tap(find.byKey(const ValueKey('battle-slot-pick-all')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('battle-slot-pin-mz-intl:1-1-003')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('battle-slot-0')));
      await _settle(tester);
      expect((store.mzBattle['my'] as List).first, isNotEmpty);
      expect(tester.takeException(), isNull);
    });

    // 2026-12-26 주인: 위젯은 태그스타 화면만 (앱 화면을 닫지 않고), 뒤로는 바탕 화면, QR 과 배틀 추천을 같이
    testWidgets('태그스타 화면(위젯): 앱 화면 위에 · 또 누르면 기능만 바꿈 · 좁으면 QR 이 덮음 · 뒤로는 앱을 끄지 않고 바탕 화면', (tester) async {
      const ch = MethodChannel('hobbyatlas/widgets');
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
        calls.add(c.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
      late BuildContext base;
      await _pump(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) {
              base = context;
              return const Text('앱 화면');
            },
          ),
        ),
        UserStore.memory(),
      );
      expect(TagstarScreen.show(base, 'cam-camera'), isFalse); // 메자스타 기능이 아니면 앱이 연다
      expect(TagstarScreen.show(base, 'mz-rank'), isTrue);
      await _settle(tester);
      expect(find.byType(RankScreen), findsOneWidget);
      expect(find.byType(QrPane), findsNothing);
      TagstarScreen.show(base, 'mz-battle');
      await _settle(tester);
      expect(find.byType(TagstarScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tagstar-qr')));
      await _settle(tester);
      expect(find.byType(QrPane), findsOneWidget);
      expect(find.byKey(const Key('qr-full-add')), findsOneWidget); // 트레이너 ID 가 아직 없다
      await tester.tap(find.byType(CloseButton));
      await _settle(tester);
      expect(find.byType(QrPane), findsNothing);

      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.byType(TagstarScreen), findsNothing);
      expect(find.text('앱 화면'), findsOneWidget);
      expect(calls, contains('toBack'));
    });

    testWidgets('태그스타 화면(위젯): 넓으면 왼쪽 기능 · 오른쪽 QR 칸, 아래 그림 줄로 서포트 티켓', (tester) async {
      await _pump(tester, const TagstarScreen(), UserStore.memory(), size: const Size(1000, 900));
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(find.byType(QrPane), findsOneWidget);
      expect(find.byKey(const ValueKey('tagstar-qr')), findsNothing);
      expect(find.byType(QrFullScreen), findsOneWidget);
      // 배틀 추천은 왼쪽 칸 너비로 (안에서 또 둘로 나뉘지 않게)
      expect(MediaQuery.sizeOf(tester.element(find.byType(BattleScreen))).width, lessThan(700));
      await tester.tap(find.byKey(const ValueKey('qr-pick-mz-support:KR:1')));
      await _settle(tester);
      expect(find.byType(TicketFullScreen), findsOneWidget);
      expect(find.descendant(of: find.byType(QrPane), matching: find.byType(BackButton)), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tagstar-stats')));
      await _settle(tester);
      expect(find.byType(PlayStatsScreen), findsOneWidget);
      expect(find.byType(TicketFullScreen), findsOneWidget); // 기능을 바꿔도 QR 칸은 그대로
    });
  });
}
