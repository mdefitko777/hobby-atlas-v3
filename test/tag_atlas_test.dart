// 메자스타 · 프렌다 태그 도감 — 데이터 매핑(작은 fixtures) · 검색 · 좋아요 · 구매함 저장 · 화면 · 컬렉션
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/blob_store.dart';
import 'package:hobby_atlas/data/frienda_images.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/logic/frienda_page.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/b_search_screen.dart';
import 'package:hobby_atlas/screens/f_collection_screen.dart';
import 'package:hobby_atlas/screens/r_mezastar_screen.dart';
import 'package:hobby_atlas/sync/device_state.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/widgets.dart';

import 'layout_test.dart' show fakeLoaders;

Object? _fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync());

final _files = {
  mezastarIntlFile: _fixture('mezastar-intl.sample.json'),
  mezastarJpFile: _fixture('mezastar-jp.sample.json'),
  friendaFile: _fixture('pokemon-frienda.sample.json'),
};

TagRegion _region(String id) => mezastarRegions.firstWhere((r) => r.id == id);

/// 화면 테스트용: 인터넷 그림 주소를 지운다 (테스트에서 네트워크 그림을 받지 않게). 태그 리스트(checklist)도 —
/// [lists] 면 지우지 않고 없는 앱 그림 경로로 바꾼다 (자리표시로 그려진다)
Object? _noImages(Object? v, {bool lists = false}) => switch (v) {
  final Map<String, Object?> m => {
    for (final e in m.entries)
      if (e.key.startsWith('checklist') ? lists : !e.key.startsWith('img') && e.key != 'dex')
        e.key: e.key.startsWith('checklist') ? _localList(e.value) : _noImages(e.value, lists: lists),
  },
  final List<Object?> l => [for (final x in l) _noImages(x, lists: lists)],
  _ => v,
};

Object? _localList(Object? v) => switch (v) {
  final String s => 'assets/test/${s.split('/').last}',
  final List<Object?> l => [for (final x in l) _localList(x)],
  _ => v,
};

/// 공식 페이지 모양만 흉내 낸 짧은 HTML (실제 페이지는 저장소에 넣지 않는다)
String _friendaHtml(String section, List<(String no, String file)> items) =>
    '<html><body><section class="x" id="$section"><h3>トレジャー</h3><ul>'
    '${items.map((i) => '<li class="grid__item is-vertical"><a href="#" data-img="img/${i.$2}.webp"><img src="img/${i.$2}_thumb.webp" alt=""></a><p>${i.$1}</p><p>이름</p></li>').join()}'
    '</ul></section></body></html>';

