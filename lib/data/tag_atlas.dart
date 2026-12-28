// 포켓몬 메자스타 태그 · 프렌다 픽 도감 데이터 (Gunpula data/atlas/*.json → 화면용 가벼운 모양).
//   · mezastar-intl.json  : 한국(KR) · 홍콩 영어판(EN) · 대만(TC) — 태그 하나에 지역별 인쇄(printings)
//   · mezastar-jp.json    : 일본판(JA, 2020–2024 끝남)
//   · pokemon-frienda.json: 일본 프렌다 픽 (공식 사이트가 이미지 직접 링크를 막아 그림이 없다 → 도감 번호 그림)
// 칸 하나 = 그 지역에서 나온 인쇄 하나. 좋아요 · 구매함 표시는 인쇄 id(메자스타 `…@KR`) · 픽 id(프렌다) 그대로 쓴다.
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'catalog.dart';
import 'gunpula.dart' show gunpulaBase, gunpulaUserAgent;
import 'mz_move_power.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart' show MzMega;

enum TagGame { mezastar, frienda }

extension TagGameInfo on TagGame {
  String get label => switch (this) {
    TagGame.mezastar => 'MEZASTAR',
    TagGame.frienda => 'Frienda',
  };

  /// 부제 (고른 언어)
  String get subtitle => switch (this) {
    TagGame.mezastar => tr('메자스타 · 태그스타 태그'),
    TagGame.frienda => tr('프렌다 픽'),
  };

  List<TagRegion> get regions => switch (this) {
    TagGame.mezastar => mezastarRegions,
    TagGame.frienda => const [friendaRegion],
  };
}

/// 지역 하나 = 받을 파일 + 그 파일 안 인쇄 지역 코드
class TagRegion {
  const TagRegion(this.id, this.label, this.file, this.code);

  /// 화면 표시 (KR · JP · HK · TW)
  final String id;
  final String label;
  final String file;

  /// 데이터 안 지역 코드 (KR · JA · EN · TC)
  final String code;
}

const mezastarIntlFile = 'atlas/mezastar-intl.json';
const mezastarJpFile = 'atlas/mezastar-jp.json';
const friendaFile = 'atlas/pokemon-frienda.json';

const mezastarRegions = [
  TagRegion('KR', '한국', mezastarIntlFile, 'KR'),
  TagRegion('JP', '일본', mezastarJpFile, 'JA'),
  TagRegion('HK', '홍콩', mezastarIntlFile, 'EN'),
  TagRegion('TW', '대만', mezastarIntlFile, 'TC'),
];
const friendaRegion = TagRegion('JP', '일본', friendaFile, 'JP');

/// 탄 · 시리즈 하나
class TagSet {
  const TagSet({
    required this.id,
    required String name,
    this.nameZh = '',
    this.local = '',
    this.date = '',
    this.ordinal = 0,
    this.extra = false,
    this.listImages = const [],
    this.listPdf = '',
    this.logo = '',
  }) : nameKo = name;
  final String id;

  /// 한국어 이름 (스타더스트 1탄 · 고저스스타 5탄 · 베스트태그 2탄 …)
  final String nameKo;

  /// 중국어 화면 이름 (데이터의 중국어 이름 · 'N탄' → 第N弹 · 영어 이름). 비면 [nameKo] 를 번역 표로
  final String nameZh;

  /// 화면에 보이는 이름 — 고른 언어를 따른다
  String get name => !L10n.isZh ? nameKo : (nameZh.isNotEmpty ? nameZh : tr(nameKo));

  /// 그 지역 이름 (星塵第1彈 · ゴージャススター5弾 …)
  final String local;
  final String date;
  final int ordinal;

  /// 프로모 · 원더 · 레거시처럼 번호 탄이 아닌 묶음
  final bool extra;

  /// 이 지역 공식 사이트의 태그 리스트 그림 — 한국 = 탄 전부가 든 세로로 긴 한 장, 홍콩 = 앞 · 뒤 두 장
  final List<String> listImages;

  /// 태그 리스트 PDF (대만). 그림이 있는 지역은 ''
  final String listPdf;

  /// 공식 탄 로고 (Gunpula 에 잘라 둔 그림) — 없으면 이름 글자로
  final String logo;

