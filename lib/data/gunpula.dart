// Gunpula 데이터(GitHub Pages) → 앱 모델용 가벼운 Map.
// 여기 함수는 compute() 안(다른 isolate)에서도 돌아가야 해서 Flutter 위젯 · 전역 상태를 쓰지 않는다.
import 'dart:convert';

import '../format.dart' show halfWidth;
import '../json_util.dart';
import '../logic/url_lookup.dart' show isListingUrl;
import '../logic/waves.dart' show waveKeyOf;
import 'gundam_atlas.dart' show atlasBoxartFile, atlasChaptersFile, atlasKitMsFile, atlasMsFile;

/// Gunpula 저장소의 Pages 주소. 데이터는 data/, 이미지는 app/assets/
const gunpulaBase = 'https://mdefitko777.github.io/Gunpula/';

/// Pages 가 안 될 때만 (raw 는 kits.json 을 압축하지 않으니 split 만 받는다)
const gunpulaRawBase = 'https://raw.githubusercontent.com/mdefitko777/Gunpula/main/';

/// raw 로 받은 파일 안의 보관 사진 경로(`./assets/catalog|kotobukiya-ac|bbx/…`)를 raw 주소로.
/// Pages 판은 이 사진들을 gunpula-img-N 저장소 주소로 바꿔 내보내지만 저장소 원본은 `./assets/…` 그대로이고,
/// 이 폴더들은 Pages 에 더는 없다 (Gunpula `scripts/publish_site.mjs`, 2026-11-11). 사진 원본은 저장소에 있으니 raw 로.
String rawAssetPaths(String json) => json.replaceAllMapped(
  RegExp(r'"\./assets/(catalog|kotobukiya-ac|bbx)/'),
  (m) => '"${gunpulaRawBase}app/assets/${m[1]}/',
);

/// Gunpula · 공식 페이지(프렌다 그림)에 보내는 User-Agent — Hobby Atlas 데이터 작업들과 같은 봇 이름 (브라우저인 척하지 않는다 · 웹은 바꿀 수 없다)
const gunpulaUserAgent = 'HobbyAtlasDataBot/1.0 (+https://github.com/mdefitko777/Gunpula)';

/// split/manifest.json 의 판 — `updated_at|total`, Gunpula 가 넣는 `content_hash`(split 파일 내용의 지문)가 있으면
/// `|hash` 를 붙인다. 같은 날 · 같은 상품 수로 파일만 바뀐 갱신(예: 조립 설명서 번호)도 다른 판으로 본다.
/// content_hash 가 양쪽 다 없으면 예전 모양 그대로라 같은 판 (알림 확인이 적어 둔 옛 판 표시와도 맞는다)
String manifestSignature(Object? manifest) {
  final m = jMap(manifest);
  final hash = '${m['content_hash'] ?? ''}';
  return '${m['updated_at']}|${m['total']}${hash.isEmpty ? '' : '|$hash'}';
}

/// 매일 갱신되는 순서대로 받는 파일들 (kits.json · search-index.json 은 받지 않는다).
/// 새 소식 피드는 여기서 받지 않는다 — 알림 확인(lib/background/catalog_check_worker.dart)이 manifest 가 바뀔 때 한 번만 받는다.
/// 이 중 내 채널만 받는다 (Catalog.wantedChannels) — 고르지 않은 채널은 상품 · 그 채널 보조 파일 모두 받지 않는다
const franchiseIds = ['gundam', 'beyblade', 'pokemon', 'armored_core', 'fate', 'madoka', 'lego', 'nintendo', 'effects'];

/// 예전에 받던 건담 도감 파일 (gget) — 기기 캐시에서 지운다
const retiredAuxFiles = ['gget-units.json', 'gget-kit-map.json', 'gget-series-sections.json'];

/// 상품 매핑(compute)에만 쓰는 보조 파일 — 메모리에 두지 않고, 판이 같은 날 이것만 바뀌어도 따로 받지 않는다 (상품과 같이 녹는다).
/// 기기에는 둔다: 나중에 채널을 더할 때 다시 받지 않게
const mapOnlyAuxFiles = {'grades.json', 'kit-first-seen.json', atlasBoxartFile};

const auxFiles = [
  'grades.json',
  'kit-first-seen.json',
  'announcements.json',
  // 예고의 상품 소개 (공식 상품 페이지 글 · 사진, lib/data/announcement_details.dart — 없으면 404 → 버튼 숨김)
  'announcement-details.json',
  'atlas-groups.json',
  // 건담 도감 (lib/data/gundam_atlas.dart): MS 마스터 · 상품↔MS 연결 · 박스 아트(매핑 때만)
  atlasMsFile,
  atlasKitMsFile,
  atlasBoxartFile,
  atlasChaptersFile, // 화수 · 장 묶음 + 기체 종류 (없으면 404 → 그 보기만 숨김)
  'bbx-database.json',
  // 합쳐진 · 빠진 kit_id (Gunpula 정리 때 생김) — 저장된 기록을 남은 상품으로 옮긴다
  'kit-aliases.json',
  // 엔 → 원 (구매가를 안 적은 상품은 정가 × 환율로 지출에 넣는다)
  'exchange-rates.json',
  // 포켓몬 메자스타 (한국 · 홍콩 · 대만 / 일본) · 프렌다 태그 도감 (lib/data/tag_atlas.dart)
  'atlas/mezastar-intl.json',
  'atlas/mezastar-jp.json',
  'atlas/pokemon-frienda.json',
  // 포켓몬 도감 1~1025 (lib/data/pokedex.dart): 종 한 줄씩 · 이름 표 (네 말)
  pokedexFile,
  pokedexNamesFile,
  // 재판매(再販) 소식 — Gunpula 작업 중 (없으면 404 → 상세 · 캘린더의 재판매 칸만 숨김, lib/data/restocks.dart)
  'atlas/restocks.json',
  // 작은 그림 목록 (원본 주소 → 사진 저장소의 400 px WebP, lib/logic/image_size.dart ThumbIndex) — Pages 에만 있다.
  // 없으면 404 → 원본 그대로
  thumbsFile,
];

