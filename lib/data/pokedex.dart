// 포켓몬 도감 1~1025 — Gunpula data/atlas/pokedex*.json (app tool/pokedex_atlas.py 가 PokeAPI 표로 만든다).
//
//   Pokedex.load()            종 한 줄씩 + 이름 표 (내 채널에 포켓몬이 있으면 매일 확인 때 같이 받는다)
//   Pokedex.text(lang)        도감 설명 (게임마다) — 상세 › 정보를 처음 열 때 받아 기기에 둔다
//   Pokedex.moves()           기술 표 + 종마다 배우는 기술 — 상세 › 배틀
//   Pokedex.where()           종마다 나오는 곳 — 상세 › 서식지
//
// 도감 글은 앱 말(한 · 중)과 따로 네 말(한 · 중 · 일 · 영)에서 고른다 (UserStore.dexLang, 기기에만).
import 'dart:math' as math;

import '../json_util.dart';
import '../l10n/l10n.dart';
import 'catalog.dart';
import 'gunpula.dart';

/// 도감 말 — 화면 말과 따로 고른다
enum DexLang { ko, zh, ja, en }

extension DexLangInfo on DexLang {
  String get code => name;

  /// 고르는 메뉴에 그 말 자체로 쓴 이름
  String get selfName => switch (this) {
    DexLang.ko => '한국어',
    DexLang.zh => '中文',
    DexLang.ja => '日本語',
    DexLang.en => 'English',
  };

  /// 앱 화면 말에 맞춘 처음 값
  static DexLang get app => L10n.isZh ? DexLang.zh : DexLang.ko;
}

/// 네 말 글 하나 — 고른 말이 없으면 영어 → 한국어
String dexPick(Object? m, DexLang lang) {
  final map = jMap(m);
  for (final k in [lang.code, 'en', 'ko']) {
    final v = jStr(map[k]);
    if (v.isNotEmpty) return v;
  }
  return '';
}

/// 18 타입 (도감 파일의 영문 이름 그대로) — 순서 = 게임 순서
const dexTypes = [
  'normal', 'fire', 'water', 'electric', 'grass', 'ice', 'fighting', 'poison', 'ground', //
  'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy',
];

/// 세대 → 지역 이름 (한국어 원본, 화면에서 tr)
const dexRegions = ['관동', '성도', '호연', '신오', '하나', '칼로스', '알로라', '가라르', '팔데아'];

/// 그 세대의 첫 · 끝 번호
const dexGenRange = [
  (1, 151),
  (152, 251),
  (252, 386),
  (387, 493),
  (494, 649),
  (650, 721),
  (722, 809),
  (810, 905),
  (906, 1025),
];

/// 그림 주소 (PokeAPI sprites — 공식 그림 · HOME · 옛 게임 도트)
abstract final class DexArt {
  static const _base = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon';
  static String official(int id, {bool shiny = false}) =>
      '$_base/other/official-artwork${shiny ? '/shiny' : ''}/$id.png';
  static String home(int id, {bool shiny = false}) => '$_base/other/home${shiny ? '/shiny' : ''}/$id.png';
  static String icon(int id) => '$_base/versions/generation-vii/icons/$id.png';
}

/// 그림 모양 (상세 위 그림 아래 줄) — 그 지역 게임 도트 · HOME · 공식 그림. [upTo] 번호까지만 있다
enum DexArtStyle {
  kanto('관동', 151),
  hoenn('호연', 386),
  unova('하나', 649),
  home('HOME', 1025),
  official('공식', 1025);

  const DexArtStyle(this.label, this.upTo);
  final String label;
  final int upTo;

  String url(int id, {bool shiny = false}) => switch (this) {
    DexArtStyle.kanto => '${DexArt._base}/versions/generation-i/red-blue/transparent/$id.png', // 1세대는 이로치가 없다
    DexArtStyle.hoenn => '${DexArt._base}/versions/generation-iii/emerald${shiny ? '/shiny' : ''}/$id.png',
    DexArtStyle.unova => '${DexArt._base}/versions/generation-v/black-white/animated${shiny ? '/shiny' : ''}/$id.gif',
    DexArtStyle.home => DexArt.home(id, shiny: shiny),
    DexArtStyle.official => DexArt.official(id, shiny: shiny),
  };

  /// 도트 그림은 크게 늘리면 흐려지지 않게 (FilterQuality.none)
  bool get pixel => index <= DexArtStyle.unova.index;