/// 지역 KR ▾ 를 열고 고르기
Future<void> _region_(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const ValueKey('tag-region')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('tag-region-$id')));
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, Widget home, UserStore store, {Size size = const Size(390, 844)}) async {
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
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  group('매핑', () {
    test('메자스타 한국: 한국 인쇄만 · 한국어 이름 · 번호 · 등급 · 썸네일', () {
      final b = parseMezastar(_files[mezastarIntlFile], _region('KR'));
      expect(b.cards.map((c) => c.id), [
        'mz-intl:R-1-1@KR:stardust-1',
        'mz-intl:1-1-001@KR',
        'mz-intl:1-1-002@KR',
        'mz-intl:1-1-003@KR',
      ]);
      expect(b.sets.map((s) => s.id), ['mz-intl:stardust-1']); // 한국에 안 나온 탄 · 프로모는 없음
      expect(b.sets.single.name, '스타더스트 1탄');
      expect(b.sets.single.date, '2026-04-13');
      expect(b.defaultSet, 'mz-intl:stardust-1');
      final mewtwo = b.cards[1];
      expect(mewtwo.name, '뮤츠');
      expect(mewtwo.local, '뮤츠');
      expect(mewtwo.number, '1-1-001');
      expect(mewtwo.grade, 6);
      expect(mewtwo.badge, '★6');
      expect(mewtwo.rarityLabel, '슈퍼스타');
      expect(mewtwo.types, ['Psychic']);
      expect(mewtwo.image, startsWith('https://pokemontagstar.co.kr/'));
      // 크게 볼 그림 = 앞 · 뒤 (썸네일 아님) + 공식 팝업 주소
      expect(mewtwo.large, [
        'https://pokemontagstar.co.kr/data/goodsImages/17760475689.png',
        'https://pokemontagstar.co.kr/data/goodsImages/177604756810.png',
      ]);
      expect(mewtwo.url, 'https://pokemontagstar.co.kr/kr/sub/stage_pop.php?idx=176');
      expect(b.cards.first.rarity, 'regular');
    });

    test('메자스타 대만 · 홍콩: 지역 이름 · 인쇄별 탄 · 프로모 코드', () {
      final tw = parseMezastar(_files[mezastarIntlFile], _region('TW'));
      expect(tw.sets.map((s) => s.name), ['스타더스트 1탄', '스타더스트 3탄']);
      expect(tw.sets.last.local, '星塵第３彈');
      expect(tw.defaultSet, 'mz-intl:stardust-3');
      // 같은 피카츄(R-1-1)가 탄마다 다른 인쇄
      expect(tw.inSet('mz-intl:stardust-3').map((c) => c.id), contains('mz-intl:R-1-1@TC:stardust-3'));
      expect(tw.inSet('mz-intl:stardust-1').map((c) => c.id), isNot(contains('mz-intl:R-1-1@TC:stardust-3')));
      expect(tw.cards.firstWhere((c) => c.id == 'mz-intl:1-1-001@TC').local, '超夢');

      final hk = parseMezastar(_files[mezastarIntlFile], _region('HK'));
      final promo = hk.cards.firstWhere((c) => c.id == 'mz-intl:P-B-001@EN');
      expect(promo.number, 'P (B-001)');
      expect(promo.badge, '프로모');
      expect(promo.name, '세레비');
      expect(promo.image, contains('official-artwork/251.png')); // 그림 없는 인쇄 = 도감 번호 그림
      expect(hk.set('mz-intl:promo')!.extra, isTrue);
      expect(hk.defaultSet, 'mz-intl:stardust-3'); // 프로모가 아닌 가장 새 탄
    });

    test('메자스타 일본: 같은 번호의 다른 판 · 프로모 번호 · 탄 이름', () {
      final jp = parseMezastar(_files[mezastarJpFile], _region('JP'));
      final pika = jp.cards.where((c) => c.tagId == 'mz-jp:1-056').toList();
      expect(pika.length, 2);
      expect(pika.last.variant, 'Get in Battle Free Trial Special Edition');
      expect(pika.first.image, endsWith('1-056_thumb.png'));
      expect(jp.cards.firstWhere((c) => c.tagId == 'mz-jp:P-001').number, 'P-001');
      expect(jp.sets.map((s) => s.name), ['1탄', '고저스스타 5탄', '프로모 태그']);
      expect(jp.sets.first.local, '1弾');
      expect(jp.defaultSet, 'mz-jp:gorgeousstar-5');
    });

    test('메자스타 일본: 탄 이름 중국어 — 데이터 names.zh 먼저, 없으면 「<시리즈>第N弹」 (영어로 섞이지 않게)', () {
      final jp = parseMezastar(_files[mezastarJpFile], _region('JP'));
      expect(jp.sets.map((s) => s.nameZh), ['第1弹', '华丽之星第5弹', '']);
      final root = jsonDecode(jsonEncode(_files[mezastarJpFile])) as Map<String, Object?>;
      for (final s in (root['sets']! as List).cast<Map<String, Object?>>()) {
        if (s['id'] == 'mz-jp:gorgeousstar-5') (s['names']! as Map)['zh'] = '华丽星星5弹';
      }
      expect(parseMezastar(root, _region('JP')).set('mz-jp:gorgeousstar-5')!.nameZh, '华丽星星5弹');
    });

    test('프렌다: 픽 id · 한국어 탄 이름 · 최신 탄 · 등급', () {
      final f = parseFrienda(_files[friendaFile]);
      expect(f.cards.length, 6);
      expect(f.defaultSet, 'frienda:xt2');
      expect(f.sets.map((s) => s.name), ['1탄', '엑스트레저 2탄', '스페셜 프렌다 픽']);
      expect(f.sets.last.extra, isTrue);
      final c = f.cards.first;
      expect(c.id, 'frienda:1-1-001');
      expect(c.name, '코라이돈');
      expect(c.local, 'コライドン');
      expect(c.rarityLabel, '슈퍼 트레저');
      expect(c.badge, '★5');
      expect(c.image, contains('official-artwork/1007.png'));
      expect(f.cards.last.number, 'P-130');
    });
  });

  test('태그 리스트: 그 지역 release 것만 · 한국 한 장 · 홍콩 앞 · 뒤 · 대만 PDF · 저장 파일 이름', () {
    TagSet set(String region, String id) => parseMezastar(_files[_region(region).file], _region(region)).set(id)!;
    final kr = set('KR', 'mz-intl:stardust-1');
    expect(kr.listImages, ['https://pokemontagstar.co.kr/data/bbsData/17760382731.jpg']);
    expect(kr.listPdf, '');
    final hk = set('HK', 'mz-intl:stardust-3');
    expect(hk.listImages, hasLength(2)); // checklist_imgs 앞 · 뒤 (checklist 는 그 첫 장이라 겹치지 않는다)
    expect(hk.listImages.last, endsWith('sd3_checklist_back.jpg'));
    // 홍콩 1탄은 리스트가 없다 — 한국 · 대만 것을 빌려 오지 않는다 (번호 · 태그가 다름)
    expect(set('HK', 'mz-intl:stardust-1').hasList, isFalse);
    final tw = set('TW', 'mz-intl:stardust-1');
    expect(tw.listImages, isEmpty);
    expect(tw.listPdf, endsWith('.pdf'));
    expect(parseMezastar(_files[mezastarJpFile], _region('JP')).sets.where((s) => s.hasList), isEmpty);
    expect(parseFrienda(_files[friendaFile]).sets.where((s) => s.hasList), isEmpty);

    expect(tagListFiles(kr, '스타더스트 1탄 태그리스트'), [
      (
        url: 'https://pokemontagstar.co.kr/data/bbsData/17760382731.jpg',
        name: '스타더스트 1탄 태그리스트.jpg',
        mime: 'image/jpeg',
      ),
    ]);
    expect(tagListFiles(hk, 'A/B: "3"? 태그리스트').map((f) => f.name), ['A B 3 태그리스트 1.jpg', 'A B 3 태그리스트 2.jpg']);
    final pdf = tagListFiles(tw, '1탄 태그리스트').single;
    expect((pdf.name, pdf.mime), ('1탄 태그리스트.pdf', 'application/pdf'));
    expect(tagListFiles(const TagSet(id: 'x', name: 'x'), 'x'), isEmpty);
  });

  test('서포트 포켓몬 티켓 — 지금 · 이전 묶음, 한국판에만', () {
    final root = Map<String, Object?>.from(_files[mezastarIntlFile]! as Map)
      ..['support_tickets'] = [
        {'id': 'mz-support:KR:a', 'region': 'KR', 'name': '창파나이트', 'image': 'https://x/a.jpg', 'status': 'current'},
        {
          'id': 'mz-support:KR:dex9',
          'region': 'KR',
          'name': '거북왕',
          'move': '하이드로펌프',
          'type': 'Water',
          'dex': 9,
          'status': 'past',
        },
      ];
    final kr = parseMezastar(root, _region('KR'));
    expect(kr.set('mz-support:current')?.name, '서포트 포켓몬 티켓');
    expect(kr.inSet('mz-support:current').map((c) => c.name), ['창파나이트']);
    final past = kr.inSet('mz-support:retired').single;
    expect(past.local, '하이드로펌프');
    expect(past.types, ['Water']);
    expect(past.image, dexArtwork(9)); // 공식 그림이 없어 포켓몬 공식 아트워크
    expect(past.variant, startsWith('이전 탄'));
    expect(parseMezastar(root, _region('TW')).set('mz-support:current'), isNull);
  });

  group('검색', () {
    final books = [
      for (final r in mezastarRegions) parseMezastar(_files[r.file], r),
      parseFrienda(_files[friendaFile]),
    ];

    test('이름 (한국어 · 일본어 · 영어) · 번호', () {
      expect(searchTags(books, '뮤츠').map((c) => c.region), ['KR', 'HK', 'TW']);
      expect(searchTags(books, 'Mewtwo').length, 3);
      expect(searchTags(books, 'ミュウツー').length, 3);
      expect(searchTags(books, '4-5-001').single.id, 'mz-jp:4-5-001@JA');
      expect(searchTags(books, '코라이돈').single.game, TagGame.frienda);
      expect(searchTags(books, '없는이름'), isEmpty);
    });

    test('게임 이름: 그 게임 안에서만 · 이름만 쓰면 입구', () {
      expect(gameInQuery('메자스타'), (TagGame.mezastar, ''));
      expect(gameInQuery('MEZASTAR'), (TagGame.mezastar, ''));
      expect(gameInQuery('メザスタ'), (TagGame.mezastar, ''));
      expect(gameInQuery('tagstar'), (TagGame.mezastar, ''));
      expect(gameInQuery('프렌다'), (TagGame.frienda, ''));
      expect(gameInQuery('frienda'), (TagGame.frienda, ''));
      expect(gameInQuery('フレンダ'), (TagGame.frienda, ''));
      expect(gameInQuery('피카츄'), isNull);
      expect(searchTags(books, '메자스타'), isEmpty);
      expect(searchTags(books, '프렌다 코라이돈').single.id, 'frienda:1-1-001');
      expect(searchTags(books, '메자스타 자시안').map((c) => c.game).toSet(), {TagGame.mezastar});
    });
  });

  group('좋아요 · 구매함 저장', () {
    test('UserStore: tag_owned 가 local_state 에 · 저장 파일에서 돌아온다', () {
      final a = UserStore.memory()..setTagOwned('mz-intl:1-1-001@KR', true);
      a.setTagOwned('frienda:1-1-001', true);
      a.setTagOwned('frienda:1-1-001', false);
      final json = a.toJson();
      expect((json['local_state']! as Map)['tag_owned'], ['mz-intl:1-1-001@KR']);
      final b = UserStore.memory()..debugLoadJson(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
      expect(b.tagOwned, {'mz-intl:1-1-001@KR'});
    });

    test('상품과 같은 규칙: 상태 하나 · 구매함을 켜면 좋아요에서 빠진다 · 끄는 쪽은 그 상태일 때만', () {
      const id = 'frienda:1-1-001';
      final s = UserStore.memory();
      var changes = 0;
      s.addListener(() => changes++);
      expect(s.tagStatus(id), CollectStatus.none);
      s.setTagMark(id, liked: true);
      expect(s.tagStatus(id), CollectStatus.wanted);
      expect(s.tagLiked, {id});
      s.setTagMark(id, owned: true); // 좋아요 → 구매함
      expect(s.tagStatus(id), CollectStatus.owned);
      expect(s.tagLiked, isEmpty);
      expect(s.tagOwned, {id});
      s.setTagMark(id, liked: false); // 좋아요가 아니니 그대로
      expect(s.tagStatus(id), CollectStatus.owned);
      s.setTagMark(id, liked: true); // 구매함 → 좋아요로 옮김
      expect(s.tagStatus(id), CollectStatus.wanted);
      expect(s.tagOwned, isEmpty);
      s.setTagMark(id, liked: false);
      expect(s.tagStatus(id), CollectStatus.none);
      expect([s.tagLiked, s.tagOwned], [isEmpty, isEmpty]);
      final before = changes;
      s.setTagMark(id, owned: false); // 바뀐 게 없으면 알리지 않는다
      expect(changes, before);
      s.setTagStatus(id, CollectStatus.owned); // 되돌리기 길
      expect(s.tagStatus(id), CollectStatus.owned);
      // 두 기기에서 따로 켜 둘 다 든 것 → 구매함이 이기고, 다음에 누르면 하나로 정리
      s.tagLiked.add(id);
      expect(s.tagStatus(id), CollectStatus.owned);
      expect(likedOnlyTags(s.tagLiked, s.tagOwned), isEmpty);
      s.setTagMark(id, owned: true);
      expect(s.tagLiked, isEmpty);
    });

    test('tag_liked: 저장 파일 왕복 · 옛 파일(tag_owned 만)도 그대로 · payload 밖', () {
      final a = UserStore.memory()
        ..setTagMark('mz-intl:1-1-001@KR', liked: true)
        ..setTagMark('frienda:1-1-001', owned: true);
      final json = a.toJson();
      final local = json['local_state']! as Map;
      expect(local['tag_liked'], ['mz-intl:1-1-001@KR']);
      expect(local['tag_owned'], ['frienda:1-1-001']);
      // 옛 앱과 같이 쓰는 payload · 수집 기록에는 없다
      expect(jsonEncode(json['collection']), isNot(contains('mz-intl')));
      expect(jsonEncode(json['payload_extra']), isNot(contains('tag_')));
      final again = UserStore.memory()..debugLoadJson(jsonDecode(jsonEncode(json)));
      expect(again.tagLiked, {'mz-intl:1-1-001@KR'});
      expect(again.tagOwned, {'frienda:1-1-001'});

      // 이 기능 전 저장 파일 (tag_liked 없음) → 구매함 그대로, 좋아요 없음
      final old = UserStore.memory()
        ..debugLoadJson({
          'schema': 1,
          'local_state': {
            'tag_owned': ['frienda:1-1-001'],
          },
        });
      expect(old.tagStatus('frienda:1-1-001'), CollectStatus.owned);
      expect(old.tagLiked, isEmpty);
    });

    test('기기 기록 동기화: tag_liked 도 tag_owned 처럼 순서 없는 모음으로 맞춘다', () {
      final s = builtInDeviceSections.where((s) => s.key == 'tag_liked').single;
      final o = builtInDeviceSections.where((s) => s.key == 'tag_owned').single;
      expect(s.kind, o.kind);
    });

    test('BlobStore: / 가 든 키 (aux_atlas/…) 도 쓰고 읽는다', () async {
      final dir = await Directory.systemTemp.createTemp('blob_tag_');
      addTearDown(() => dir.delete(recursive: true));
      BlobStore.debugDirectory = dir;
      expect(await BlobStore.write('aux_$mezastarJpFile', '{"a":1}'), isTrue);
      expect(await BlobStore.read('aux_$mezastarJpFile'), '{"a":1}');
      expect(dir.listSync().whereType<Directory>(), isEmpty); // 하위 폴더를 만들지 않는다
      await BlobStore.delete('aux_$mezastarJpFile');
      expect(await BlobStore.read('aux_$mezastarJpFile'), isNull);
    });
  });

  group('프렌다 그림 (기기에서 공식 페이지 읽기)', () {
    test('탄 페이지: 인쇄 번호 → id (전각 · ★ → S) · 원더 · 스페셜: 그림 이름 → id', () {
      final set = friendaPageImages(
        _friendaHtml('friendapick', [('1-1-001', '1-1-001_kira'), ('１-１-００２★', '1-1-002s'), ('なし', 'x')]),
        Uri.parse('https://pokemonfrienda.com/new/1.html'),
      );
      expect(set.keys, ['frienda:1-1-001', 'frienda:1-1-002S']);
      expect(set['frienda:1-1-001']!.full, 'https://pokemonfrienda.com/new/img/1-1-001_kira.webp');
      expect(set['frienda:1-1-001']!.thumb, 'https://pokemonfrienda.com/new/img/1-1-001_kira_thumb.webp');
      final special = friendaPageImages(
        _friendaHtml('specialfriendapick', [('P', 'p53-ab12'), ('W', '3-2-W01')]),
        Uri.parse('https://pokemonfrienda.com/new/special/'),
      );
      expect(special.keys, ['frienda:P-053', 'frienda:3-2-W01']);
      expect(friendaPageImages('<html></html>', Uri.parse('https://pokemonfrienda.com/')), isEmpty);
    });
  });

  group('화면', () {
    setUp(() {
      TagAtlas.source = (file) async => _noImages(_files[file]);
      FriendaImages.instance.debugReset();
      FriendaImages.fetch = (_) async => null; // 기본: 인터넷 없음 → 공식 아트워크
    });

    testWidgets('도감 탭 안 (embedded): 위 줄 없이 같은 칸 · 지역 KR ▾ · 찾기는 맨 위 🔍 (2026-12-28 대개편 §4)', (tester) async {
      await _pump(
        tester,
        const Scaffold(
          body: TagAtlasScreen(game: TagGame.mezastar, region: 'KR', embedded: true),
        ),
        UserStore.memory(),
      );
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(TagCell), findsNWidgets(4));
      expect(find.byKey(const ValueKey('tag-region-now-KR')), findsOneWidget);
      expect(find.byKey(const ValueKey('tag-search-toggle')), findsNothing, reason: '도감 탭 안에선 맨 위 🔍 하나');
      expect(tester.takeException(), isNull);
    });

    testWidgets('도감: 찾기가 칸을 거르고 · 칸 위 리본 = 구매함 · ♡ = 좋아요 · 칸 누르기 = 상세', (tester) async {
      final store = UserStore.memory();
      await _pump(tester, const TagAtlasScreen(game: TagGame.mezastar, region: 'KR'), store);
      expect(find.byType(TagCell), findsNWidgets(4)); // 스타더스트 1탄 (한국)
      expect(find.textContaining('수집'), findsNothing); // 도감 화면에 수집 n / m 없음 (2026-11-20)
      expect(find.byType(AccentBar), findsNothing);
      expect(find.byType(MarkOverlay), findsNWidgets(4)); // 상품 도감 칸과 같은 빠른 버튼

      expect(find.byType(TextField), findsNothing, reason: '검색창은 🔍 뒤에 (홈과 같은 줄)');
      expect(find.byKey(const ValueKey('tag-region-now-KR')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tag-search-toggle')));
      await _settle(tester);
      await tester.enterText(find.byType(TextField), '뮤츠');
      await _settle(tester);
      expect(find.byType(TagCell), findsOneWidget);
      expect(find.text('1-1-001'), findsOneWidget);
      TagCell cell() => tester.widget<TagCell>(find.byType(TagCell));
      final quick = find.descendant(of: find.byType(MarkOverlay), matching: find.byType(GestureDetector));

      // 칸 누르기 = 상세만 (옛날처럼 켜지지 않는다)
      await tester.tap(find.descendant(of: find.byType(TagCell), matching: find.text('뮤츠')));
      await _settle(tester);
      expect(store.tagOwned, isEmpty);
      expect(find.widgetWithText(TogglePill, '갖고 싶음'), findsOneWidget);
      expect(find.widgetWithText(TogglePill, '구매함'), findsOneWidget);
      await tester.tap(find.widgetWithText(TogglePill, '갖고 싶음')); // R-6a
      await _settle(tester);
      expect(store.tagStatus('mz-intl:1-1-001@KR'), CollectStatus.wanted);
      expect(tester.widget<TogglePill>(find.widgetWithText(TogglePill, '갖고 싶음')).active, isTrue);
      await tester.tapAt(const Offset(195, 40)); // 시트 닫기
      await _settle(tester);
      expect(cell().liked, isTrue);
      expect(tester.widget<TierCell>(find.byType(TierCell)).tier, CellTier.liked); // 컬러
      expect(store.tagOwned, isEmpty); // 좋아요는 구매함이 아니다

      await tester.tap(quick.first); // 리본 → 구매함 (좋아요에서 빠짐)
      await _settle(tester);
      expect(store.tagOwned, {'mz-intl:1-1-001@KR'});
      expect(store.tagLiked, isEmpty);
      expect(cell().owned, isTrue);
      expect(tester.widget<TierCell>(find.byType(TierCell)).tier, CellTier.owned); // + 민트 테두리
      expect(find.text('「뮤츠」 구매함에 넣었어요'), findsOneWidget);

      await tester.tap(quick.last); // ♡ → 구매함에서 좋아요로 옮김
      await _settle(tester);
      expect(store.tagStatus('mz-intl:1-1-001@KR'), CollectStatus.wanted);
      expect(find.text('「뮤츠」 구매함 → 갖고 싶음으로 옮겼어요'), findsOneWidget);
      await tester.tap(find.text('실행 취소'));
      await _settle(tester);
      expect(store.tagStatus('mz-intl:1-1-001@KR'), CollectStatus.owned);

      // 지역 → 대만 (가장 새 탄 = 스타더스트 3탄)
      await tester.tap(find.byKey(const ValueKey('tag-search-toggle'))); // ✕ = 닫고 지우기 → 지역 탭이 돌아온다
      await _settle(tester);
      expect(find.byType(TextField), findsNothing);
      await _region_(tester, 'TW');
      await _settle(tester);
      expect(find.text('루기아'), findsOneWidget);
      expect(find.text('MEZASTAR TW'), findsOneWidget); // 앱 바 = 게임 · 지역만
      expect(tester.takeException(), isNull);
    });

    testWidgets('태그 시트: 그림을 누르면 앞 · 뒤 크게 보기 · 공식 페이지 버튼', (tester) async {
      // 인터넷 그림 대신 없는 앱 그림 경로 (자리표시로 그려진다)
      Object? local(Object? v) => switch (v) {
        final Map<String, Object?> m => {
          for (final e in m.entries) e.key: e.key.startsWith('img') ? 'assets/test/${e.key}.png' : local(e.value),
        },
        final List<Object?> l => [for (final x in l) local(x)],
        _ => v,
      };
      TagAtlas.source = (file) async => local(_files[file]);
      final store = UserStore.memory();
      await _pump(tester, const TagAtlasScreen(game: TagGame.mezastar, region: 'KR'), store);
      await tester.tap(find.byType(TagCell).at(1), warnIfMissed: false); // 가운데 = 상세 (빠른 버튼 밖)
      await _settle(tester);
      expect(find.byTooltip('공식 페이지'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tag-image')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('image-viewer')), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget); // 앞 · 뒤
      await tester.drag(find.byKey(const ValueKey('image-viewer')), const Offset(-400, 0));
      await _settle(tester);
      expect(find.text('2 / 2'), findsOneWidget);
      expect([store.tagOwned, store.tagLiked], [isEmpty, isEmpty]); // 보기만, 좋아요 · 구매함은 그대로
      expect(tester.takeException(), isNull);
    });

    group('태그 리스트', () {
      final download = TagAtlas.download;
      setUp(() => TagAtlas.source = (file) async => _noImages(_files[file], lists: true));
      tearDown(() => TagAtlas.download = download);
      final preview = find.byKey(const ValueKey('tag-list-preview'));
      final save = find.byKey(const ValueKey('tag-list-save'));
      final pdf = find.byKey(const ValueKey('tag-list-pdf'));
      Finder previewImages() => find.descendant(of: preview, matching: find.byType(AppImage));

      testWidgets('탄 하나를 고르면 머리 아래 미리보기 · 오른쪽 ⬇ — 전체 · 일본판엔 없고 · 대만은 PDF 줄', (tester) async {
        await _pump(tester, const TagAtlasScreen(game: TagGame.mezastar, region: 'KR'), UserStore.memory());
        expect(previewImages(), findsOneWidget); // 한국 = 세로로 긴 한 장
        expect(save, findsOneWidget);
        expect(pdf, findsNothing);

        await tester.tap(find.text('전체'));
        await _settle(tester);
        expect(preview, findsNothing);
        expect(save, findsNothing);

        await _region_(tester, 'HK');
        await _settle(tester);
        expect(previewImages(), findsNWidgets(2)); // 앞 · 뒤 나란히
        expect(save, findsOneWidget);

        await _region_(tester, 'TW');
        await _settle(tester);
        expect(preview, findsNothing);
        expect(pdf, findsOneWidget);
        expect(save, findsOneWidget);

        await _region_(tester, 'JP');
        await _settle(tester);
        expect(preview, findsNothing);
        expect(pdf, findsNothing);
        expect(save, findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('미리보기 누르기 = 크게 보기 (앞 · 뒤 이어서 · ⬇) · 받는 동안 잠금 · 못 받으면 토스트', (tester) async {
        final asked = <String>[];
        final gate = Completer<Uint8List>();
        TagAtlas.download = (url) {
          asked.add(url);
          return gate.future;
        };
        await _pump(tester, const TagAtlasScreen(game: TagGame.mezastar, region: 'HK'), UserStore.memory());
        await tester.tap(previewImages().first);
        await _settle(tester);
        final viewer = find.byKey(const ValueKey('tag-list-viewer'));
        expect(viewer, findsOneWidget);
        expect(find.descendant(of: viewer, matching: find.byType(AppImage)), findsNWidgets(2));
        expect(save, findsOneWidget); // 크게 보기 위 줄에도 ⬇ (뒤 화면 것은 가려져 있다)

        await tester.tap(save);
        await tester.pump();
        expect(asked, [endsWith('sd3_checklist_front.jpg')]);
        expect(tester.widget<IconButton>(save).onPressed, isNull); // 받는 동안 잠금
        expect(find.descendant(of: save, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
        await tester.tap(save, warnIfMissed: false);
        await tester.pump();
        expect(asked, hasLength(1));

        gate.completeError(StateError('offline'));
        await _settle(tester);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(tester.widget<IconButton>(save).onPressed, isNotNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('받는 중에 다른 탄으로 옮기면 그 탄 ⬇ 는 잠기지 않고 앞 탄 토스트도 안 뜬다', (tester) async {
        final gate = Completer<Uint8List>();
        TagAtlas.download = (_) => gate.future;
        await _pump(tester, const TagAtlasScreen(game: TagGame.mezastar, region: 'TW'), UserStore.memory());
        await tester.tap(save);
        await tester.pump();
        expect(tester.widget<IconButton>(save).onPressed, isNull);

        final other = parseMezastar(_files[_region('TW').file], _region('TW')).set('mz-intl:stardust-1')!.name;
        await tester.ensureVisible(find.text(other).first);
        await tester.pump();
        await tester.tap(find.text(other).first);
        await _settle(tester);
        expect(tester.widget<IconButton>(save).onPressed, isNotNull); // 탄마다 따로
        expect(find.descendant(of: save, matching: find.byType(CircularProgressIndicator)), findsNothing);

        gate.completeError(StateError('offline'));
        await _settle(tester);
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);
      });

      for (final region in ['KR', 'HK', 'TW']) {
        testWidgets('폭 320: $region 태그 리스트가 넘치지 않는다', (tester) async {
          await _pump(
            tester,
            TagAtlasScreen(game: TagGame.mezastar, region: region),
            UserStore.memory(),
            size: const Size(320, 568),
          );
          expect(save, findsOneWidget);
          if (region != 'TW') {
            await tester.tap(previewImages().first);
            await _settle(tester);
            expect(find.byKey(const ValueKey('tag-list-viewer')), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    });

    testWidgets('프렌다: 탄을 열면 그 탄의 공식 페이지 한 장만 읽어 칸 · 크게 보기에 그림', (tester) async {
      final asked = <Uri>[];
      FriendaImages.fetch = (page) async {
        asked.add(page);
        return _friendaHtml('friendapick', [('3-2-001', '3-2-001'), ('3-2-002', '3-2-002')]);
      };
      await _pump(tester, const TagAtlasScreen(game: TagGame.frienda), UserStore.memory());
      expect(asked, [Uri.parse('https://pokemonfrienda.com/new/xt2.html')]); // 엑스트레저 2탄만, #friendapick 없이
      final cell = tester.widget<TagCell>(find.byType(TagCell).first);
      expect(cell.card.image, 'https://pokemonfrienda.com/new/img/${cell.card.number}_thumb.webp');
      expect(cell.card.large, ['https://pokemonfrienda.com/new/img/${cell.card.number}.webp']);
      expect(FriendaImages.instance.of('frienda:1-1-001'), isNull); // 다른 탄은 열 때
      // 같은 탄을 다시 그려도 다시 받지 않는다 (7일)
      await tester.tap(find.byTooltip('목록'));
      await _settle(tester);
      expect(asked, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('도감: 필터 · 목록 보기 · 프렌다', (tester) async {
      final store = UserStore.memory()..setTagOwned('frienda:3-2-001', true);
      await _pump(tester, const TagAtlasScreen(game: TagGame.frienda), store);
      expect(find.byType(TagCell), findsNWidgets(2)); // 엑스트레저 2탄
      expect(find.text('KR'), findsNothing); // 프렌다는 지역 고르기 없음
      await tester.tap(find.byTooltip('목록'));
      await _settle(tester);
      expect(find.byType(TagCell), findsNothing);
      expect(find.text('아르세우스'), findsOneWidget);
      await tester.tap(find.byTooltip('필터'));
      await _settle(tester);
      expect(find.byType(MineStateLabel), findsNWidgets(4)); // 상품 필터와 같은 상태 줄
      await tester.tap(find.text('아직 없음'));
      await _settle(tester);
      await tester.tap(find.text('1개 보기'));
      await _settle(tester);
      expect(find.text('아르세우스'), findsNothing);
      expect(find.text('디아루가'), findsOneWidget);
      // 목록 줄 오른쪽 ♡ · 리본 (상품 줄과 같음)
      final row = find.ancestor(of: find.text('디아루가'), matching: find.byType(TagRow));
      await tester.tap(find.descendant(of: row, matching: find.byTooltip('갖고 싶음')));
      await _settle(tester);
      expect(store.tagStatus('frienda:3-2-002'), CollectStatus.wanted);
      expect(find.text('디아루가'), findsNothing); // 아직 필터에서 빠진다
      // 필터 ♡ → 좋아요만
      await tester.tap(find.byTooltip('필터'));
      await _settle(tester);
      await tester.tap(find.byTooltip('좋아요').last);
      await _settle(tester);
      await tester.tap(find.text('1개 보기'));
      await _settle(tester);
      expect(find.text('디아루가'), findsOneWidget);
      expect(find.text('아르세우스'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('지금 못 구함: 시트에서 켜고 · 칸 자물쇠 · 숨기기 · 가진 태그는 늘 보인다', (tester) async {
      final store = UserStore.memory();
      await _pump(tester, const TagAtlasScreen(game: TagGame.frienda), store);
      expect(find.byKey(const ValueKey('tag-gone-hide')), findsNothing); // 숨길 것이 없으면 단추도 없다
      await tester.tap(find.text('디아루가'));
      await _settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('tag-gone')));
      await tester.tap(find.byKey(const ValueKey('tag-gone')));
      await _settle(tester);
      await tester.tap(find.text('이 태그만'));
      await _settle(tester);
      expect(store.tagGone, {'frienda:3-2-002'});
      Navigator.of(tester.element(find.byKey(const ValueKey('tag-gone')))).pop();
      await _settle(tester);
      expect(find.byType(GoneIcon), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tag-gone-hide')));
      await _settle(tester);
      expect(find.text('디아루가'), findsNothing);
      store.setTagOwned('frienda:3-2-002', true);
      await _settle(tester);
      expect(find.text('디아루가'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('지금 못 구함: 탄 전체 — 다른 탄에서도 나오는 태그는 남기고, 다시 누르면 푼다', (tester) async {
      TagCard c(String tag, String set) => TagCard(
        id: 'mz-intl:$tag@KR-$set',
        tagId: 'mz-intl:$tag',
        game: TagGame.mezastar,
        region: 'KR',
        number: tag,
        name: tag,
        setIds: [set],
      );
      final book = TagBook(
        game: TagGame.mezastar,
        region: _region('KR'),
        sets: const [
          TagSet(id: 's1', name: '스타더스트 1탄'),
          TagSet(id: 's2', name: '스타더스트 2탄'),
        ],
        cards: [c('a', 's1'), c('b', 's1'), c('r', 's1'), c('r', 's2'), c('d', 's2')],
      );
      final store = UserStore.memory();
      await _pump(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(onPressed: () => pickTagGone(context, book.cards.first, book), child: const Text('A')),
                TextButton(onPressed: () => toggleSetGone(context, book, book.sets.last), child: const Text('S2')),
              ],
            ),
          ),
        ),
        store,
      );
      Future<void> tap(String s) async {
        await tester.tap(find.text(s));
        await _settle(tester);
      }

      await tap('A');
      await tap('스타더스트 1탄 전체');
      expect(store.tagGone, {'mz-intl:a', 'mz-intl:b'});
      expect((isSetGone(store, book, 's1'), isSetGone(store, book, 's2')), (true, false));
      await tap('S2'); // 두 탄이 다 꺼지면 겹치는 태그도
      expect(store.tagGone, {'mz-intl:a', 'mz-intl:b', 'mz-intl:r', 'mz-intl:d'});
      await tap('A');
      await tap('이 태그만'); // 탄 전체가 켜져 있어도 한 장만 풀 수 있다
      expect(store.isTagGone('mz-intl:a'), isFalse);
      expect(isSetGone(store, book, 's1'), isFalse);
      await tap('S2');
      expect(store.tagGone, {'mz-intl:b'});
      expect(tester.takeException(), isNull);
    });

    test('지금 못 구함: 저장 왕복 · 좋아요와 같이 켤 수 있다 · 안 쓰면 파일 모양 그대로', () {
      final s = UserStore.memory();
      expect((s.toJson()['local_state']! as Map).keys, isNot(contains('tag_gone')));
      s
        ..setTagStatus('mz-intl:1-1-001@KR', CollectStatus.wanted)
        ..setTagGone('mz-intl:1-1-001@KR', true)
        ..setTagGoneHidden(true);
      final t = UserStore.memory()..debugLoadJson(jsonDecode(jsonEncode(s.toJson())));
      expect(t.tagStatus('mz-intl:1-1-001@KR'), CollectStatus.wanted);
      expect(t.isTagGone('mz-intl:1-1-001@HK'), isTrue); // 다른 지역 인쇄도 같은 태그
      expect(t.tagHidden('mz-intl:1-1-001'), isTrue);
      t.setTagOwned('mz-intl:1-1-001@HK', true);
      expect(t.tagHidden('mz-intl:1-1-001'), isFalse);
    });

    test('필터: 별 수', () {
      TagCard c(int? g) => TagCard(
        id: 'x',
        tagId: 'x',
        game: TagGame.mezastar,
        region: '',
        number: '1',
        name: 'x',
        setIds: const [],
        grade: g,
      );
      final f = TagFilter(stars: {5, 6});
      expect(
        [
          for (final g in [4, 5, 6, null]) f.hit(c(g), CollectStatus.none),
        ],
        [false, true, true, false],
      );
      expect(f.count, 2);
      expect(TagFilter.fromJson(f.toJson()).stars, {5, 6});
    });

    test('필터: 전체 · 좋아요 · 구매함 · 아직', () {
      const c = TagCard(id: 'x', tagId: 'x', game: TagGame.frienda, region: '', number: '1', name: 'x', setIds: []);
      bool hit(TagMarkFilter m, CollectStatus s) => TagFilter(mark: m).hit(c, s);
      expect(CollectStatus.values.where((s) => hit(TagMarkFilter.any, s)), CollectStatus.values);
      expect(CollectStatus.values.where((s) => hit(TagMarkFilter.liked, s)), [CollectStatus.wanted]);
      expect(CollectStatus.values.where((s) => hit(TagMarkFilter.owned, s)), [CollectStatus.owned]);
      expect(CollectStatus.values.where((s) => hit(TagMarkFilter.none, s)), [CollectStatus.none]);
      expect(TagFilter(mark: TagMarkFilter.liked).count, 1);
    });

    testWidgets('컬렉션: 좋아요 · 구매함 탭 끝에 내 태그 · 픽 (전체 · 포켓몬 채널만)', (tester) async {
      final store = UserStore.memory()
        ..setTagMark('mz-intl:1-1-001@KR', liked: true)
        ..setTagMark('frienda:3-2-001', owned: true);
      Widget section({bool owned = false, String query = '', String channel = 'all'}) => Scaffold(
        body: ListView(
          children: [TagCollectionSection(owned: owned, query: query, channel: channel)],
        ),
      );
      await _pump(tester, section(), store);
      expect(find.text('태그 · 픽'), findsOneWidget);
      expect(find.text('뮤츠  1-1-001'), findsOneWidget);
      expect(find.text('아르세우스  3-2-001'), findsNothing); // 구매함 것은 구매함 탭에
      expect(find.text('1개'), findsOneWidget);

      await _pump(tester, section(owned: true), store);
      expect(find.text('아르세우스  3-2-001'), findsOneWidget);
      expect(find.text('뮤츠  1-1-001'), findsNothing);
      // 줄의 ♡ → 구매함에서 좋아요로 옮기면 구매함 탭에서 빠진다
      await tester.tap(find.descendant(of: find.byType(TagRow), matching: find.byTooltip('갖고 싶음')));
      await _settle(tester);
      expect(store.tagStatus('frienda:3-2-001'), CollectStatus.wanted);
      expect(find.byType(TagRow), findsNothing);
      expect(find.text('태그 · 픽'), findsNothing); // 없으면 상자도 없다

      await _pump(tester, section(query: '아르'), store);
      expect(find.text('아르세우스  3-2-001'), findsOneWidget);
      expect(find.text('뮤츠  1-1-001'), findsNothing);

      await _pump(tester, section(channel: 'gundam'), store);
      expect(find.text('태그 · 픽'), findsNothing);
      await _pump(tester, section(channel: 'pokemon'), store);
      expect(find.text('태그 · 픽'), findsOneWidget);

      // 줄 누르기 → 태그 상세 (+ 도감에서 보기)
      await tester.tap(find.text('뮤츠  1-1-001'));
      await _settle(tester);
      expect(find.widgetWithText(TogglePill, '구매함'), findsOneWidget);
      expect(find.text('도감'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('컬렉션 화면: 좋아요 탭 목록 끝에 태그 상자가 붙는다', (tester) async {
      final store = UserStore.memory()..setTagMark('frienda:3-2-002', liked: true);
      await _pump(
        tester,
        Scaffold(
          body: CollectionScreen(
            myChannels: const ['gundam', 'pokemon'],
            onMyChannelsChanged: (_) {},
            onGoSearch: () {},
            loaders: fakeLoaders,
          ),
        ),
        store,
      );
      final box = find.text('디아루가  3-2-002');
      await tester.scrollUntilVisible(box, 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      expect(box, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('컬렉션 화면: 상품이 하나도 없는 탭에도 태그 상자가 보인다', (tester) async {
      final store = UserStore.memory()
        ..setTagMark('frienda:3-2-002', owned: true)
        ..setStatus('po19', CollectStatus.wanted); // 포켓몬 구매함 상품을 좋아요로 → 구매함 탭이 빈다
      await _pump(
        tester,
        Scaffold(
          body: CollectionScreen(
            myChannels: const ['pokemon'],
            onMyChannelsChanged: (_) {},
            onGoSearch: () {},
            loaders: fakeLoaders,
          ),
        ),
        store,
      );
      await tester.tap(find.byKey(const ValueKey('tab-owned')));
      await _settle(tester);
      expect(find.text('아직 구매함에 넣은 상품이 없어요'), findsOneWidget);
      final box = find.text('디아루가  3-2-002');
      await tester.scrollUntilVisible(box, 300, scrollable: find.byType(Scrollable).last);
      expect(box, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('검색 탭: 태그 이름 · 번호가 맞으면 태그 줄 · 게임 이름이면 도감 입구', (tester) async {
      final store = UserStore.memory();
      await _pump(
        tester,
        Scaffold(
          body: SearchScreen(
            myChannels: const ['gundam', 'pokemon'],
            onMyChannelsChanged: (_) {},
            onCamera: () {},
            overlay: true,
            loaders: fakeLoaders,
          ),
        ),
        store,
      );
      await tester.enterText(find.byType(TextField).first, '뮤츠');
      await _settle(tester);
      expect(find.text('태그 · 픽'), findsOneWidget);
      expect(find.text('뮤츠  1-1-001'), findsNWidgets(3)); // KR · HK · TW
      // 줄 오른쪽 ♡ · 리본 (상품 줄과 같음)
      final rows = find.byType(TagRow);
      await tester.tap(find.descendant(of: rows.at(1), matching: find.byTooltip('갖고 싶음')));
      await _settle(tester);
      expect(store.tagLiked, {'mz-intl:1-1-001@EN'});
      await tester.tap(find.text('뮤츠  1-1-001').first);
      await _settle(tester);
      await tester.tap(find.widgetWithText(TogglePill, '구매함'));
      await _settle(tester);
      expect(store.tagOwned, {'mz-intl:1-1-001@KR'});
      await tester.tapAt(const Offset(195, 40)); // 시트 닫기
      await _settle(tester);
      final ribbon = find.descendant(of: rows.first, matching: find.byTooltip('구매함'));
      expect(tester.widget<OwnedIcon>(find.descendant(of: ribbon, matching: find.byType(OwnedIcon))).filled, isTrue);

      await tester.enterText(find.byType(TextField).first, '4-5-001');
      await _settle(tester);
      expect(find.text('버드렉스  4-5-001'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '메자스타');
      await _settle(tester);
      expect(find.text('MEZASTAR'), findsOneWidget);
      await tester.tap(find.text('MEZASTAR'));
      await _settle(tester);
      expect(find.byType(TagAtlasScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