/// 한 채널만 쓰는 보조 파일 → 그 채널. 내 채널이 아니면 받지 않고, 채널을 빼면 기기에서도 지운다.
/// 여기 없는 파일(예고 · 등급 · 작은 그림 목록 …)은 모든 채널이 같이 쓰는 작은 파일이라 늘 받는다
const auxChannel = {
  atlasMsFile: 'gundam',
  atlasKitMsFile: 'gundam',
  atlasBoxartFile: 'gundam',
  atlasChaptersFile: 'gundam',
  'bbx-database.json': 'beyblade',
  'atlas/mezastar-intl.json': 'pokemon',
  'atlas/mezastar-jp.json': 'pokemon',
  'atlas/pokemon-frienda.json': 'pokemon',
  pokedexFile: 'pokemon',
  pokedexNamesFile: 'pokemon',
};

/// 포켓몬 도감 파일 (Gunpula data/atlas — app tool/pokedex_atlas.py 가 만든다)
const pokedexFile = 'atlas/pokedex.json';
const pokedexNamesFile = 'atlas/pokedex-names.json';

/// 화면을 처음 열 때만 받아 기기에 두는 큰 파일 (매일 확인에서 빠진다): 도감 설명(말마다) · 기술 · 나오는 곳 · 카드
const lazyAuxFiles = [
  'atlas/pokedex-text-',
  'atlas/pokedex-moves.json',
  'atlas/pokedex-where.json',
  'atlas/pokemon-cards-', // 카드 도감 (지역마다, lib/data/pokemon_cards.dart)
];

/// [channels] 를 볼 때 받을 보조 파일 (auxFiles 순서 그대로)
List<String> auxFilesFor(Iterable<String> channels) => [
  for (final f in auxFiles)
    if (auxChannel[f] case final c when c == null || channels.contains(c)) f,
];

/// 보조 파일 이름 — 작은 그림 목록 (Gunpula publish_site.mjs 가 발행할 때 만든다)
const thumbsFile = 'thumbs.json';

/// `./assets/…` · `../app/assets/…` 처럼 Gunpula 웹앱 기준 상대 경로 → 전체 주소
String resolveAsset(Object? url) {
  if (url is! String || url.isEmpty) return '';
  if (url.startsWith('http')) return url;
  var u = url;
  if (u.startsWith('./')) u = u.substring(2);
  while (u.startsWith('../')) {
    u = u.substring(3);
  }
  return u.startsWith('app/') ? '$gunpulaBase$u' : '${gunpulaBase}app/$u';
}

/// 실제로 열어 보면 죽어 있는 이미지 주소 (Gunpula 실측: 403 · 503 · 가짜 도메인 · 만료된 서명)
/// www.goodsmile.com 은 점검(2026-10-23 ~ 11-06) 동안 넣었다가 뺐다 — 돌아온 뒤 Fate · 마도카 상세 사진
/// 1,900여 장이 이 규칙에 걸려 대표 사진 한 장만 보였다
bool deadImage(String url) =>
    url.contains('internal-pbn') ||
    url.contains('Expires=') ||
    url.contains('bandai-hobby.net') ||
    url.contains('pokemon.hgodo.com');

/// 이름에 남은 HTML 엔티티 (포켓몬센터 「Pok&eacute;mon」 · &amp; · &#39; …)
String unescapeHtml(String s) {
  if (!s.contains('&')) return s;
  return s.replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (m) {
    final e = m.group(1)!;
    if (e.startsWith('#')) {
      final v = e.startsWith('#x') || e.startsWith('#X')
          ? int.tryParse(e.substring(2), radix: 16)
          : int.tryParse(e.substring(1));
      return v == null ? m.group(0)! : String.fromCharCode(v);
    }
    return _entities[e] ?? m.group(0)!;
  });
}

const _entities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'eacute': 'é',
  'Eacute': 'É',
  'egrave': 'è',
  'aacute': 'á',
  'iacute': 'í',
  'oacute': 'ó',
  'uacute': 'ú',
  'auml': 'ä',
  'ouml': 'ö',
  'uuml': 'ü',
  'times': '×',
  'hellip': '…',
  'ndash': '–',
  'mdash': '—',
  'rsquo': '’',
  'lsquo': '‘',
  'rdquo': '”',
  'ldquo': '“',
  'hearts': '♥',
  'star': '☆',
};