  /// 뒷모습 — 게임 안 내 쪽 도트. HOME · 공식 그림은 뒷모습이 없어 블랙 · 화이트(649까지) · 최신 도트로
  String backUrl(int id, {bool shiny = false}) {
    final sh = shiny ? '/shiny' : '';
    return switch (this) {
      DexArtStyle.kanto => '${DexArt._base}/versions/generation-i/red-blue/transparent/back/$id.png',
      DexArtStyle.hoenn => '${DexArt._base}/versions/generation-iii/ruby-sapphire/back$sh/$id.png',
      _ when id <= 649 => '${DexArt._base}/versions/generation-v/black-white/animated/back$sh/$id.gif',
      _ => '${DexArt._base}/back$sh/$id.png',
    };
  }
}

/// 울음소리 (PokeAPI cries — 게임 안 소리, ogg)
String dexCryUrl(int id) => 'https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon/latest/$id.ogg';

/// 종 하나
class DexMon {
  DexMon({
    required this.id,
    required this.names,
    required this.genus,
    required this.types,
    required this.height,
    required this.weight,
    required this.gen,
    this.tags = const [],
    this.color = '',
    this.stats = const [0, 0, 0, 0, 0, 0],
    this.abilities = const [],
    this.hidden = const [],
    this.eggs = const [],
    this.from = 0,
    this.chain = 0,
    this.catchRate = 0,
    this.gender = -1,
    this.hatch = 0,
    this.growth = '',
    this.evo = const {},
    this.regional = const {},
    this.tier = const {},
  });

  factory DexMon.fromJson(Map<String, Object?> j) => DexMon(
    id: jInt(j['id']),
    names: jMap(j['name']),
    genus: jMap(j['genus']),
    types: [for (final t in jList(j['types'])) jStr(t)],
    height: (j['h'] as num?)?.toDouble() ?? 0,
    weight: (j['w'] as num?)?.toDouble() ?? 0,
    gen: jInt(j['gen']),
    tags: [for (final t in jList(j['tags'])) jStr(t)],
    color: jStr(j['color']),
    stats: [for (final s in jList(j['stats'])) jInt(s)],
    abilities: [for (final a in jList(j['abilities'])) jInt(a)],
    hidden: [for (final a in jList(j['hidden'])) jInt(a)],
    eggs: [for (final e in jList(j['eggs'])) jInt(e)],
    from: jInt(j['from']),
    chain: jInt(j['chain']),
    catchRate: jInt(j['catch']),
    gender: j['gender'] == null ? -1 : jInt(j['gender']),
    hatch: jInt(j['hatch']),
    growth: jStr(j['growth']),
    evo: jMap(j['evo']),
    regional: {for (final e in jMap(j['dex']).entries) e.key: jInt(e.value)},
    tier: {for (final e in jMap(j['tier']).entries) e.key: jStr(e.value)},
  );

  final int id;
  final Map<String, Object?> names;
  final Map<String, Object?> genus;
  final List<String> types;
  final double height;
  final double weight;
  final int gen;

  /// legendary · mythical · baby · pseudo(준전설 600족) · ultra(울트라비스트) · paradox(패러독스)
  final List<String> tags;
  final String color;

  /// HP · 공격 · 방어 · 특공 · 특방 · 스피드
  final List<int> stats;
  final List<int> abilities;
  final List<int> hidden;
  final List<int> eggs;

  /// 진화 전 (0 = 처음)
  final int from;
  final int chain;
  final int catchRate;

  /// -1 성별 없음, 0~8 = 암컷이 8분의 몇
  final int gender;
  final int hatch;
  final String growth;

  /// 진화 조건: lv · item · held · friend · move · time · trade · other
  final Map<String, Object?> evo;

  /// 지역 도감 번호 (kanto · paldea …)
  final Map<String, int> regional;

  /// Smogon 등급 — s 싱글 · d 더블 · n 내셔널 도감 (LC · NFE · ZU … OU · Uber)
  final Map<String, String> tier;

  String name(DexLang lang) => dexPick(names, lang);
  String genusOf(DexLang lang) => dexPick(genus, lang);
  int get total => stats.fold(0, (a, b) => a + b);
  String get no => 'No.${id.toString().padLeft(4, '0')}';

  /// 이름 검색 (네 말 아무거나 · 번호)
  bool matches(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return true;
    if (int.tryParse(s) == id) return true;
    return names.values.any((v) => jStr(v).toLowerCase().contains(s));
  }
}

