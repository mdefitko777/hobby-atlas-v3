// G-8 포켓몬 도감 (2026-12-28): 도감 표 계산 · 목록(세대 · 검색 · 필터 · ♡) · 상세 네 탭 · 도감 말 · 도감 탭의 「포켓몬 도감」 탭

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/pokedex.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/g_guide_tab.dart';
import 'package:hobby_atlas/screens/guide/pokedex_guide.dart';
import 'package:hobby_atlas/theme.dart';

import 'layout_test.dart' show fakeLoaders;

final _files = jsonDecode(File('test/fixtures/pokedex.sample.json').readAsStringSync()) as Map<String, Object?>;

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<UserStore> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final store = UserStore.memory();
  await t.pumpWidget(
    MaterialApp(
      theme: buildGpTheme(),
      builder: (context, child) => MarksHost(
        store: store,
        child: PaneHost(child: child!),
      ),
      home: Scaffold(body: home),
    ),
  );
  await _frames(t);
  return store;
}

void main() {
  setUp(() {
    Pokedex.reset();
    Pokedex.source = (file) async => _files[file];
    TagAtlas.source = (file) async => null; // 태그 파일 없음 → 수집 탭은 상품만
  });

  group('도감 표', () {
    test('진화 단계 · 갈래 진화 · 상성 · 능력치 · 포획 확률', () async {
      final dex = await Pokedex.load();
      expect(dex.all.length, 9);
      final ivy = dex[2]!;
      expect(ivy.name(DexLang.ko), '이상해풀');
      expect(ivy.name(DexLang.ja), 'フシギソウ');
      expect(ivy.evo['lv'], 16);
      expect(
        [for (final s in dex.chainOf(ivy)) s.map((m) => m.id).toList()],
        [
          [1],
          [2],
          [3],
        ],
      );
      // 이브이 → 샤미드 · 쥬피썬더 · 부스터 (한 단계에 셋)
      final eevee = dex.chainOf(dex[133]!);
      expect(eevee.length, 2);
      expect(eevee[1].map((m) => m.id).toSet(), {134, 135, 136});
      // 풀 · 독: 불꽃 ×2, 풀 ×¼
      expect(dex.damageTo(dex[1]!, 'fire'), 2);
      expect(dex.damageTo(dex[1]!, 'grass'), 0.25);
      expect(dex.damageTo(dex[25]!, 'ground'), 2);
      // 이상해씨 Lv 50: HP 105 · 공격 69 (개체값 31 · 노력치 0)
      expect(dexStat(0, 45, level: 50), 120);
      expect(dexStat(1, 49, level: 50), 69);
      expect(dexStat(1, 49, level: 50, nature: 1.1), 75);
      expect(dexCatchChance(255), closeTo(0.33, 0.02));
      expect(dexCatchChance(45), lessThan(dexCatchChance(255)));
      expect(dex.typeName('grass', DexLang.zh), '草');
      expect(dex.natures(DexLang.ko).length, 25);
    });
  });

  testWidgets('목록: 세대 · 검색 · 필터 · ♡ → 상세 네 탭 · 도감 말 바꾸기', (t) async {
    final store = await _pump(t, PokedexGuide(loaders: fakeLoaders));
    expect(find.byKey(const ValueKey('dex-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('dex-gen-1')), findsOneWidget);

    // 타입 필터: 불꽃 → 부스터만
    await t.tap(find.byKey(const ValueKey('dex-filter')));
    await _frames(t, 3);
    await t.tap(find.byKey(const ValueKey('dex-filter-type-fire')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('dex-filter-apply')));
    await _frames(t, 3);
    expect(find.byKey(const ValueKey('dex-136')), findsOneWidget);
    expect(find.byKey(const ValueKey('dex-1')), findsNothing);
    await t.tap(find.byKey(const ValueKey('dex-filter')));
    await _frames(t, 3);
    await t.tap(find.text('초기화'));
    await _frames(t, 3);

    // 검색: 번호 · 다른 말 이름
    await t.tap(find.byKey(const ValueKey('dex-search-toggle')));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('dex-search')).last, 'pikachu');
    await t.pump();
    expect(find.byKey(const ValueKey('dex-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('dex-1')), findsNothing);
    await t.tap(find.byIcon(Icons.close).first);
    await t.pump();

    // 상세
    await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('dex-1'))) + const Offset(40, 30)); // 그림 위 (♡ 가 아닌 곳)
    await _frames(t);
    expect(find.text('이상해씨'), findsWidgets);
    expect(find.byKey(const ValueKey('dex-story')), findsOneWidget);
    expect(find.byKey(const ValueKey('dex-evo-2')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dex-like')));
    await t.pump();
    expect(store.dexLiked, {1});

    await t.tap(find.byKey(const ValueKey('dex-tab-1')));
    await _frames(t, 3);
    expect(find.byKey(const ValueKey('dex-total')), findsOneWidget);
    expect(find.text('318'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('dex-moves')));
    await _frames(t, 3);
    expect(find.text('기술'), findsWidgets);
    await t.tapAt(const Offset(10, 10));
    await _frames(t, 3);

    await t.tap(find.byKey(const ValueKey('dex-tab-2')));
    await _frames(t, 3);
    expect(find.byKey(const ValueKey('dex-where')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('dex-tab-3')));
    await _frames(t, 3);

    // 도감 말 → 日本語: 이름이 일본어로
    await t.tap(find.byKey(const ValueKey('dex-lang')));
    await _frames(t, 2);
    await t.tap(find.byKey(const ValueKey('dex-lang-ja')).last);
    await _frames(t, 2);
    expect(store.dexLang, 'ja');
    expect(find.text('フシギダネ'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('도감 탭: 포켓몬 뒤 「포켓몬 도감」 탭 → 이 자리에 1~1025 도감', (t) async {
    await _pump(
      t,
      GuideTabScreen(myChannels: const ['gundam', 'pokemon'], onMyChannelsChanged: (_) {}, loaders: fakeLoaders),
    );
    final tab = find.byKey(const ValueKey('main-tab-pokedex'));
    expect(tab, findsOneWidget);
    await t.ensureVisible(tab);
    await t.tap(tab);
    await _frames(t);
    expect(find.byType(PokedexGuide), findsOneWidget);
    expect(find.byKey(const ValueKey('dex-25')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('main-tab-gundam')));
    await t.tap(find.byKey(const ValueKey('main-tab-gundam')));
    await _frames(t);
    expect(find.byType(PokedexGuide), findsNothing);
    expect(t.takeException(), isNull);
  });
}
