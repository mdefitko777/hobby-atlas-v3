// 하트 모양 (lib/logic/heart_style.dart · lib/widgets/hearts.dart · r_heart_style_screen.dart)
// id 읽기 · 쓰기, 「포켓몬」 자동, 태그마다 고른 것이 이김, 기기 기록 · 같이 쓰는 도감 모양, 고르는 화면
import 'dart:typed_data';

import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/net_image_files.dart';
import 'package:hobby_atlas/data/pokemon_names.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/logic/heart_style.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/screens/r_heart_style_screen.dart';
import 'package:hobby_atlas/sync/device_state.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

/// 그림을 받지 않는 캐시 (받는 중으로 남는다)
class _NoNet extends Fake implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => const Stream.empty();
}

void main() {
  group('모양 id', () {
    test('읽고 다시 쓰면 같은 id', () {
      for (final id in [
        'base',
        'c:sky',
        'g:rainbow',
        's:holo',
        's:spade',
        'i:poke-ball',
        'i:strawberry-sweet',
        'p:25:dot',
        'p:133:shiny',
        'p:0:home',
        'p:1025:anim',
        'p:25:shadow:g:sunset',
        'p:0:shadow:c:berry',
        'p:7:shadow:base',
        'bd:8',
        'r:alert-ribbon',
        'm:blizzard-mark',
        't:fire',
      ]) {
        expect(HeartStyle.parse(id)?.id, id, reason: id);
      }
      // 그림자 색을 빼면 기본으로 채운다
      expect(HeartStyle.parse('p:25:shadow')?.id, 'p:25:shadow:base');
      expect(const HeartStyle.pokemon(25, PokeArt.shadow).fill, HeartStyle.base);
    });

    test('깨진 · 모르는 id 는 null', () {
      for (final bad in [
        null,
        '',
        3,
        'c:nope',
        'g:sky',
        'x:1',
        'p:25',
        'p:25:big',
        'p:-1:dot',
        'p:025:dot',
        'p:25:dot:c:sky',
        'p:25:shadow:i:poke-ball',
        'bd:0',
        'bd:08',
        'i:Poke Ball',
        't:Fire',
        'i:${'a' * 90}',
      ]) {
        expect(HeartStyle.parse(bad), isNull, reason: '$bad');
      }
    });

    test('저장 · 동기화해도 되는 id 모양 — 이 버전이 모르는 색도 넘긴다', () {
      expect(heartStyleIdOk('c:new-color'), isTrue);
      expect(heartStyleIdOk('p:25:shadow:g:sunset'), isTrue);
      expect(heartStyleIdOk('c:Sky'), isFalse);
      expect(heartStyleIdOk("c:'; drop"), isFalse);
      expect(heartStyleIdOk('c:${'a' * 80}'), isFalse);
    });

    test('표의 key 는 겹치지 않고 색은 불투명', () {
      for (final list in [heartColors, heartGradients, heartSpecials]) {
        expect({for (final s in list) s.key}.length, list.length);
        for (final s in list) {
          expect(s.colors.every((c) => c >>> 24 == 0xFF), isTrue, reason: s.key);
          expect(s.ko.isNotEmpty && s.zh.isNotEmpty, isTrue);
        }
      }
      expect(heartGradients.every((s) => s.colors.length >= 2), isTrue);
    });
  });

  group('「포켓몬」 자동 · 태그마다 고른 것', () {
    test('자동은 그 태그의 포켓몬, 태그가 없으면 기본 · 그림자는 그 색', () {
      expect(HeartStyle.parse('p:0:dot')!.forDex(25).id, 'p:25:dot');
      expect(HeartStyle.parse('p:0:art')!.forDex(0), HeartStyle.base);
      expect(HeartStyle.parse('p:0:shadow:g:night')!.forDex(143).id, 'p:143:shadow:g:night');
      expect(HeartStyle.parse('p:0:shadow:g:night')!.forDex(0).id, 'g:night');
      // 한 마리로 고른 것은 태그와 상관없이 그대로
      expect(HeartStyle.parse('p:133:dot')!.forDex(25).id, 'p:133:dot');
    });

    test('태그마다 고른 것 → 전체 모양 → 기본', () {
      const tags = {'mz-intl:1-1-001': 'g:sea', 'mz-intl:1-1-002': 'c:nope'};
      expect(heartStyleOf(theme: 'c:berry', tags: tags, tagId: 'mz-intl:1-1-001').id, 'g:sea');
      expect(heartStyleOf(theme: 'c:berry', tags: tags, tagId: 'mz-intl:1-1-009').id, 'c:berry');
      expect(
        heartStyleOf(theme: 'c:berry', tags: tags, tagId: 'mz-intl:1-1-002').id,
        'c:berry',
        reason: '못 읽으면 전체',
      );
      expect(
        heartStyleOf(theme: 'c:berry', tags: tags).id,
        'c:berry',
        reason: '태그가 없는 곳',
      );
      expect(heartStyleOf(theme: 'zz', tags: tags, tagId: 'x'), HeartStyle.base);
      expect(heartStyleOf(theme: null), HeartStyle.base);
      // 전체가 「포켓몬」이면 태그마다 그 포켓몬, 따로 고른 태그는 그것
      const set = HeartStyleSet(theme: 'p:0:dot', tags: {'mz-intl:1-1-001': 'i:poke-ball'});
      expect(set.styleFor(tagId: 'mz-intl:1-1-003', dex: 4).id, 'p:4:dot');
      expect(set.styleFor(tagId: 'mz-intl:1-1-001', dex: 4).id, 'i:poke-ball');
    });

    test('같이 쓰는 도감 모양 읽기 — 태그 id · id 모양만', () {
      final s = HeartStyleSet.parse({
        't': 'g:aurora',
        'tags': {'mz-intl:1-1-001': 'c:sky', 'frienda:1-1-001': 'c:sky', 'mz-intl:1-1-002': 'BAD', 'mz-x': 3},
      })!;
      expect(s.theme, 'g:aurora');
      expect(s.tags, {'mz-intl:1-1-001': 'c:sky'});
      expect(HeartStyleSet.parse({'t': 'BAD'})!.theme, '');
      expect(HeartStyleSet.parse(null), isNull, reason: '서버에 칸이 없다');
      expect(HeartStyleSet.parse(s.toJson()), s);
    });
  });

  group('기기 기록', () {
    test('전체 모양 · 태그마다 → 저장 파일 → 다시 읽기, 기본으로 돌려도 base 로 남는다', () {
      final store = UserStore.memory();
      expect((store.toJson()['local_state']! as Map).containsKey('heart_style'), isFalse, reason: '안 고르면 적지 않는다');
      store
        ..setHeartStyle('g:sunset')
        ..setTagHeartStyle('mz-intl:1-1-001@KR', 'p:25:dot')
        ..setTagHeartStyle('mz-intl:1-1-002@KR', 'bad id');
      final local = store.toJson()['local_state']! as Map;
      expect(local['heart_style'], 'g:sunset');
      expect(local['heart_style_tags'], {'mz-intl:1-1-001': 'p:25:dot'});
      final again = UserStore.memory()..debugLoadJson(store.toJson());
      expect(again.heartStyles.styleFor(tagId: 'mz-intl:1-1-001').id, 'p:25:dot');
      expect(again.heartStyles.styleFor(tagId: 'mz-intl:1-1-009').id, 'g:sunset');

      again
        ..setTagHeartStyle('mz-intl:1-1-001@HK', null)
        ..setHeartStyle('base');
      final after = again.toJson()['local_state']! as Map;
      expect(after['heart_style'], 'base');
      expect(after.containsKey('heart_style_tags'), isFalse);
    });

    test('계정 기기끼리 맞추는 키', () {
      final keys = {for (final s in builtInDeviceSections) s.key: s.kind};
      expect(keys['heart_style'], DeviceSectionKind.value);
      expect(keys['heart_style_tags'], DeviceSectionKind.map);
    });
  });

  group('포켓몬 이름 · 그림', () {
    test('이름 · 번호 검색', () {
      expect(pokemonCount, greaterThanOrEqualTo(1025));
      expect(pokemonName(25), '피카츄');
      expect(pokemonName(25, zh: true), '皮卡丘');
      expect(pokemonName(0), '');
      expect(pokemonSearch('피카').first, 25);
      expect(pokemonSearch('25').first, 25);
      expect(pokemonSearch('#133').first, 133);
      expect(pokemonSearch('eevee').first, 133);
      expect(pokemonSearch('이브이'), contains(133));
      expect(pokemonSearch('').length, pokemonCount);
    });

    test('그림 주소 · 아이템 표', () {
      expect(pokemonArtUrl(25, PokeArt.anim), endsWith('/pokemon/other/showdown/25.gif'));
      expect(pokemonArtUrl(25, PokeArt.shadow), endsWith('/pokemon/25.png'));
      expect(pokeBalls.length, 38);
      expect(pokeBalls.first, ('poke-ball', '몬스터볼', '精灵球'));
      expect(pokeSweets.map((s) => s.$1), contains('strawberry-sweet'));
      expect(pokeBadges.length, greaterThanOrEqualTo(70));
    });

    test('둘레 빈 칸 자르기 — 알파 있는 칸만', () {
      final rgba = Uint8List(4 * 4 * 4);
      rgba[(1 * 4 + 2) * 4 + 3] = 255; // (2, 1)
      rgba[(2 * 4 + 1) * 4 + 3] = 200; // (1, 2)
      rgba[(3 * 4 + 3) * 4 + 3] = 10; // 거의 투명 — 안 센다
      expect(opaqueBounds(rgba, 4, 4), const Rect.fromLTRB(1, 1, 3, 3));
      expect(opaqueBounds(Uint8List(16), 2, 2), isNull);
    });
  });

  group('화면', () {
    setUp(() => NetImageFiles.manager = _NoNet());

    Future<UserStore> pump(WidgetTester tester, Widget child) async {
      final store = UserStore.memory();
      await tester.pumpWidget(
        MarksHost(
          store: store,
          child: MaterialApp(theme: buildGpTheme(), home: child),
        ),
      );
      await tester.pump();
      return store;
    }

    testWidgets('하트 단계는 내 모양으로 — 기본은 포인트 색 ♥, 고르면 그 모양', (tester) async {
      final store = await pump(tester, const Scaffold(body: HeartLevel(2, max: 3)));
      expect(find.byIcon(Icons.favorite), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      store.setHeartStyle('s:star');
      await tester.pump();
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite_border), findsOneWidget, reason: '빈 칸은 늘 ♡');
    });

    Future<void> tapStyle(WidgetTester tester, String key, {bool up = false}) async {
      final f = find.byKey(ValueKey(key));
      if (f.evaluate().isEmpty) {
        await tester.dragUntilVisible(f, find.byType(CustomScrollView), Offset(0, up ? 200 : -200));
      }
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump();
    }

    testWidgets('고르는 화면 — 칸을 누르면 전체 모양, 「포켓몬 그림자」 는 고른 색으로', (tester) async {
      final store = await pump(tester, const HeartStyleScreen());
      await tapStyle(tester, 'heart-style-g:aurora');
      expect(store.heartStyle, 'g:aurora');
      expect(find.byKey(const ValueKey('heart-style-follow')), findsNothing, reason: '전체 모양에는 되돌림이 없다');
      await tapStyle(tester, 'heart-art-shadow');
      await tapStyle(tester, 'heart-fill-c:berry');
      await tapStyle(tester, 'heart-style-auto-1');
      expect(store.heartStyle, 'p:0:shadow:c:berry');
    });

    testWidgets('태그 하나만 — 그 태그에만 적히고, 「전체 모양」 으로 되돌린다', (tester) async {
      const card = TagCard(
        id: 'mz-intl:1-1-001@KR',
        tagId: 'mz-intl:1-1-001',
        game: TagGame.mezastar,
        region: 'KR',
        number: '1-1-001',
        name: '피카츄',
        setIds: [],
        dex: 25,
      );
      final store = await pump(tester, const HeartStyleScreen(tag: card));
      store.setHeartStyle('c:sky');
      await tapStyle(tester, 'heart-style-s:neon');
      expect(store.heartStyle, 'c:sky');
      expect(store.heartStyleTags, {'mz-intl:1-1-001': 's:neon'});
      // 태그면 자동 칸 대신 그 태그의 포켓몬이 맨 앞
      expect(find.byKey(const ValueKey('heart-style-auto-0')), findsNothing);
      await tapStyle(tester, 'heart-style-follow', up: true);
      expect(store.heartStyleTags, isEmpty);
    });
  });
}