/// 4개 언어 이름 중 [order] 순서로 처음 있는 것
String pickName(Object? names, [List<String> order = const ['ko', 'ja', 'en', 'zh']]) {
  final m = jMap(names);
  for (final l in order) {
    final s = jStr(m[l]).trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

// ── 라인 · 상품 유형 (grades.json 의 한국어 이름은 새 등급에만 있다) ────────────────
const _lineLabels = {
  'GUNDAM_MERCH': '굿즈',
  'ROBOT_SPIRITS': 'ROBOT魂',
  'NG': 'No Grade',
  'OPTION_PARTS': '옵션 파츠',
  'METAL_BUILD': 'METAL BUILD',
  'METAL_ROBOT': 'METAL ROBOT魂',
  'MSE': 'MS 앙상블',
  'CONVERGE': 'CONVERGE',
  'GSF': '가샤폰 전사 f',
  'GFRAME': 'G FRAME FA',
  'SH_FIGUARTS': 'S.H.Figuarts',
  'MOBILITY': 'MOBILITY JOINT',
  'ARTIFACT': '건담 아티팩트',
  'SUPERIOR': 'Superior Define',
  'HIRM': 'Hi-Resolution Model',
  'FIGUARTS_MINI': 'Figuarts mini',
  'GFF': 'GUNDAM FIX FIGURATION',
  'GUNDAM_UNIVERSE': 'GUNDAM UNIVERSE',
  'METAL_STRUCTURE': 'METAL STRUCTURE',
  'CHOGOKIN': '超合金',
  'NXEDGE': 'NXEDGE STYLE',
  'TAMASHII_OTHER': '魂 기타',
  'GANSO_SD': '元祖 SD',
  'FATE_GOODS': '굿즈',
  'FATE_SCALE': '스케일',
  'FATE_MINI': '미니 · 트레이딩',
  'FATE_PLUSH': '인형',
  'NENDOROID': '넨도로이드',
  'FATE_ACTION': '액션 피규어',
  'FATE_PRIZE': '경품',
  'FATE_GASHAPON': '가샤폰',
  'MADOKA_SCALE': '스케일',
  'MADOKA_ACTION': '액션 피규어',
  'MADOKA_PRIZE': '경품',
  'MADOKA_MINI': '미니 · 트레이딩',
  'MADOKA_PLUSH': '인형',
  'LEGO_SET': '세트',
  'LEGO_MINIFIG': '미니피규어',
  'LEGO_GEAR': '굿즈',
  'LEGO_BOOK': '책 · 화보',
  'LEGO_PARTS': '부품',
  'ICHIBAN_KUJI': '제일복권',
  'POKE_PLUSH': '봉제인형',
  'POKE_GASHAPON': '가샤폰',
  'POKE_GOODS': '굿즈',
  'BEYBLADE_GOODS': '굿즈',
  'POKE_MONCOLLE': '몬콜레',
  'POKE_FIGURE': '피규어',
  'POKEPLA': '포켓프라',
  'POKE_PRIZE': '경품',
  'POKE_KUJI': '제일복권',
  'ACVI': 'V.I.',
  'AC30MM': '30MM',
  'AC_SMP': 'SMP',
  'AC_SHOKUGAN': '식완',
  // 닌텐도 (Gunpula nintendo — 닌텐도 스토어 한국 · nintendo.com/kr, 계약 2026-11-14)
  'NIN_GAME': '게임',
  'NIN_HW': '본체 · 주변기기',
  'NIN_AMIIBO': 'amiibo',
  'NIN_GOODS': '굿즈',
  // 닌텐도 피규어 · 인형 (Gunpula 2026-11-19) — grades.json 에 이름이 오기 전에도 코드 그대로 보이지 않게, Fate · 마도카와 같은 이름
  'NIN_SCALE': '스케일',
  'NIN_ACTION': '액션 피규어',
  'NIN_MINI': '미니 · 트레이딩',
  'NIN_PRIZE': '경품',
  'NIN_PLUSH': '인형',
  'NIN_PLAMO': '프라모델',
  // 이펙트 (Gunpula effects, 계약 2026-11-15) — 계약에 이름이 정해진 두 라인만. 그 밖의 이펙트 등급(MODEROID_EFFECT …)은
  // grades.json name_ko 로 ([useGradeNames])
  'TAMASHII_EFFECT': '魂EFFECT',
  'GSC_SIMPLE_EFFECT': 'the simple effect',
};

/// grades.json 의 한국어 라인 이름 — 위 표에 없는 새 등급 코드만 (계약: 새 코드는 grades.json 에 ko · zh · ja 이름과 같이 온다).
/// 매핑(mapKitsJob)과 알림 피드(FeedItem.line)가 같은 이름을 쓰도록 둘 다 [lineLabel] 이 여기서 찾는다. isolate 마다 따로 채운다
final _gradeKo = <String, String>{};

/// 그 한국어 라인 이름 → 중국어 (grades.json name_zh) — 화면의 dataLabel(k.line) 이 찾게 catalog 가 번역 표에 더한다
final gradeZhNames = <String, String>{};

// 코드 그대로가 라인 이름인 분류 (HG · MG · RE100 · SDX · BEYBLADE_X …) — 다른 곳(OCR · 조립 여부)이 그 글자로 비교해서
// grades.json 에 한국어 이름이 생겨도 바꾸지 않는다
const _codeNamedCategories = {
  'core',
  'core_subline',
  'one_hundred',
  'sd',
  'historical',
  'special',
  'plastic_model',
  'tamashii_figure',
  'battle_toy',
};

/// grades.json (푼 JSON) 으로 [_gradeKo] · [gradeZhNames] 를 다시 채운다
void useGradeNames(Object? grades) {
  _gradeKo.clear();
  gradeZhNames.clear();
  for (final raw in jList(jMap(grades)['grades'])) {
    final g = jMap(raw);
    final code = jStr(g['code']);
    final ko = jStr(g['name_ko']).trim();
    if (code.isEmpty || ko.isEmpty || _lineLabels.containsKey(code)) continue;
    if (_codeNamedCategories.contains(jStr(g['category']))) continue;
    _gradeKo[code] = ko;
    final zh = jStr(g['name_zh']).trim();
    if (zh.isNotEmpty) gradeZhNames[ko] = zh;
  }
}

/// 전각 영숫자 → 반각 (ＨＧＵＣ → HGUC) — lib/format.dart
const _halfWidth = halfWidth;

/// 가게가 이름 앞에 붙이는 예약 말머리 (한국 포켓몬스토어 · 반다이 남코 코리아 몰)
final _shopPrefix = RegExp(r'^\[(예약 판매|예약판매|사전 예약)\]\s*');
final _hangul = RegExp(r'[가-힣]');

/// 세부 시리즈 이름 — 세부 시리즈가 실제로 갈리는 라인만 (그 밖의 subline 은 라인 풀네임 · 탄 번호 · 판매처라 버린다)
///   HG → HGUC · HGCE · HGBF · HGBD:R … / ROBOT魂 · METAL ROBOT魂 → ver. A.N.I.M.E. · Ka signature /
///   CONVERGE → CORE · SB · # / 超合金 → 超合金の塊 · 超合金魂 … /
///   BEYBLADE X → 상품 형태 (스타터 · 부스터 · 랜덤 부스터 · 세트 · 런처 · 도구 — 라인 BX · UX · CX 는 세대 쪽)
String cleanSubline(String subline, String code, String line, {String name = ''}) {
  final s = subline.trim();
  switch (code) {
    case 'HG':
      // subline 이 그냥 HG · 판매처면 이름 머리(ＨＧＵＣ · HGCE …, 전각도)에서
      for (final t in [s, _halfWidth(name.trim())]) {
        final m = RegExp(r'^HG[A-Z]+(?::[A-Z]+)?').firstMatch(t); // HGUC196 → HGUC
        if (m != null && m.group(0) != 'HG') return m.group(0)!;
      }
      return '';
    case 'ROBOT_SPIRITS' || 'METAL_ROBOT':
      if (s.contains('プレミアムバンダイ')) return '';
      if (s.contains('A.N.I.M.E')) return 'ver. A.N.I.M.E.';
      if (s.contains('Ka signature')) return 'Ka signature';
      return '';
    case 'CONVERGE':
      final rest = s.replaceFirst(RegExp(r'^FW GUNDAM CONVERGE\s*'), '').trim();
      return rest.isEmpty ? '' : 'CONVERGE $rest';
    case 'CHOGOKIN':
      return s == line ? '' : s;
    case 'BEYBLADE_X':
      return _beyForms[s.replaceFirst('BEYBLADE X ', '')] ?? '';
    case 'NIN_GAME' || 'NIN_HW':
      // 기종 (Nintendo Switch 2 · Nintendo Switch) — 같은 게임도 기종마다 따로 나온다
      final m = RegExp(r'Nintendo Switch(?:\s*2)?', caseSensitive: false).firstMatch(s);
      return m == null ? '' : (m.group(0)!.endsWith('2') ? 'Nintendo Switch 2' : 'Nintendo Switch');
    case 'NIN_AMIIBO':
      return s; // amiibo 시리즈 (슈퍼 스매시브라더스 시리즈 · amiibo 카드 …)
    case 'TAMASHII_EFFECT' || 'GSC_SIMPLE_EFFECT':
      // 맞춰 쓰는 피규어 라인 (지금 魂EFFECT 의 「… for S.H.Figuarts」). 작품이 없는 채널이라 세대 · 도감 칸도 이것으로 묶는다
      // (lib/data/derive/worlds.dart). subline 이 라인 이름뿐(옛 魂EFFECT)이면 이름의 「for …」 에서, 없으면 없음
      // 라인 이름(魂EFFECT · THE シンプルエフェクト …)은 세부 시리즈가 아니다 — 가타카나 エフェクト 도 같이 거른다
      if (s.isNotEmpty && s != line && !RegExp(r'EFFECT|エフェクト', caseSensitive: false).hasMatch(s)) return s;
      final m = RegExp(r'for\s*(S\.H\.\s*Figuarts|figma)', caseSensitive: false).firstMatch(_halfWidth(name));
      if (m == null) return '';
      return m.group(1)!.toLowerCase() == 'figma' ? 'figma' : 'S.H.Figuarts';
  }
  return '';
}

/// 베이 상품 형태 (Gunpula subline 'BEYBLADE X Starter' …)
const _beyForms = {'Starter': '스타터', 'Booster': '부스터', 'Random Booster': '랜덤 부스터', 'Set': '세트', 'Tool': '런처 · 도구'};

/// Gunpula 등급 코드가 상품 이름과 어긋나는 것 바로잡기 (이름이 더 정확하다 — 실제 데이터 점검 2026-11)
///   No Grade 안의 옵션 파츠(빌더즈 파츠 · BPHD) · 「1/144 HG …」(SEED 시절 HG) · 풀메카닉스 · 하이레조 /
///   Fate · 마도카 스케일 안의 미니 · 트레이딩 피규어 / Fate 굿즈 안의 봉제인형 /
///   피규어 칸에 들어온 평면 굿즈(아크릴 스탠드 · 스티커 · 브로마이드 · 액자 아트 · 시계)
String correctedCode(String code, String name) {
  final n = _halfWidth(name);
  if (_flatGoods.hasMatch(n)) {
    switch (code) {
      case 'POKE_FIGURE':
        return 'POKE_GOODS';
      case 'FATE_SCALE':
        return 'FATE_GOODS';
      case 'BEYBLADE_X':
        return 'BEYBLADE_GOODS';
    }
  }
  switch (code) {
    case 'NG':
      if (_optionParts.hasMatch(n)) return 'OPTION_PARTS';
      if (n.contains('フルメカニクス')) return 'FM';
      if (n.contains('ハイレゾリューション')) return 'HIRM';
      if (RegExp(r'(?:^|[\s/])HG\s').hasMatch(n)) return 'HG';
    case 'FATE_SCALE':
      if (_miniFigure.hasMatch(n)) return 'FATE_MINI';
    case 'MADOKA_SCALE':
      if (_miniFigure.hasMatch(n)) return 'MADOKA_MINI';
    case 'FATE_GOODS':
      if (n.contains('ぬいぐるみ') && !RegExp(r'バッ[グク]|ポーチ|収納').hasMatch(n)) return 'FATE_PLUSH';
  }
  return code;
}

// 평면 굿즈 — 피규어 이름엔 안 붙는 말만 (シールド · シールダー 는 베이 · 서번트 이름)
final _flatGoods = RegExp(
  r'アクリル(?:スタンド|アート|マスコット|パネル|ブロック)|アクスタ|아크릴 스탠드|ステッカー|ブロマイド|フレームアート|額装|'
  r'描き下ろしイラスト(?!.*(?:フィギュア|立体))|サーヴァントウォッチ|腕時計',
);

final _optionParts = RegExp(r'ビルダーズパーツ|BPHD|オプションパーツ');
final _miniFigure = RegExp(
  r'HELLO! GOOD SMILE|collection figure|collectible fig|trading fig|トレーディング|コレクションフィギュア|Piyokuru|CHILLfigg',
  caseSensitive: false,
);

String lineLabel(String code, String subline, String kitId) {
  if (code == 'BEYBLADE_X') {
    // beyblade-x-bx36 → BX · UX · CX
    final m = RegExp(r'^beyblade-x-([a-z]+)\d').firstMatch(kitId);
    if (m != null) return m.group(1)!.toUpperCase();
    return subline.replaceFirst('BEYBLADE X ', '');
  }
  if ((code == 'FATE_ACTION' || code == 'MADOKA_ACTION') && subline == 'figma') return 'figma';
  return _lineLabels[code] ?? _gradeKo[code] ?? code;
}

// 이름으로 가르는 상품 종류 — 굿즈 묶음(GUNDAM_MERCH · *_GOODS)에 카드 · 진짜 가샤폰이 섞여 있다
const _cardWords = ['カードダス', 'ウエハース', 'カードゲーム', 'カード', 'トレカ', 'TCG', '카드팩', '카드 게임'];
const _capsuleWords = ['ガシャポン', 'ガチャ', 'カプセル', '가샤폰', '캡슐'];
bool _hasAny(String name, List<String> words) => words.any(name.contains);

/// 굿즈 세부 종류 (Gunpula 레코드 goods_kind) → 한국어
const goodsKindLabels = {
  'ticket': '티켓 · 이벤트',
  'apparel': '의류',
  'household': '생활용품',
  'stationery': '문구',
  'acrylic': '아크릴',
  'accessory': '액세서리',
  'media_video': '블루레이 · DVD',
  'media_audio': '음반',
  'book': '책 · 화보',
  'pamphlet': '팸플릿',
  'food': '식품',
  'video_game': '게임',
  'board_game': '보드게임',
  'card_game': '카드 게임',
  'hobby_supply': '공구 · 재료',
  'other': '기타',
};

/// 상품 유형. [name] 은 일본어 이름 + 한국어 이름 (카드 · 가샤폰 낱말을 찾는다)
String typeLabel(String code, String category, [String name = '']) {
  // 가샤폰 = 캡슐 장난감만, 카드팩 · 웨하스 = 카드, 나머지 굿즈 (상품 이름이 묶음 코드보다 정확하다)
  if (_hasAny(name, _cardWords)) return '카드';
  if (code == 'GUNDAM_MERCH' || code.endsWith('_GOODS')) return _hasAny(name, _capsuleWords) ? '가샤폰' : '굿즈';
  switch (code) {
    case 'OPTION_PARTS':
      return '프라모델';
    case 'LEGO_SET':
      return '세트';
    case 'LEGO_MINIFIG':
      return '피규어';
    case 'LEGO_PARTS':
      return '부품';
    case 'LEGO_GEAR' || 'LEGO_BOOK':
      return '굿즈';
    case 'POKE_PLUSH' || 'FATE_PLUSH' || 'MADOKA_PLUSH':
      return '인형';
    case 'FATE_MINI' || 'MADOKA_MINI':
      return '피규어';
    case 'ICHIBAN_KUJI' || 'POKE_KUJI':
      return '제일복권';
    case 'FATE_PRIZE' || 'POKE_PRIZE' || 'MADOKA_PRIZE':
      return '경품';
    case 'POKE_MONCOLLE' || 'POKE_FIGURE':
      return '피규어';
    case 'FATE_ACTION' || 'MADOKA_ACTION':
      return '액션';
    case 'NIN_GAME':
      return '게임';
    case 'NIN_HW':
      return '본체 · 주변기기';
    case 'NIN_AMIIBO':
      return '피규어';
  }
  // 채널 머리만 다른 같은 종류 (NIN_PLUSH · NIN_PRIZE …) — 새 채널 등급이 grades.json 분류(other)로 굿즈가 되지 않게
  // (2026-11-19 감사: 닌텐도 인형 · 경품 · 프라모델이 다 피규어 · 굿즈로 묶였다). 이름은 Fate · 마도카와 같다
  if (code.endsWith('_PLUSH')) return '인형';
  if (code.endsWith('_PRIZE')) return '경품';
  if (code.endsWith('_PLAMO')) return '프라모델';
  if (code.endsWith('_ACTION')) return '액션';
  if (code.endsWith('_SCALE') || code.endsWith('_MINI')) return '피규어';
  return switch (category) {
    'core' || 'core_subline' || 'one_hundred' || 'sd' || 'historical' || 'special' || 'plastic_model' => '프라모델',
    'tamashii_figure' => '피규어',
    'shokugan' => '식완',
    'gashapon' => '가샤폰',
    'battle_toy' => '배틀 토이',
    _ => '굿즈',
  };
}

// ── 브랜드 (데이터에 제조사 칸이 없어 출처 사이트로 추정) ─────────────────────
const _brandBySource = {
  'bandai_spirits_products_jp': 'BANDAI SPIRITS',
  'bandai_hobby_pokemon_global': 'BANDAI SPIRITS',
  'bandai_hobby_pokemon_satellite': 'BANDAI SPIRITS',
  'tamashii_web_jp': 'TAMASHII NATIONS',
  'tamashii_web_fate_jp': 'TAMASHII NATIONS',
  'p_bandai_jp': '프리미엄 반다이',
  'p_bandai_wayback': '프리미엄 반다이',
  'banpresto_prize_jp': 'BANPRESTO',
  'banpresto_prize_fate_jp': 'BANPRESTO',
  'ichiban_kuji_jp': 'BANPRESTO',
  'ichiban_kuji_fate_jp': 'BANPRESTO',
  'kotobukiya_armored_core_jp': 'KOTOBUKIYA',
  'kotobukiya_fate_jp': 'KOTOBUKIYA',
  'good_smile_fate_en': 'Good Smile',
  'good_smile_fate_global': 'Good Smile',
  'good_smile_global': 'Good Smile',
  'takara_tomy_pokemon_jp': 'TAKARA TOMY',
  'takara_tomy_beyblade_x_jp': 'TAKARA TOMY',
  'pokemon_center_jp': '포켓몬센터',
  'pokemon_store_kr': '포켓몬센터',
  'aniplex_plus_fate_jp': 'Aniplex',
  'aniplex_plus_madoka_jp': 'Aniplex',
  'tamashii_web_madoka_jp': 'TAMASHII NATIONS',
  'banpresto_prize_madoka_jp': 'BANPRESTO',
  'ichiban_kuji_madoka_jp': 'BANPRESTO',
  'kotobukiya_madoka_jp': 'KOTOBUKIYA',
  'good_smile_madoka_en': 'Good Smile',
  'alter_madoka_jp': 'ALTER',
  'furyu_madoka_jp': 'FuRyu',
  'furyu_prize_madoka_jp': 'FuRyu',
  'taito_prize_madoka_jp': 'TAITO',
  'sega_prize_madoka_jp': 'SEGA',
  'medicos_madoka_jp': 'MEDICOS',
  'banpresto_archive_madoka_jp': 'BANPRESTO',
  'bandai_spirits_madoka_jp': 'BANDAI SPIRITS',
  'claynel_madoka_jp': '클레넬',
  'shibuya_scramble_madoka_jp': 'SHIBUYA SCRAMBLE FIGURE',
  'prime1_madoka_jp': 'Prime 1 Studio',
  'megahouse_madoka_jp': 'MegaHouse',
  'bandai_candy_madoka_jp': '반다이 캔디',
  'gashapon_madoka_jp': '반다이 가샤폰',
  'sk_japan_madoka_jp': 'SK JAPAN',
  'movic_madoka_jp': 'MOVIC',
  'rebrickable_lego': 'LEGO',
  'bandai_gashapon_products_jp': '반다이 가샤폰',
  'bandai_gashapon_gundam_jp': '반다이 가샤폰',
  'bandai_candy_gundam_jp': '반다이 캔디',
  'bandai_candy_jp': '반다이 캔디',
  'nintendo_store_kr': 'Nintendo',
  'nintendo_kr': 'Nintendo',
  'bnkrmall_kr': '반다이남코코리아',
  'academy_kr': '아카데미과학',
  'tamashii_effect_jp': 'TAMASHII NATIONS',
  'good_smile_effects_jp': 'Good Smile',
};

/// 출처 사이트 → 브랜드. 표에 없으면 같은 사이트의 다른 출처(tamashii_<…> · good_smile_<…>)로 —
/// 새 채널의 출처 이름(이펙트는 tamashii_effect_jp)을 표가 아직 모를 때도 브랜드 칸이 비지 않게
String? brandOfSource(String id) =>
    _brandBySource[id] ??
    (id.startsWith('tamashii_') ? 'TAMASHII NATIONS' : (id.startsWith('good_smile_') ? 'Good Smile' : null));

// ── 파는 나라 (출처 사이트로) ─────────────────────────────────────────────
/// 출처 사이트 → 'kr' · 'jp' · 'both' · ''(모름: 레고 · 손으로 넣은 것 · 위키).
/// 한국 출처: pokemon_store_kr · bnkrmall_kr · academy_kr · nintendo_store_kr · nintendo_kr (Gunpula 2026-11-14) —
/// 앞으로 들어올 한국 가게도 Gunpula 가 `_kr` 로 끝나는 id 를 쓰면 따로 고치지 않아도 한국이 된다
String saleRegion(Iterable<String> sourceIds) {
  var kr = false;
  var jp = false;
  for (final id in sourceIds) {
    if (id.isEmpty || id == 'rebrickable_lego' || id.startsWith('manual') || id.contains('wiki')) continue;
    if (id.endsWith('_kr')) {
      kr = true;
    } else {
      jp = true; // 나머지는 일본 공식 · 가게 (_global · _en 도 일본 상품의 해외 페이지)
    }
  }
  return kr && jp ? 'both' : (kr ? 'kr' : (jp ? 'jp' : ''));
}

/// 같은 바코드의 한국 · 일본 상품을 짝짓는다 — 한국 포켓몬스토어와 일본 포켓몬센터에 같은 상품이 따로 들어와
/// 같은 카드가 둘 보였다 (2026-11-14 실측 211쌍). 일본 쪽이 여럿이면 `pokemon-center-<JAN>` 먼저.
/// 짝끼리 없는 나라 가격을 서로 채우고(환산하지 않은 진짜 가격), 한국 쪽 찾기 글자에 일본 쪽 것을 더한다
/// (일본어 이름으로 찾아도 보이는 카드 = 한국 쪽이 나오게). 일본어 원래 이름도 일본 쪽 것으로.
/// 두 나라 출처가 다 붙은 상품(region both — BNKR · 아카데미 가격이 일본 상품에 붙은 것)은 이미 두 정가라 일본 상품과는
/// 짝짓지 않는다. 같은 바코드의 한국 상품이 따로 있고 일본 짝이 없을 때만 그 한국 카드 뒤로 (한 카드 · 두 id 그대로)
void pairTwins(List<Map<String, Object?>> out) {
  final jpByJan = <String, Map<String, Object?>>{};
  final bothByJan = <String, Map<String, Object?>>{};
  for (final m in out) {
    final jan = jStr(m['jan']);
    if (jan.isEmpty) continue;
    if (m['region'] == 'both') bothByJan.putIfAbsent(jan, () => m);
    if (m['region'] != 'jp') continue;
    if (!jpByJan.containsKey(jan) || m['id'] == 'pokemon-center-$jan') jpByJan[jan] = m;
  }
  for (final kr in out) {
    final jan = jStr(kr['jan']);
    if (jan.isEmpty || kr['region'] != 'kr') continue;
    final jp = jpByJan.remove(jan) ?? bothByJan.remove(jan);
    if (jp == null) continue;
    kr['twin'] = jp['id'];
    jp['twin'] = kr['id'];
    kr['priceJpy'] ??= jp['priceJpy'];
    jp['priceKrw'] ??= kr['priceKrw'];
    kr['blob'] = '${kr['blob']} ${jp['blob']}';
    if (jStr(jp['nameJa']).isNotEmpty) kr['nameJa'] = jp['nameJa'];
  }
}

// ── JAN (바코드) — kit_id · 공식 주소 · 품번 · 사진 파일명에 숨어 있는 13자리 ─────
final _janRe = RegExp(r'(?<!\d)(4[59]\d{11})(?:000)?(?!\d)');

bool _eanOk(String s) {
  var t = 0;
  for (var i = 0; i < 12; i++) {
    t += (s.codeUnitAt(i) - 48) * (i.isOdd ? 3 : 1);
  }
  return (10 - t % 10) % 10 == s.codeUnitAt(12) - 48;
}

String findJan(Iterable<String> texts) {
  for (final s in texts) {
    for (final m in _janRe.allMatches(s)) {
      if (_eanOk(m.group(1)!)) return m.group(1)!;
    }
  }
  return '';
}

/// 박스 아트 한 개 (data/atlas/gundam-boxart.json)
/// kind '' = 상자 그림, 'dp' = 가샤폰 대지(세트 그림) → 대표 사진. 'maybe' = 확실하지 않음 → 사진 목록 끝에만.
typedef BoxArt = ({String url, String kind});

Map<String, BoxArt> parseBoxart(Object? json) => {
  for (final e in jMap(jMap(json)['boxart']).entries)
    if (resolveAsset(jMap(e.value)['url']) case final u when u.isNotEmpty && !deadImage(u))
      e.key: (url: u, kind: jStr(jMap(e.value)['kind'])),
};

/// 대표 사진 · 사진 목록 정하기 — 박스 아트가 있으면 그것이 먼저, 원래 대표 사진은 두 번째로 남긴다
({String cover, List<String> gallery}) pickCover({required String box, required List<String> gallery, BoxArt? art}) {
  final old = (box.isNotEmpty && !deadImage(box)) ? box : (gallery.isEmpty ? '' : gallery.first);
  final main = art != null && art.kind != 'maybe';
  final cover = main ? art.url : old;
  return (
    cover: cover,
    gallery: <String>{
      if (cover.isNotEmpty) cover,
      if (old.isNotEmpty) old,
      ...gallery,
      if (art != null && !main) art.url,
    }.take(10).toList(),
  );
}

/// 베이: 공식 사이트의 「パーツ詳細」 그림(블레이드 · 라쳇 · 비트 설명과 능력치, `_image/detail_BX54.png`)을
/// 상세 사진 맨 앞에 — 목록의 대표 사진은 그대로 상품 사진
List<String> partsFirst(List<String> gallery) {
  bool isParts(String u) => RegExp(r'/_image/detail_[^/]*$', caseSensitive: false).hasMatch(u);
  return [...gallery.where(isParts), ...gallery.where((u) => !isParts(u))];
}

/// compute() 작업: `split/kits-<franchise>.json` 한 개 → Kit.fromSlim 이 읽는 Map 목록
/// msg = {raw, grades, firstSeen, boxart?} (모두 JSON 글자 · boxart 는 건담만)
List<Map<String, Object?>> mapKitsJob(Map<String, String> msg) {
  final kits = jList(jMap(jsonDecode(msg['raw']!))['kits']);
  final boxart = msg['boxart'] == null ? const <String, BoxArt>{} : parseBoxart(jsonDecode(msg['boxart']!));
  final gradesJson = jsonDecode(msg['grades'] ?? '{}');
  // 이 isolate 의 라인 이름 표도 같은 grades.json 으로 (안 넘긴 테스트는 부른 쪽 표를 그대로)
  if (msg['grades'] != null) useGradeNames(gradesJson);
  final grades = {
    for (final g in jList(jMap(gradesJson)['grades']))
      if (jStr(jMap(g)['code']).isNotEmpty) jStr(jMap(g)['code']): jStr(jMap(g)['category']),
  };
  final firstSeen = jMap(jMap(jsonDecode(msg['firstSeen'] ?? '{}'))['dates']);
  final out = <Map<String, Object?>>[];
  for (final raw in kits) {
    final r = jMap(raw);
    final id = jStr(r['kit_id']);
    if (id.isEmpty) continue;
    final names = {for (final e in jMap(r['names']).entries) e.key: unescapeHtml(jStr(e.value))};
    // 가게 말머리 [예약 판매] · [사전 예약] 는 이름이 아니다 (예약 상태는 앱이 따로 보여 준다)
    for (final l in const ['ko', 'zh', 'ja']) {
      if (names[l] case final s?) names[l] = s.replaceFirst(_shopPrefix, '');
    }
    final series = jMap(r['series']);
    final labels = jMap(series['labels']);
    final code = correctedCode(jStr(r['grade_code']), jStr(names['ja']));
    final subline = jStr(r['subline']);
    final sourceUrls = jList(r['source_urls']).whereType<String>().toList();
    final images = jMap(r['images']);
    final box = resolveAsset(images['box_art_url']);
    final gallery = <String>[
      for (final g in jList(r['gallery_image_urls']))
        if (resolveAsset(g) case final u when u.isNotEmpty && !deadImage(u)) u,
    ];
    final pick = pickCover(box: box, gallery: gallery, art: boxart[id]);
    final cover = pick.cover;
    // 데이터의 jan 칸이 먼저 (한국 포켓몬스토어, 아직 일부만), 없으면 id · 주소 · 품번 · 원래 사진 주소에서
    // (한국 상품 사진의 원래 파일 이름이 바코드다: …/4521329340401.jpg)
    final ownJan = jStr(r['jan']);
    final jan = RegExp(r'^\d{13}$').hasMatch(ownJan) && _eanOk(ownJan)
        ? ownJan
        : findJan([
            id,
            ...sourceUrls,
            jStr(r['number']),
            jStr(images['box_art_url']),
            ...jList(images['cached_from']).whereType<String>(),
          ]);
    final sourceIds = [for (final s in jList(r['source_refs'])) jStr(jMap(s)['source_id'])];
    final pb = r['is_premium_bandai'] == true;
    final brands = <String>{for (final s in sourceIds) ?brandOfSource(s), if (pb) '프리미엄 반다이'}.toList();
    final pbInfo = jMap(r['premium_bandai']);
    // 레고는 세트 번호를 이름 앞에 (공식 · 수집가 표기 "75192 Millennium Falcon")
    final number = jStr(r['number']);
    final legoNo = jStr(r['franchise']) == 'lego' && number.isNotEmpty ? '$number ' : '';
    final name = '$legoNo${pickName(names)}';
    final nameJa = '$legoNo${pickName(names, const ['ja', 'en', 'ko'])}';
    final seriesLabel = pickName(labels);
    // 중국어 화면 (lib/l10n): Gunpula names.zh (번역이 아직이면 일본어 원문) · series.labels.zh.
    // 한글이 든 zh 는 Gunpula 가 ko 를 그대로 옮긴 것 (포켓몬스토어 한국 · 닌텐도 한국, 2026-11-20) — 없는 것으로 친다
    final zhNames = _hangul.hasMatch(names['zh'] ?? '') ? ({...names}..remove('zh')) : names;
    final nameZh = '$legoNo${pickName(zhNames, const ['zh', 'ja', 'en', 'ko'])}';
    final seriesZh = jStr(labels['zh']);
    final line = lineLabel(code, subline, id);
    final goodsKind = jStr(r['goods_kind']);
    // 이펙트 채널은 등급과 상관없이 유형 이펙트 — grades.json 분류(other)로는 굿즈가 된다 (피규어에 붙이는 부품이다)
    final type = jStr(r['franchise']) == 'effects'
        ? '이펙트'
        : goodsKind.isEmpty
        ? typeLabel(code, grades[code] ?? '', '${jStr(names['ja'])} ${jStr(names['ko'])}')
        : (goodsKind == 'card_game' ? '카드' : '굿즈');
    final other = <String>{
      jStr(names['en']),
      jStr(labels['ja']),
      jStr(labels['en']),
      jStr(r['work_title']),
      code,
      subline,
      // 상품 번호 · 형번 (레고 세트 번호 75192 …)으로도 찾는다
      if (number.isNotEmpty) number,
      if (jan.isNotEmpty) jan,
      ...brands,
    }.where((s) => s.isNotEmpty).toList();
    // 중국어는 뒤에 모은다 (zhKeywordsFrom) — 설명으로 찾기가 한국어 · 일본어 낱말을 중국어 이름의 일부에 맞추지 않게
    final keywords = [
      ...other,
      ...<String>{
        jStr(names['zh']),
        jStr(labels['zh']),
        // 중국어 별명 · 다른 지역 이름 (沙煲 · 海牛 …, Gunpula apply_zh_names.mjs search_zh) — 찾기에만
        ...jList(r['search_zh']).map(jStr),
      }.where((s) => s.isNotEmpty && !other.contains(s)),
    ];
    out.add({
      'id': id,
      'franchiseId': jStr(r['franchise']),
      'name': name,
      'nameZh': nameZh == name ? '' : nameZh,
      'nameJa': nameJa == name ? '' : nameJa,
      'series': seriesLabel,
      'seriesZh': seriesZh == seriesLabel ? '' : seriesZh,
      'seriesKey': jStr(series['key']),
      'line': line,
      'subline': cleanSubline(subline, code, line, name: jStr(names['ja'])),
      'wave': waveKeyOf(code, subline),
      'type': type,
      'scale': jStr(r['scale']) == 'non-scale' ? '' : jStr(r['scale']),
      'universe': jStr(r['universe']),
      'date': jStr(r['release_date']),
      'priceJpy': r['price_jpy'] is num ? (r['price_jpy']! as num).toInt() : null,
      'priceKrw': r['price_krw'] is num ? (r['price_krw']! as num).toInt() : null,
      'image': cover,
      'gallery': jStr(r['franchise']) == 'beyblade' ? partsFirst(pick.gallery) : pick.gallery,
      'limited': r['is_limited'] == true,
      'pb': pb,
      'pbOpens': jStr(pbInfo['order_opens_at']).split('T').first,
      'pbCloses': jStr(pbInfo['order_closes_at']).split('T').first,
      'officialUrl': sourceUrls.isEmpty ? '' : sourceUrls.first,
      // 공유로 받은 주소 찾기 (lib/logic/url_lookup.dart) — 목록 · 검색 페이지는 상품 하나를 가리키지 않아 뺀다
      'sourceUrls': [
        for (final u in sourceUrls)
          if (!isListingUrl(u)) u,
      ],
      // 굿즈 세부 종류 (티켓 · 의류 · 블루레이 …) — 데이터에 있으면 유형은 굿즈(카드 게임은 카드)
      'goodsKind': goodsKindLabels[jStr(r['goods_kind'])] ?? '',
      'jan': jan,
      'region': saleRegion(sourceIds),
      'brands': brands,
      'firstSeen': jStr(firstSeen[id]),
      'keywords': keywords,
      'zhKeywordsFrom': other.length,
      // 검색 글자 — 전각(ＨＷＳ Ｖｅｒ．Ｋａ · ［Ｕ.Ｃ.００８８］)도 반각으로 접어 'hws' · 'ver.ka' · '0088' 로 찾힌다 (검색어도 kitMatches 에서 접는다)
      'blob': _halfWidth([name, nameJa, seriesLabel, line, type, ...keywords].join(' ')).toLowerCase(),
      // 레고 보기 범위 (lib/logic/lego_scope.dart) — 세트 번호 · 등급 코드
      if (number.isNotEmpty) 'number': number,
      'gradeCode': code,
      if (r['manual_id'] is num) 'manualId': (r['manual_id']! as num).toInt(),
    });
  }
  pairTwins(out);
  if (msg['kitMs'] != null) {
    fillReferenceImages(out, jsonDecode(msg['kitMs']!), ms: msg['ms'] == null ? null : jsonDecode(msg['ms']!));
  }
  return out;
}

/// 사진이 하나도 없는 상품(옛 웹 한정 ROBOT魂 처럼 공식 목록에서 사라진 것)에 같은 기체(gundam-kit-ms)의
/// 다른 상품 대표 사진을 빌려 준다 — `imageRef: true` 로 표시해 상세가 "참고 그림" 이라고 알린다.
/// 고르는 순서: 그 기체의 역할 main 상품 먼저, 같은 역할 안에서는 파일 순서 → 상품이 그것 하나뿐이면
/// 도감 기체 그림 ([ms] = gundam-ms.json 의 icon)
void fillReferenceImages(List<Map<String, Object?>> out, Object? kitMs, {Object? ms}) {
  final links = jMap(jMap(kitMs)['links']);
  final template = jStr(jMap(ms)['icon_template']);
  final icons = <String, String>{
    for (final raw in jList(jMap(ms)['ms']))
      if (jStr(jMap(raw)['icon']) case final icon when icon.isNotEmpty && template.isNotEmpty)
        jStr(jMap(raw)['id']): template.replaceAll('{icon}', icon),
  };
  final byId = {for (final m in out) jStr(m['id']): m};
  final kitsByMs = <String, List<(String, bool)>>{};
  for (final e in links.entries) {
    for (final l in jList(e.value)) {
      final ms = jStr(jMap(l)['ms']);
      if (ms.isNotEmpty) (kitsByMs[ms] ??= []).add((e.key, jStr(jMap(l)['role']) == 'main'));
    }
  }
  for (final m in out) {
    if (jStr(m['image']).isNotEmpty) continue;
    final linked = [for (final l in jList(links[jStr(m['id'])])) jStr(jMap(l)['ms'])];
    String fromKits(String msId) {
      final kits = [...?kitsByMs[msId]];
      return [...kits.where((k) => k.$2), ...kits.where((k) => !k.$2)]
          .map((k) => byId[k.$1]?['imageRef'] == true ? '' : jStr(byId[k.$1]?['image']))
          .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    }

    final img = [
      ...linked.map(fromKits),
      ...linked.map((id) => icons[id] ?? ''),
    ].firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (img.isEmpty) continue;
    m['image'] = img;
    m['gallery'] = [img];
    m['imageRef'] = true;
  }
}
