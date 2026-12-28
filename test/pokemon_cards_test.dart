// G-9 포켓몬 카드 도감 (2026-12-28): 지역 · 확장팩 · 카드 칸(구매함 · ♡) · 카드 한 장(다른 지역 판 · 도감) · 도감 수집 탭
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/pokedex.dart';
import 'package:hobby_atlas/data/pokemon_cards.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/g_guide_tab.dart';
import 'package:hobby_atlas/screens/guide/card_guide.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart' show RegionFlag;

import 'layout_test.dart' show fakeLoaders;

final _cards = jsonDecode(File('test/fixtures/pokemon-cards.sample.json').readAsStringSync()) as Map<String, Object?>;
final _dex = jsonDecode(File('test/fixtures/pokedex.sample.json').readAsStringSync()) as Map<String, Object?>;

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
    PokemonCards.reset();
    PokemonCards.source = (file) async => _cards[file];
    Pokedex.reset();
    Pokedex.source = (file) async => _dex[file];
    TagAtlas.source = (file) async => null;
  });

  test('다른 지역 판 열쇠: 한국 그림 주소 · 일본 탄 코드 + 번호', () async {
    final kr = (await PokemonCards.book(CardRegion.kr))!;
    final jp = (await PokemonCards.book(CardRegion.jp))!;
    expect(kr.sets.length, 2);
    expect(kr.cards.first.matchKey, 'SV9#1');
    expect(jp.cards.first.matchKey, 'SV9#1');
    expect((await PokemonCards.book(CardRegion.us))!.cards.first.matchKey, '');
    expect(await PokemonCards.book(CardRegion.tw), isNull); // 파일 없음
    expect((await PokemonCards.all()).length, 3);
  });

  testWidgets('확장팩 → 카드 칸 → 구매함 · ♡ → 카드 한 장 · 다른 지역 판 · 도감', (t) async {
    final store = await _pump(t, CardGuide(loaders: fakeLoaders));
    expect(find.byKey(const ValueKey('card-region-now-KR')), findsOneWidget);
    expect(find.byType(RegionFlag), findsNWidgets(CardRegion.values.length)); // 국기 탭
    expect(find.byKey(const ValueKey('card-kr:BS2025001001')), findsOneWidget);

    // 구매함 · ♡ (칸 위 단추 — 다른 도감 칸과 같은 MarkOverlay: 왼쪽 위 리본 · 왼쪽 아래 ♡)
    Finder marks(String id) =>
        find.descendant(of: find.byKey(ValueKey('card-marks-$id')), matching: find.byType(GestureDetector));
    await t.tap(marks('kr:BS2025001001').first);
    await t.tap(marks('kr:BS2025001025').last);
    await t.pump();
    expect(store.cardOwned, {'kr:BS2025001001'});
    expect(store.cardLiked, {'kr:BS2025001025'});

    // 구매함만
    await t.tap(find.byKey(const ValueKey('card-owned-only')));
    await t.pump();
    expect(find.byKey(const ValueKey('card-kr:BS2025001025')), findsNothing);
    await t.tap(find.byKey(const ValueKey('card-owned-only')));
    await t.pump();

    // 다른 확장팩
    await t.tap(find.byKey(const ValueKey('card-set-kr-2024001')));
    await _frames(t, 2);
    expect(find.byKey(const ValueKey('card-kr:BS2024001001')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('card-set-kr-2025001')));
    await _frames(t, 2);

    // 카드 한 장: 번호 · 다른 지역 판(JP · US 중 JP 만 같은 카드)
    await t.tapAt(t.getCenter(find.byKey(const ValueKey('card-kr:BS2025001001'))));
    await _frames(t);
    expect(find.text('001/100'), findsOneWidget);
    expect(find.byKey(const ValueKey('card-other-JP')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('card-other-JP')));
    await _frames(t, 2);
    expect(find.text('001'), findsOneWidget);

    // 그 포켓몬 도감 (캐터피는 견본에 없어 이름 없이 열린다 — 버튼만 확인)
    expect(find.byKey(const ValueKey('card-pokemon')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('도감 탭: 「포켓몬 카드」 탭 · 가로 줄이 처음', (t) async {
    await _pump(
      t,
      GuideTabScreen(myChannels: const ['gundam', 'pokemon'], onMyChannelsChanged: (_) {}, loaders: fakeLoaders),
    );
    final tab = find.byKey(const ValueKey('main-tab-cards'));
    expect(tab, findsOneWidget);
    await t.ensureVisible(tab);
    await t.tap(tab);
    await _frames(t);
    expect(find.byType(CardGuide), findsOneWidget);
    expect(find.byKey(const ValueKey('card-kr:BS2025001001')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