/// 공을 던졌을 때 (HP 가득 · 몬스터볼 · 상태 이상 없음) 한 번에 잡힐 확률 — 3세대 이후 식, 0~1
double dexCatchChance(int rate) {
  if (rate <= 0) return 0;
  final a = rate / 3; // (3 · 최대 HP − 2 · HP) · 포획률 / (3 · 최대 HP), HP 가득
  if (a >= 255) return 1;
  final b = 1048560 / math.sqrt(math.sqrt(16711680 / a)); // 흔들림 한 번 통과 값 (3 · 4세대)
  return math.pow(b / 65536, 4).toDouble();
}

/// 포획률 계산 (도구 › 포획률) — [ball] 볼 배율, [hp] 남은 HP 0~1, [status] 상태 배율. 5세대 이후 식 (흔들림 4096 기준 대신 3 · 4세대 근사)
double dexCatchChanceWith(int rate, {double ball = 1, double hp = 1, double status = 1}) {
  if (rate <= 0) return 0;
  if (ball >= 255) return 1; // 마스터볼
  final a = (3 - 2 * hp.clamp(0.01, 1)) * rate * ball * status / 3;
  if (a >= 255) return 1;
  final b = 1048560 / math.sqrt(math.sqrt(16711680 / a));
  return math.pow(b / 65536, 4).toDouble();
}

/// 볼 (도구 › 포획률) — 아이템 그림 이름 · 한국어 이름 · 배율 · 조건
const dexBalls = [
  ('poke-ball', '몬스터볼', 1.0, ''),
  ('great-ball', '슈퍼볼', 1.5, ''),
  ('ultra-ball', '하이퍼볼', 2.0, ''),
  ('quick-ball', '퀵볼', 5.0, '첫 턴'),
  ('dusk-ball', '다크볼', 3.0, '밤 · 동굴'),
  ('net-ball', '넷트볼', 3.5, '물 · 벌레'),
  ('timer-ball', '타이머볼', 4.0, '10턴 뒤'),
  ('master-ball', '마스터볼', 255.0, ''),
];

/// 아이템 그림 (PokeAPI sprites)
String dexItemIcon(String name) => 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/$name.png';

/// 성장 빠르기별 레벨 [lv] 까지 필요한 경험치 (도구 › 경험 사탕)
int dexExpAt(String growth, int lv) {
  final n = lv.clamp(1, 100);
  final n3 = n * n * n;
  return switch (growth) {
    'fast' => (4 * n3) ~/ 5,
    'slow' => (5 * n3) ~/ 4,
    'medium-slow' => math.max(0, (6 * n3) ~/ 5 - 15 * n * n + 100 * n - 140),
    'slow-then-very-fast' => switch (n) {
      < 50 => n3 * (100 - n) ~/ 50,
      < 68 => n3 * (150 - n) ~/ 100,
      < 98 => n3 * ((1911 - 10 * n) ~/ 3) ~/ 500,
      _ => n3 * (160 - n) ~/ 100,
    },
    'fast-then-very-slow' => switch (n) {
      < 15 => n3 * ((n + 1) ~/ 3 + 24) ~/ 50,
      < 36 => n3 * (n + 14) ~/ 50,
      _ => n3 * (n ~/ 2 + 32) ~/ 50,
    },
    _ => n3, // medium
  };
}

/// 개체값 계산 (도구 › 개체값) — 실제 능력치 [stat] 이 나오는 개체값 범위 (없으면 null)
(int, int)? dexIvRange(int index, int base, int stat, {required int level, int ev = 0, double nature = 1}) {
  final ok = [
    for (var iv = 0; iv <= 31; iv++)
      if (dexStat(index, base, level: level, iv: iv, ev: ev, nature: nature) == stat) iv,
  ];
  return ok.isEmpty ? null : (ok.first, ok.last);
}

/// 포켓몬 GO 능력치 (본가 종족값에서 GO 식으로) — 공격 · 방어 · HP · 최대 CP (Lv 50, 개체값 15)
(int, int, int, int) dexGoStats(List<int> s) {
  if (s.length < 6) return (0, 0, 0, 0);
  final speed = 1 + (s[5] - 75) / 500;
  final hi = math.max(s[1], s[3]), lo = math.min(s[1], s[3]);
  final hi2 = math.max(s[2], s[4]), lo2 = math.min(s[2], s[4]);
  var atk = ((2 * ((7 * hi + lo) / 8)).round() * speed).round();
  var def = ((2 * ((5 * hi2 + 3 * lo2) / 8)).round() * speed).round();
  var hp = (s[0] * 1.75 + 50).floor();
  int cp(int a, int d, int h) {
    const m = 0.84029999; // Lv 50
    return math.max(10, ((a + 15) * math.sqrt(d + 15) * math.sqrt(h + 15) * m * m / 10).floor());
  }

  if (cp(atk, def, hp) > 4000) {
    // 너무 센 포켓몬은 9% 깎는다 (GO 규칙)
    atk = (atk * 0.91).round();
    def = (def * 0.91).round();
    hp = (hp * 0.91).round();
  }
  return (atk, def, hp, cp(atk, def, hp));
}

