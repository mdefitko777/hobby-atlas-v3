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
}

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