  bool get hasList => listImages.isNotEmpty || listPdf.isNotEmpty;
}

/// 도감 칸 하나 (지역 인쇄 · 픽 하나)
class TagCard {
  const TagCard({
    required this.id,
    required this.tagId,
    required this.game,
    required this.region,
    required this.number,
    required String name,
    required this.setIds,
    this.nameZh = '',
    this.local = '',
    this.searchText = '',
    this.rarity = '',
    this.grade,
    this.types = const [],
    this.image = '',
    this.large = const [],
    this.url = '',
    this.dex = 0,
    String variant = '',
    this.battle,
    this.supportSet = 0,
  }) : nameKo = name,
       variantKo = variant;

  /// 좋아요 · 구매함 키 — 데이터의 인쇄 id / 픽 id 그대로
  final String id;

  /// 같은 태그의 다른 지역 인쇄를 묶는 id
  final String tagId;
  final TagGame game;
  final String region;

  /// 1-1-001 · 4-5-001 · P (B-001)
  final String number;

  /// 한국어 이름 (없으면 일본어 · 영어)
  final String nameKo;

  /// 중국어 이름 (데이터 zh → zh_hant, 포켓몬 공식 이름). 없으면 ''
  final String nameZh;

  /// 화면에 보이는 이름 — 중국어 화면이면 [nameZh] 가 있을 때 그것
  String get name => L10n.isZh && nameZh.isNotEmpty ? nameZh : nameKo;

  /// 그 지역 이름 (뮤츠 · 超夢 · Mewtwo · ミュウツー)
  final String local;
  final List<String> setIds;

  /// 소문자 · 띄어쓰기 없는 찾기 글자 (모든 언어 이름 · 번호)
  final String searchText;

  /// 등급 묶음 키 (superstar · star · normal · promo · super_treasure · treasure …)
  final String rarity;

  /// 별 수 (★2–6, 모르면 null)
  final int? grade;
  final List<String> types;
  final String image;

  /// 크게 볼 공식 그림 (앞 · 뒤). 없으면 [image] 를 크게 (lib/widgets/images.dart openImageViewer)
  final List<String> large;

  /// 공식 페이지 (메자스타 KR · 국제판 태그 팝업, 프렌다 픽 목록) — 앱 밖 브라우저로 연다
  final String url;
  final int dex;

  /// 같은 번호의 다른 판 (체험판 · 캠페인) — 데이터 그대로 (찾기 글자에 들어간다)
  final String variantKo;

  /// 메자스타 배틀 수치 (능력치 · 기술 · 룰렛) — 커뮤니티 데이터에 있는 태그만 (lib/logic/mezastar_battle.dart)
  final TagBattle? battle;

  /// 서포트 포켓몬 티켓이면 같이 나온 탄 번호 (1탄 = 1). 태그 · 모르면 0
  final int supportSet;

  /// 서포트 포켓몬 티켓 (도감의 '서포트 포켓몬 티켓' 묶음)
  bool get isSupport => id.startsWith('mz-support:');

  /// 화면에 보이는 [variantKo] (앱이 붙인 '이전 탄' 같은 말은 번역)
  String get variant => tr(variantKo);

  /// 등급 이름 (고른 언어)
  String get rarityLabel => tr(rarityLabels[rarity] ?? rarity);

  /// 칸 위 짧은 표시: ★6 · 프로모
  String get badge => grade != null ? '★$grade' : rarityLabel;

  /// 그림만 바꾼 카드 (프렌다: 기기에서 받은 공식 그림 — lib/data/frienda_images.dart)
  TagCard withImages({required String image, required List<String> large}) => TagCard(
    id: id,
    tagId: tagId,
    game: game,
    region: region,
    number: number,
    name: nameKo,
    nameZh: nameZh,
    setIds: setIds,
    local: local,
    searchText: searchText,
    rarity: rarity,
    grade: grade,
    types: types,
    image: image,
    large: large,
    url: url,
    dex: dex,
    variant: variantKo,
    battle: battle,
    supportSet: supportSet,
  );

  bool matches(String query) {
    final q = normalizeQuery(query);
    return q.isEmpty || searchText.contains(q);
  }
}