/// 능력치 계산 (개체값 · 노력치 · 성격 보정)
int dexStat(int index, int base, {required int level, int iv = 31, int ev = 0, double nature = 1}) {
  final core = ((2 * base + iv + ev ~/ 4) * level) ~/ 100;
  if (index == 0) return base == 1 ? 1 : core + level + 10; // HP (껍질몬은 늘 1)
  return ((core + 5) * nature).floor();
}

/// 도감 전체 — 종 · 이름 표
class Pokedex {
  Pokedex._(this.all, this._names) : _byId = {for (final m in all) m.id: m};

  /// 화면 테스트에서 바꿔 끼운다
  static AtlasLoader source = Catalog.instance.aux;
  static Future<Pokedex>? _loading;
  static final Map<String, Future<Object?>> _side = {};

  /// 테스트가 끝나면 비운다
  static void reset() {
    _loading = null;
    _side.clear();
  }

  static Future<Pokedex> load() => _loading ??= _load();

  static Future<Pokedex> _load() async {
    final raw = await source(pokedexFile);
    final names = await source(pokedexNamesFile);
    if (raw == null) {
      _loading = null; // 다음에 다시
      throw StateError('pokedex');
    }
    return Pokedex._([for (final j in jList(raw)) DexMon.fromJson(jMap(j))], jMap(names));
  }

  static Future<Object?> _lazy(String file) => _side[file] ??= source(file).then((v) {
    if (v == null) _side.remove(file); // 못 받았으면 다음에 다시
    return v;
  });

  /// 도감 설명: 번호 → [[게임 번호, 글] …] (게임 순서)
  static Future<Map<String, Object?>> text(DexLang lang) async =>
      jMap(await _lazy('atlas/pokedex-text-${lang.code}.json'));

  /// {moves: {번호: [타입, 분류, 위력, 명중, PP]}, learn: {종: {vg, m: [[기술, 방법, Lv] …]}}}
  static Future<Map<String, Object?>> moves() async => jMap(await _lazy('atlas/pokedex-moves.json'));

  /// 종 → {게임 번호: [[장소, 방법, 최저, 최고] …]}
  static Future<Map<String, Object?>> where() async => jMap(await _lazy('atlas/pokedex-where.json'));

  final List<DexMon> all;
  final Map<String, Object?> _names;
  final Map<int, DexMon> _byId;

  DexMon? operator [](int id) => _byId[id];

  /// 이름 표 하나 (type · egg · item · move · version · place · dex) 의 그 번호 이름
  String nameOf(String table, Object key, DexLang lang) => dexPick(jMap(_names[table])['$key'], lang);

  String typeName(String type, DexLang lang) => nameOf('type', type, lang);

  /// 특성 이름 · 설명
  (String, String) ability(int id, DexLang lang) {
    final a = jMap(jMap(_names['ability'])['$id']);
    return (dexPick(a['name'], lang), dexPick(a['text'], lang));
  }

  /// 성격 25 (번호 순): 이름 · 올리는 능력치 · 내리는 능력치 (1 HP … 6 스피드, 같으면 보정 없음)
  List<(int, String, int, int)> natures(DexLang lang) => [
    for (final e in jMap(_names['nature']).entries)
      (
        int.tryParse(e.key) ?? 0,
        dexPick(jMap(e.value)['name'], lang),
        jInt(jMap(e.value)['up']),
        jInt(jMap(e.value)['down']),
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  /// 그 게임 묶음(기술 표의 vg)에 든 게임 번호들
  List<int> versionsOf(int group) => [for (final v in jList(jMap(_names['versionGroup'])['$group'])) jInt(v)];

  /// 장소 찾는 방법 (walk · old-rod · surf …)
  String method(int id) => jStr(jMap(_names['method'])['$id']);

  /// 공격 타입 → 방어 타입 배율 (×1 이면 1)
  double efficacy(String attack, String defend) {
    final v = jMap(jMap(_names['efficacy'])[attack])[defend];
    return v == null ? 1 : jInt(v) / 100;
  }

  /// 이 종이 받는 배율 (두 타입 곱)
  double damageTo(DexMon m, String attack) => m.types.fold(1.0, (x, t) => x * efficacy(attack, t));

  /// 같은 진화 묶음을 단계별로: [[이상해씨], [이상해풀], [이상해꽃]] (갈래 진화는 같은 단계에 여럿)
  List<List<DexMon>> chainOf(DexMon m) {
    final same = all.where((x) => x.chain == m.chain).toList();
    final stages = <List<DexMon>>[];
    var cur = same.where((x) => x.from == 0 || !same.any((y) => y.id == x.from)).toList();
    final seen = <int>{};
    while (cur.isNotEmpty && stages.length < 4) {
      stages.add(cur);
      seen.addAll(cur.map((x) => x.id));
      cur = same.where((x) => !seen.contains(x.id) && cur.any((c) => c.id == x.from)).toList();
    }
    return stages;
  }
}

/// 보조 파일 읽기 (기본: Catalog.aux)
typedef AtlasLoader = Future<Object?> Function(String file);

/// 게임 로고 (assets/games, 2026-12-27 소안 도감_로고줄.png) — PokeAPI 게임 번호 → 파일 이름.
/// 한국어판이 있는 게임은 포켓몬코리아 상자 · 홍보 그림에서 따낸 한국어 로고, 없는 게임은 영어 공식 로고.
/// 추가 콘텐츠(갑옷의 외딴섬 · 碧の仮面 …)는 본편 로고로 묶는다. 콜로세움 · XD · 그린(일본) · 챔피언스는 로고가 없어 이름 글자.
const dexVersionLogos = {
  1: 'red',
  2: 'blue',
  3: 'yellow',
  4: 'gold',
  5: 'silver',
  6: 'crystal',
  7: 'ruby',
  8: 'sapphire',
  9: 'emerald',
  10: 'firered',
  11: 'leafgreen',
  12: 'diamond',
  13: 'pearl',
  14: 'platinum',
  15: 'heartgold',
  16: 'soulsilver',
  17: 'black',
  18: 'white',
  21: 'black2',
  22: 'white2',
  23: 'x',
  24: 'y',
  25: 'omegaruby',
  26: 'alphasapphire',
  27: 'sun',
  28: 'moon',
  29: 'ultrasun',
  30: 'ultramoon',
  31: 'letsgopikachu',
  32: 'letsgoeevee',
  33: 'sword',
  34: 'shield',
  35: 'sword',
  36: 'sword',
  37: 'brilliantdiamond',
  38: 'shiningpearl',
  39: 'legendsarceus',
  40: 'scarlet',
  41: 'violet',
  42: 'scarlet',
  43: 'scarlet',
  44: 'red',
  46: 'blue',
  47: 'legendsza',
  48: 'legendsza',
  50: 'shield',
  51: 'shield',
  52: 'violet',
  53: 'violet',
};

/// 게임 발매 순서 (PokeAPI 게임 번호는 발매 순이 아니다 — 일본판 레드 · 그린(44 · 45)이 뒤에 붙어 있다)
const dexVersionOrder = [
  44, 45, 46, 1, 2, 3, 4, 5, 6, 7, 8, 19, 9, 10, 11, 20, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25, 26, 27, //
  28, 29, 30, 31, 32, 33, 34, 35, 50, 36, 51, 37, 38, 39, 40, 41, 42, 52, 43, 53, 47, 48, 49,
];

/// 새 게임이 앞 (b 가 a 보다 새 것이면 양수)
int dexNewerFirst(int a, int b) {
  int at(int v) => switch (dexVersionOrder.indexOf(v)) {
    -1 => v,
    final i => i,
  };
  return at(b).compareTo(at(a));
}

/// 게임 로고 그림 (없으면 null)
String? dexVersionLogo(int version) => switch (dexVersionLogos[version]) {
  final String f => 'assets/games/$f.png',
  _ => null,
};

/// 로고가 같은 게임끼리 한 칸 (본편 + 추가 콘텐츠) — 묶음 열쇠
String dexVersionGroupKey(int version) => dexVersionLogos[version] ?? 'v$version';

/// 3D 지역 지도에서 열 수 있는 게임 → 지도 게임 이름 (지금은 관동만)
const dexMapVersions = {
  1: 'red',
  2: 'red',
  44: 'red',
  46: 'red',
  3: 'yellow',
  4: 'gold',
  5: 'gold',
  6: 'gold',
  10: 'firered',
  11: 'firered',
  15: 'heartgold',
  16: 'heartgold',
  31: 'lets-go-pikachu',
  32: 'lets-go-pikachu',
};