/// 기술 하나 (mezastar-intl.json 의 move · move2)
class TagMove {
  const TagMove({
    required this.name,
    required this.type,
    this.nameKo = '',
    this.nameZh = '',
    this.category = '',
    this.ar = 100,
    this.arGuess = false,
    this.gimmick = false,
  });

  /// 영어 이름 (커뮤니티 시트) — 룰렛 배율 표의 키
  final String name;
  final String nameKo;
  final String nameZh;

  /// 영어 타입 (Fire …)
  final String type;

  /// Physical · Special · '' (모름)
  final String category;

  /// 기술 위력 (커뮤니티 표 Moves AR = 본편 게임 위력). 표에 없으면 [mzMovePower], 거기도 없으면(다이맥스 · Z기술) 100
  final double ar;

  /// 위력 자료가 없어 100 으로 본 기술인가
  final bool arGuess;

  /// 다이맥스 · Z기술 · 메가 같은 한 판 한 번 기술 (move2)
  final bool gimmick;

  /// 화면 이름 — 고른 언어, 없으면 한국어 · 영어
  String get label => L10n.isZh && nameZh.isNotEmpty ? nameZh : (nameKo.isNotEmpty ? nameKo : name);

  static TagMove? fromJson(Object? raw, {bool gimmick = false}) {
    final m = jMap(raw);
    final name = jStr(m['name']);
    if (name.isEmpty || jStr(m['type']).isEmpty) return null;
    final ar = m['ar'];
    return TagMove(
      name: name,
      nameKo: jStr(m['ko']),
      nameZh: jStr(m['zh']),
      type: jStr(m['type']),
      category: jStr(m['category']).isNotEmpty ? jStr(m['category']) : mzMoveKind[name] ?? '',
      ar: ar is num && ar > 0 ? ar.toDouble() : mzMovePower[name] ?? 100,
      arGuess: !(ar is num && ar > 0) && !mzMovePower.containsKey(name),
      gimmick: gimmick,
    );
  }
}

/// 태그 하나의 배틀 수치
class TagBattle {
  const TagBattle({
    required this.hp,
    required this.atk,
    required this.def,
    required this.spa,
    required this.spd,
    required this.spe,
    required this.energy,
    required this.moves,
    this.gimmick = '',
    this.wheel = const [],
    this.mega,
  });
  final int hp, atk, def, spa, spd, spe;

  /// 포켓몬 에너지 (태그에 적힌 강함 = 여섯 능력치 합 ÷ 5)
  final int energy;

  /// [0] = 늘 쓰는 기술, [1] = 기믹 기술 (있으면)
  final List<TagMove> moves;

  /// Dynamax · Gigantamax · Mega Evolution · Z-Move · Z-Move Signature · Tag Move · Chain Attack · Double Move · ''
  final String gimmick;

  /// 태그에 적힌 공격 룰렛 [작은 · 중간 · 큰] (모르면 빈 목록)
  final List<int> wheel;

  /// 메가진화한 뒤의 타입 · 능력치 · 룰렛 (메가 태그만)
  final MzMega? mega;

  static MzMega? _megaFrom(Object? raw) {
    final m = jMap(raw), st = jMap(m['stats']);
    if (st.isEmpty) return null;
    return MzMega(
      types: [for (final t in jList(m['types'])) jStr(t)],
      atk: jInt(st['atk']),
      def: jInt(st['def']),
      spa: jInt(st['spa']),
      spd: jInt(st['spd']),
      spe: jInt(st['spe']),
      wheel: [for (final w in jList(m['wheel'])) jInt(w)],
    );
  }

  static TagBattle? fromJson(Map<String, Object?> t) {
    final st = jMap(t['stats']);
    if (st.isEmpty) return null;
    final gimmick = jStr(t['gimmick']);
    final moves = [?TagMove.fromJson(t['move']), ?TagMove.fromJson(t['move2'], gimmick: gimmick.isNotEmpty)];
    if (moves.isEmpty) return null;
    return TagBattle(
      hp: jInt(st['hp']),
      atk: jInt(st['atk']),
      def: jInt(st['def']),
      spa: jInt(st['spa']),
      spd: jInt(st['spd']),
      spe: jInt(st['spe']),
      energy: jInt(st['energy']),
      moves: moves,
      gimmick: gimmick,
      wheel: [for (final w in jList(t['wheel'])) jInt(w)],
      mega: _megaFrom(t['mega']),
    );
  }
}

/// 지역 하나의 도감
class TagBook {
  const TagBook({required this.game, required this.region, required this.sets, required this.cards, this.defaultSet});
  final TagGame game;
  final TagRegion region;
  final List<TagSet> sets;
  final List<TagCard> cards;

  /// 처음 보여 줄 탄 (가장 새 번호 탄)
  final String? defaultSet;

  String get title => game == TagGame.mezastar ? '${game.label} ${region.id}' : game.label;

  /// [setId] 가 null 이면 전부
  List<TagCard> inSet(String? setId) => setId == null
      ? cards
      : [
          for (final c in cards)
            if (c.setIds.contains(setId)) c,
        ];

  TagSet? set(String id) => sets.where((s) => s.id == id).firstOrNull;
}

// ── 한국어 이름표 ────────────────────────────────────────────────────────────────

/// 등급 이름 — 노멀(등급) · 노말(타입)은 공식 표기가 달라 둘 다 둔다 (docs/terms.md)
const rarityLabels = {
  'superstar': '슈퍼스타',
  'star': '스타',
  'normal': '노멀',
  'regular': '레귤러',
  'legacy': '레거시',
  'promo': '프로모',
  'special': '스페셜',
  'ultra_beast': '울트라비스트',
  'super_treasure': '슈퍼 트레저',
  'treasure': '트레저',
  'wonder': '원더',
  'shiny': '색이 다른 포켓몬', // 메자스타 등급 이름은 포켓몬코리아 공식 말 그대로 (도감 그림은 「이로치」 — docs/terms.md)
  'parallel': '패럴렐',
};

/// 등급 순서 (필터 시트 · 정렬)
const rarityOrder = [
  'superstar',
  'super_treasure',
  'star',
  'treasure',
  'normal',
  'regular',
  'ultra_beast',
  'legacy',
  'wonder',
  'special',
  'promo',
];

const typeLabels = {
  'Normal': '노말',
  'Fire': '불꽃',
  'Water': '물',
  'Electric': '전기',
  'Grass': '풀',
  'Ice': '얼음',
  'Fighting': '격투',
  'Poison': '독',
  'Ground': '땅',
  'Flying': '비행',
  'Psychic': '에스퍼',
  'Bug': '벌레',
  'Rock': '바위',
  'Ghost': '고스트',
  'Dragon': '드래곤',
  'Dark': '악',
  'Steel': '강철',
  'Fairy': '페어리',
};

const _seriesLabels = {
  'stardust': '스타더스트',
  'galaxy': '갤럭시',
  'base': '',
  'supertag': '슈퍼태그',
  'doublechain': '더블체인',
  'gorgeousstar': '고저스스타',
};

/// 같은 시리즈의 중국어 이름 (docs/terms.md) — 데이터에 탄 이름 zh 가 없을 때 「<시리즈>第N弹」 으로 (데이터의 星尘第1弹 처럼 붙여 쓴다).
/// 일본판 슈퍼태그 · 더블체인 · 고저스스타는 공식 중국어판이 없어 영어로 섞여 보였다 (2026-11-11 점검)
const _seriesZh = {'stardust': '星尘', 'galaxy': '银河', 'supertag': '超级搭档', 'doublechain': '双重连锁', 'gorgeousstar': '华丽之星'};

/// 찾기 글자: 소문자 · 띄어쓰기 · 가운뎃점 없앰
String normalizeQuery(String s) => s.toLowerCase().replaceAll(RegExp(r'[\s·・]+'), '');

/// 그림이 없는 칸 (프렌다 · 위키에만 있는 판) — 도감 번호의 공식 아트워크 (PokeAPI sprites)
String dexArtwork(int dex) => dex <= 0
    ? ''
    : 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$dex.png';

/// 중국어 이름: 간체 먼저, 없으면 번체 (대만판 공식 이름)
String _zhName(Map<String, Object?> names) {
  for (final l in const ['zh', 'zh_hans', 'zh_hant']) {
    final s = jStr(names[l]).trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

/// 탄 이름의 중국어판 — 데이터 중국어 → '3탄' 같은 번호만인 것 · [series] 를 아는 '슈퍼태그 3탄' → 영어 이름
/// ('' = 한국어 이름을 번역 표로)
String _setZh(Map<String, Object?> names, String ko, {bool promo = false, String series = ''}) {
  final zh = _zhName(names);
  if (zh.isNotEmpty) return zh;
  if (promo) return '';
  final m = RegExp(r'^(?:(.+) )?(\d+)탄$').firstMatch(ko);
  final head = m?.group(1) == null ? '' : _seriesZh[series];
  if (m != null && head != null) return '$head第${m.group(2)}弹';
  return jStr(names['en']).trim();
}

/// 한국어 화면 이름 — 한국어가 없으면 en(로마자)이 가나보다 읽기 쉬워 ja 앞
String _koName(Map<String, Object?> names) {
  for (final l in const ['ko', 'en', 'ja', 'zh_hant']) {
    final s = jStr(names[l]).trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

int? _grade(Object? v) => v is num ? v.toInt() : null;

/// 주소의 확장자 (소문자, ?… 뺌)
String _ext(String url) {
  final path = (Uri.tryParse(url)?.path ?? url).toLowerCase();
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot + 1);
}

/// 태그 리스트 (그림 · PDF) — 그 지역 release 의 checklist_imgs, 없으면 checklist (끝이 그림 · PDF 인 것만)
({List<String> images, String pdf}) _tagList(Map<String, Object?> release) {
  final one = jStr(release['checklist']);
  final imgs = [
    for (final u in jList(release['checklist_imgs']).map(jStr))
      if (u.isNotEmpty) u,
  ];
  return (
    images: imgs.isNotEmpty || !const {'jpg', 'jpeg', 'png'}.contains(_ext(one)) ? imgs : [one],
    pdf: _ext(one) == 'pdf' ? one : '',
  );
}

/// 태그 리스트 저장 파일 — 받을 주소 · 파일 이름 · 종류. [title] = 「스타더스트 1탄 태그리스트」 같은 이름 (파일 이름이라 번역하지 않는다).
/// 홍콩은 앞 · 뒤 두 장이라 이름 끝에 1 · 2. 파일 이름에 못 쓰는 글자(/ \ : * ? " < > |)는 띄어쓰기로
List<({String url, String name, String mime})> tagListFiles(TagSet s, String title) {
  final urls = s.listImages.isNotEmpty ? s.listImages : [if (s.listPdf.isNotEmpty) s.listPdf];
  final base = title.replaceAll(RegExp(r'[/\\:*?"<>|]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  ({String url, String name, String mime}) file(int i, String url) {
    final ext = switch (_ext(url)) {
      'pdf' => 'pdf',
      'png' => 'png',
      _ => 'jpg',
    };
    return (
      url: url,
      name: '$base${urls.length > 1 ? ' ${i + 1}' : ''}.$ext',
      mime: ext == 'pdf' ? 'application/pdf' : (ext == 'png' ? 'image/png' : 'image/jpeg'),
    );
  }

  return [for (final (i, url) in urls.indexed) file(i, url)];
}

String _setNo(String id) => RegExp(r'(\d+)$').firstMatch(id)?.group(1) ?? '';

String _search(Iterable<Object?> parts) => normalizeQuery(parts.whereType<String>().join(' '));

// ── 메자스타 (intl · jp 같은 모양) ────────────────────────────────────────────────

/// mezastar-intl.json / mezastar-jp.json → [region] 의 도감
TagBook parseMezastar(Object? json, TagRegion region) {
  final root = jMap(json);
  final cards = <TagCard>[];
  for (final raw in jList(root['tags'])) {
    final t = jMap(raw);
    final names = jMap(t['names']);
    final tagSets = jList(t['sets']).whereType<String>().toList();
    final serial = jStr(t['serial']);
    final tagId = jStr(t['id']);
    final suffix = tagId.substring(tagId.indexOf(':') + 1);
    // 공식 번호가 없는 프로모(P-<포켓몬>-<캠페인>)는 'P' 만 — 캠페인은 variant 로
    final number = jStr(t['code']).isNotEmpty
        ? jStr(t['code'])
        : serial.length > 1
        ? serial
        : (suffix.startsWith('P-') && !RegExp(r'^P-\d+$').hasMatch(suffix) ? 'P' : suffix);
    final campaign = jStr(t['promo_campaign']);
    final battle = TagBattle.fromJson(t);
    for (final pRaw in jList(t['printings'])) {
      final p = jMap(pRaw);
      if (jStr(p['region']) != region.code) continue;
      final id = jStr(p['id']);
      if (id.isEmpty) continue;
      final pSets = jList(p['sets']).whereType<String>().toList();
      final variant = jStr(p['variant']).isNotEmpty ? jStr(p['variant']) : campaign;
      final image = [p['img_thumb'], p['img_front']].map(jStr).firstWhere((s) => s.isNotEmpty, orElse: () => '');
      final large = [p['img_front'], p['img_back']].map(jStr).where((s) => s.isNotEmpty).toList();
      cards.add(
        TagCard(
          id: id,
          tagId: tagId,
          game: TagGame.mezastar,
          region: region.id,
          number: number,
          name: _koName(names),
          nameZh: _zhName(names),
          local: jStr(p['name']),
          setIds: pSets.isNotEmpty ? pSets : tagSets,
          searchText: _search([...names.values, p['name'], number, serial, tagId, variant]),
          rarity: jStr(t['grade_group']),
          grade: _grade(t['grade']),
          types: jList(t['types']).whereType<String>().toList(),
          image: image.isNotEmpty ? image : dexArtwork(jInt(t['dex'])),
          large: large,
          url: jStr(p['url']),
          dex: jInt(t['dex']),
          variant: variant,
          battle: battle,
        ),
      );
    }
  }
  final sets = <TagSet>[];
  for (final raw in jList(root['sets'])) {
    final s = jMap(raw);
    final id = jStr(s['id']);
    if (!cards.any((c) => c.setIds.contains(id))) continue; // 이 지역에 안 나온 탄
    final names = jMap(s['names']);
    final releases = [for (final r in jList(s['releases'])) jMap(r)];
    final exact = releases.where((r) => jStr(r['region']) == region.code).firstOrNull;
    final mine = exact ?? releases.firstOrNull ?? const {};
    // 태그 리스트는 이 지역 것만 — 다른 지역 리스트는 번호 · 태그가 달라 빌려 오지 않는다
    final list = _tagList(exact ?? const {});
    final series = jStr(s['series']);
    final promo = series == 'promo';
    final ko = jStr(names['ko']).replaceFirst('스타태그 ', '');
    final name = ko.isNotEmpty
        ? ko
        : promo
        ? '프로모 태그'
        : '${_seriesLabels[series] ?? series} ${_setNo(id)}탄'.trim();
    sets.add(
      TagSet(
        id: id,
        name: name,
        nameZh: _setZh(names, name, promo: promo, series: series),
        local: jStr(mine['local_name']).isNotEmpty ? jStr(mine['local_name']) : jStr(names['ja']),
        date: jStr(mine['date']),
        ordinal: jInt(s['ordinal']),
        extra: promo,
        listImages: list.images,
        listPdf: list.pdf,
        logo: jStr(s['logo']).isEmpty ? '' : '$gunpulaBase${jStr(s['logo'])}',
      ),
    );
  }
  sets.sort((a, b) => a.ordinal.compareTo(b.ordinal));
  final main = sets.where((s) => !s.extra).toList();
  // 서포트 포켓몬 티켓 (한국 — 공식 사이트 htp13 에 지금 있는 것 · 예전 것). 태그처럼 좋아요 · 구매함 (id mz-support:KR:…).
  // 기술 이름은 그 지역 이름 줄에, 타입은 공식 아이콘으로. 공식 그림이 없는 예전 티켓은 그 포켓몬의 공식 아트워크
  for (final (statuses, setId, setName) in const [
    ({'current'}, 'mz-support:current', '서포트 포켓몬 티켓'),
    ({'past', 'retired'}, 'mz-support:retired', '서포트 포켓몬 티켓 · 이전'),
  ]) {
    final tickets = [
      for (final raw in jList(root['support_tickets']))
        if (jStr(jMap(raw)['region']) == region.code && statuses.contains(jStr(jMap(raw)['status']))) jMap(raw),
    ];
    if (tickets.isEmpty) continue;
    sets.add(TagSet(id: setId, name: setName, extra: true, ordinal: 1000 + sets.length));
    for (final t in tickets) {
      final id = jStr(t['id']);
      final name = jStr(t['name']);
      final move = jStr(t['move']);
      final official = jStr(t['image']);
      final image = official.isNotEmpty ? official : dexArtwork(jInt(t['dex']));
      cards.add(
        TagCard(
          id: id,
          tagId: id,
          game: TagGame.mezastar,
          region: region.id,
          number: '',
          name: name,
          local: move,
          setIds: [setId],
          searchText: _search([name, move, '서포트', '티켓']),
          rarity: '',
          grade: null,
          types: [if (jStr(t['type']).isNotEmpty) jStr(t['type'])],
          image: image,
          large: [image],
          url: jStr(t['url']),
          dex: jInt(t['dex']),
          variant: statuses.contains('current') ? '' : (official.isEmpty ? '이전 탄 · 그림은 공식 아트워크' : '이전 탄'),
          supportSet: jInt(t['set']),
        ),
      );
    }
  }
  return TagBook(
    game: TagGame.mezastar,
    region: region,
    sets: sets,
    cards: cards,
    defaultSet: main.isEmpty ? sets.firstOrNull?.id : main.last.id,
  );
}

// ── 프렌다 ───────────────────────────────────────────────────────────────────────

TagBook parseFrienda(Object? json) {
  final root = jMap(json);
  final cards = <TagCard>[];
  for (final raw in jList(root['picks'])) {
    final p = jMap(raw);
    final id = jStr(p['id']);
    if (id.isEmpty) continue;
    final names = jMap(p['names']);
    final no = jStr(p['no']);
    final number = no.length > 1 ? no : id.substring(id.indexOf(':') + 1);
    final kind = jStr(p['kind']);
    final rarity = jStr(p['rarity']).isNotEmpty ? jStr(p['rarity']) : kind;
    // 데이터엔 그림이 없다 — 공식 사이트 약관이 그림 직링크를 삼가 달라고 해서 Gunpula 가 넣지 않는다
    // (https://pokemonfrienda.com/policy/). 앱이 이 기기에서 공식 페이지를 읽어 입힌다 (lib/data/frienda_images.dart), 그 전엔 포켓몬 공식 아트워크
    final image = [
      p['thumb'],
      p['img_thumb'],
      p['img'],
      p['img_front'],
    ].map(jStr).firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final variant = [p['variant'], p['art']].map(jText).where((s) => s.isNotEmpty).join(' · ');
    cards.add(
      TagCard(
        id: id,
        tagId: id,
        game: TagGame.frienda,
        region: friendaRegion.id,
        number: number,
        name: _koName(names),
        nameZh: _zhName(names),
        local: jStr(names['ja']),
        setIds: [jStr(p['set'])],
        searchText: _search([...names.values, number, no, id, variant]),
        rarity: rarity,
        grade: _grade(p['grade']),
        types: jList(p['types']).whereType<String>().toList(),
        image: image.isNotEmpty ? image : dexArtwork(jInt(p['dex'])),
        large: [p['img']].map(jStr).where((s) => s.isNotEmpty).toList(),
        url: jStr(p['url']),
        dex: jInt(p['dex']),
        variant: variant,
      ),
    );
  }
  final sets = <TagSet>[];
  for (final raw in jList(root['sets'])) {
    final s = jMap(raw);
    final id = jStr(s['id']);
    final names = jMap(s['names']);
    final kind = jStr(s['kind']);
    final ko = jStr(names['ko']).replaceAll(RegExp(r'\s*\(.*\)$'), '');
    sets.add(
      TagSet(
        id: id,
        name: ko.isNotEmpty ? ko : _koName(names),
        nameZh: _setZh(names, ko.isNotEmpty ? ko : _koName(names)),
        local: jStr(names['ja']),
        date: jStr(s['release_date']),
        ordinal: jInt(s['ordinal']) == 0 ? 1000 + sets.length : jInt(s['ordinal']),
        extra: kind.isNotEmpty && kind != 'main',
      ),
    );
  }
  sets.sort((a, b) => a.ordinal.compareTo(b.ordinal));
  final latest = jStr(jMap(root['latest'])['set']);
  final main = sets.where((s) => !s.extra).toList();
  return TagBook(
    game: TagGame.frienda,
    region: friendaRegion,
    sets: sets,
    cards: cards,
    defaultSet: sets.any((s) => s.id == latest) ? latest : (main.isEmpty ? sets.firstOrNull?.id : main.last.id),
  );
}

// ── 불러오기 ──────────────────────────────────────────────────────────────────────

/// 보조 파일 읽기 (기본: Catalog.aux — 기기 캐시, 없으면 Pages 에서 바로)
typedef AtlasSource = Future<Object?> Function(String file);

class TagAtlas {
  TagAtlas._();

  /// 테스트에서 바꿔 끼운다 (fixtures)
  static AtlasSource source = Catalog.instance.aux;

  static final Map<String, (Object?, TagBook)> _cache = {};

  /// 그 게임 · 지역 도감. 파일이 없으면 오류
  static Future<TagBook> book(TagGame game, TagRegion region) async {
    final raw = await source(region.file);
    if (raw == null) throw CatalogException(tr('태그 데이터를 받지 못했어요'));
    final key = '${game.name}/${region.id}';
    final hit = _cache[key];
    if (hit != null && identical(hit.$1, raw)) return hit.$2;
    final b = game == TagGame.frienda ? parseFrienda(raw) : parseMezastar(raw, region);
    _cache[key] = (raw, b);
    return b;
  }

  /// 태그 리스트 파일 받기 (저장 버튼) — 테스트에서 바꿔 끼운다
  static Future<Uint8List> Function(String url) download = _download;

  static Future<Uint8List> _download(String url) async {
    // 한국 리스트는 3 MB 쯤이라 넉넉히
    final r = await http
        .get(Uri.parse(url), headers: kIsWeb ? null : const {'User-Agent': gunpulaUserAgent})
        .timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw StateError('HTTP ${r.statusCode}');
    return r.bodyBytes;
  }

  /// 메자스타 4지역 + 프렌다 (검색 탭). 못 읽은 것은 건너뛴다
  static Future<List<TagBook>> all() async {
    final out = <TagBook>[];
    for (final g in TagGame.values) {
      for (final r in g.regions) {
        try {
          out.add(await book(g, r));
        } on Object {
          // 그 파일만 건너뛴다
        }
      }
    }
    return out;
  }
}

// ── 검색 탭 ───────────────────────────────────────────────────────────────────────

const _gameWords = {
  TagGame.mezastar: ['메자스타', '태그스타', '스타태그', 'mezastar', 'tagstar', 'メザスタ', '寶可夢mezastar'],
  TagGame.frienda: ['프렌다', 'frienda', 'フレンダ', '프렌다픽'],
};

/// 검색어 속 게임 이름 → (그 게임, 이름을 뺀 나머지 검색어). 게임 이름이 없으면 null
(TagGame, String)? gameInQuery(String query) {
  final q = normalizeQuery(query);
  if (q.isEmpty) return null;
  for (final e in _gameWords.entries) {
    for (final w in e.value) {
      if (q.contains(w)) return (e.key, normalizeQuery(q.replaceFirst(w, '')));
      if (q.length >= 3 && w.startsWith(q)) return (e.key, ''); // 쓰는 중 (메자스 · fried)
    }
  }
  return null;
}

/// 모든 도감에서 [query] 에 맞는 칸 (같은 태그의 지역 인쇄는 지역 순서대로 모두)
List<TagCard> searchTags(List<TagBook> books, String query, {int limit = 60}) {
  final inGame = gameInQuery(query);
  final q = inGame?.$2 ?? normalizeQuery(query);
  if (q.isEmpty) return const [];
  final out = <TagCard>[];
  for (final b in books) {
    if (inGame != null && b.game != inGame.$1) continue;
    for (final c in b.cards) {
      if (c.searchText.contains(q)) {
        out.add(c);
        if (out.length >= limit) return out;
      }
    }
  }
  return out;
}
