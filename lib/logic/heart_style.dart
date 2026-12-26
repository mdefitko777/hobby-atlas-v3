// 하트 모양 — 사람마다 하트(호감도)를 어떤 그림으로 그릴지. 모양 id 글자 하나로 저장 · 동기화 · 같이 쓰는 도감에 싣는다.
// 2026-12-27 주인: 색 · 그라데이션 · 특별 · 몬스터볼 · 포켓몬(그림 종류 · 그림자) · 아이템 · 배지 · 리본 · 증표 · 타입,
//   전체 모양 하나 + 태그마다 따로 (따로 고른 것이 이긴다), 「포켓몬」 · 「포켓몬 그림자」 는 태그마다 그 포켓몬으로.
//
// 모양 id (글자 · 숫자 · : · - 만 — 서버도 같은 모양만 받는다):
//   base                      기본 (앱 포인트 색 ♥ — 밤 모드를 따른다)
//   c:<색> · g:<그라데이션> · s:<특별>     아래 표의 key
//   i:<아이템 파일>            PokeAPI sprites/items/<파일>.png (몬스터볼 · 사탕공예 · 나무열매 · 진화의 돌 · 사탕 · 메가스톤)
//   p:<번호>:<그림>            포켓몬 (번호 0 = 그 태그의 포켓몬, 그림 = dot · shiny · home · art · anim)
//   p:<번호>:shadow:<c:… | g:…>   포켓몬 그림자 (도트 모양을 그 색으로 채움)
//   bd:<번호> · r:<리본 파일> · m:<증표 파일> · t:<타입>
// 모르는 id(새 버전이 더한 색 등)는 기본으로 그린다.
library;

import '../data/pokemon_names.dart' show PokeArt, pokemonCount;
import '../json_util.dart';

/// 색 · 그라데이션 · 특별 한 칸 — 이름은 화면 말(한국어 · 간체), 색은 ARGB
class HeartSwatch {
  const HeartSwatch(this.key, this.ko, this.zh, this.colors, {this.shape = HeartShape.heart, this.glow, this.effect});
  final String key, ko, zh;

  /// 하나면 단색, 둘 이상이면 왼쪽 → 오른쪽 그라데이션
  final List<int> colors;
  final HeartShape shape;

  /// 둘레 빛 (네온 · 반짝)
  final int? glow;
  final HeartEffect? effect;
}

/// 특별 모양의 그림 — 하트 말고 다른 기호
enum HeartShape { heart, star, bolt, crown, diamond, snow, note, flower, sun, moon, sparkle, club, spade }

/// 특별 효과 — 테두리만 · 움직이는 무지개
enum HeartEffect { outline, holo }

const heartColors = [
  HeartSwatch('sky', '하늘', '天蓝', [0xFF378ADD]),
  HeartSwatch('berry', '딸기', '草莓', [0xFFE24B4A]),
  HeartSwatch('blossom', '벚꽃', '樱花', [0xFFED93B1]),
  HeartSwatch('lavender', '라벤더', '薰衣草', [0xFF7F77DD]),
  HeartSwatch('tangerine', '귤', '橘子', [0xFFEF9F27]),
  HeartSwatch('forest', '숲', '森林', [0xFF639922]),
  HeartSwatch('ink', '먹', '墨色', [0xFF444444]),
  HeartSwatch('choco', '초코', '巧克力', [0xFF8A5A3B]),
];

const heartGradients = [
  HeartSwatch('sunset', '노을', '晚霞', [0xFFF0997B, 0xFFD4537E]),
  HeartSwatch('sea', '바다', '大海', [0xFF378ADD, 0xFF5DCAA5]),
  HeartSwatch('aurora', '오로라', '极光', [0xFF97C459, 0xFF378ADD, 0xFF7F77DD]),
  HeartSwatch('rainbow', '무지개', '彩虹', [0xFFE24B4A, 0xFFEF9F27, 0xFFFAC775, 0xFF639922, 0xFF378ADD, 0xFF7F77DD]),
  HeartSwatch('cotton', '솜사탕', '棉花糖', [0xFFF4C0D1, 0xFFB5D4F4]),
  HeartSwatch('gold', '황금', '黄金', [0xFFFAC775, 0xFFBA7517]),
  HeartSwatch('night', '밤하늘', '夜空', [0xFF0C447C, 0xFF7F77DD]),
  HeartSwatch('flame', '불꽃', '火焰', [0xFFFAC775, 0xFFE24B4A]),
  HeartSwatch('mintchoco', '민트초코', '薄荷巧克力', [0xFF5DCAA5, 0xFF6B4430]),
  HeartSwatch('peach', '복숭아', '蜜桃', [0xFFFAD7C0, 0xFFF0997B]),
  HeartSwatch('lemon', '레몬', '柠檬', [0xFFFFF07A, 0xFF97C459]),
  HeartSwatch('grape', '포도', '葡萄', [0xFFD4537E, 0xFF3C3489]),
  HeartSwatch('silver', '은빛', '银色', [0xFFD3D1C7, 0xFF888780, 0xFFF1EFE8]),
  HeartSwatch('milk', '딸기우유', '草莓牛奶', [0xFFFFFFFF, 0xFFED93B1]),
  HeartSwatch('grass', '잔디', '草地', [0xFFC0DD97, 0xFF27500A]),
  HeartSwatch('lava', '용암', '熔岩', [0xFF412402, 0xFFD85A30, 0xFFFAC775]),
];

const heartSpecials = [
  HeartSwatch('neon', '네온', '霓虹', [0xFFFFFFFF, 0xFFF4C0D1], glow: 0xFFD4537E),
  HeartSwatch('outline', '테두리', '描边', [0xFFD4537E], effect: HeartEffect.outline),
  HeartSwatch('holo', '홀로', '镭射', [
    0xFFE24B4A,
    0xFFEF9F27,
    0xFF378ADD,
    0xFF7F77DD,
    0xFFE24B4A,
  ], effect: HeartEffect.holo),
  HeartSwatch('glint', '반짝', '闪耀', [0xFFFAC775, 0xFFFFFFFF, 0xFFFAC775], glow: 0xFFEF9F27),
  HeartSwatch('star', '별', '星星', [0xFFEF9F27], shape: HeartShape.star),
  HeartSwatch('bolt', '번개', '闪电', [0xFFFAC775, 0xFFEF9F27], shape: HeartShape.bolt),
  HeartSwatch('crown', '왕관', '王冠', [0xFFBA7517], shape: HeartShape.crown),
  HeartSwatch('diamond', '다이아', '方块', [0xFF5DCAA5, 0xFF378ADD], shape: HeartShape.diamond),
  HeartSwatch('snow', '눈꽃', '雪花', [0xFF85B7EB], shape: HeartShape.snow),
  HeartSwatch('note', '음표', '音符', [0xFF7F77DD], shape: HeartShape.note),
  HeartSwatch('flower', '꽃', '花朵', [0xFFED93B1], shape: HeartShape.flower),
  HeartSwatch('sun', '해', '太阳', [0xFFFAC775, 0xFFBA7517], shape: HeartShape.sun),
  HeartSwatch('moon', '달', '月亮', [0xFF3C3489, 0xFF7F77DD], shape: HeartShape.moon),
  HeartSwatch('sparkle', '반짝별', '星光', [0xFFD4537E, 0xFF7F77DD], shape: HeartShape.sparkle),
  HeartSwatch('club', '클로버', '梅花', [0xFFE24B4A], shape: HeartShape.club),
  HeartSwatch('spade', '스페이드', '黑桃', [0xFF444441], shape: HeartShape.spade),
];

final _swatches = {
  'c': {for (final s in heartColors) s.key: s},
  'g': {for (final s in heartGradients) s.key: s},
  's': {for (final s in heartSpecials) s.key: s},
};

/// 모양 묶음 (id 머리)
enum HeartGroup { base, color, gradient, special, item, pokemon, badge, ribbon, mark, type }

const _art = {
  'dot': PokeArt.dot,
  'shiny': PokeArt.shiny,
  'home': PokeArt.home,
  'art': PokeArt.art,
  'anim': PokeArt.anim,
  'shadow': PokeArt.shadow,
};

final _file = RegExp(r'^[a-z0-9-]{1,48}$');
final _word = RegExp(r'^[a-z]{1,16}$');

/// 모양 id 의 가장 긴 길이 (서버 검사와 같다)
const heartStyleMaxLength = 80;

final _idChars = RegExp(r'^[a-z0-9:-]{1,80}$');

/// 저장 · 동기화해도 되는 id 모양인가 — 이 버전이 모르는 모양(새 버전이 더한 색)도 지우지 않고 넘긴다
bool heartStyleIdOk(Object? id) => id is String && _idChars.hasMatch(id);

/// 태그마다 따로 고른 모양을 몇 장까지 싣나 (서버 검사와 같다)
const heartStyleMaxTags = 2000;

/// 모양 하나 — [id] 로 저장, [parse] 로 읽는다
class HeartStyle {
  const HeartStyle._(this.group, [this.key = '', this.dex = 0, this.art = PokeArt.dot, this.fill]);

  static const base = HeartStyle._(HeartGroup.base);
  const HeartStyle.color(String key) : this._(HeartGroup.color, key);
  const HeartStyle.gradient(String key) : this._(HeartGroup.gradient, key);
  const HeartStyle.special(String key) : this._(HeartGroup.special, key);
  const HeartStyle.item(String file) : this._(HeartGroup.item, file);
  const HeartStyle.badge(int n) : this._(HeartGroup.badge, '', n);
  const HeartStyle.ribbon(String file) : this._(HeartGroup.ribbon, file);
  const HeartStyle.mark(String file) : this._(HeartGroup.mark, file);
  const HeartStyle.type(String type) : this._(HeartGroup.type, type);

  /// 포켓몬 — [dex] 0 = 그 태그의 포켓몬 (자동). 그림자는 [fill](색 · 그라데이션 · 기본)으로 채운다
  const HeartStyle.pokemon(int dex, PokeArt art, {HeartStyle? fill})
    : this._(HeartGroup.pokemon, '', dex, art, art == PokeArt.shadow ? (fill ?? base) : null);

  final HeartGroup group;

  /// 색 · 그라데이션 · 특별의 key, 아이템 · 리본 · 증표 파일, 타입
  final String key;

  /// 포켓몬 번호 · 배지 번호
  final int dex;
  final PokeArt art;
  final HeartStyle? fill;

  /// 「포켓몬」 · 「포켓몬 그림자」 — 태그마다 그 태그의 포켓몬
  bool get auto => group == HeartGroup.pokemon && dex == 0;

  /// 색 · 그라데이션 · 특별의 칸 (나머지는 null)
  HeartSwatch? get swatch => switch (group) {
    HeartGroup.color => _swatches['c']![key],
    HeartGroup.gradient => _swatches['g']![key],
    HeartGroup.special => _swatches['s']![key],
    _ => null,
  };

  String get id => switch (group) {
    HeartGroup.base => 'base',
    HeartGroup.color => 'c:$key',
    HeartGroup.gradient => 'g:$key',
    HeartGroup.special => 's:$key',
    HeartGroup.item => 'i:$key',
    HeartGroup.pokemon => 'p:$dex:${art.name}${fill == null ? '' : ':${fill!.id}'}',
    HeartGroup.badge => 'bd:$dex',
    HeartGroup.ribbon => 'r:$key',
    HeartGroup.mark => 'm:$key',
    HeartGroup.type => 't:$key',
  };

  /// 글자 → 모양. 모르는 · 깨진 id 는 null (부르는 쪽이 다음 후보 · 기본으로)
  static HeartStyle? parse(Object? raw) {
    if (raw is! String || raw.isEmpty || raw.length > heartStyleMaxLength) return null;
    if (raw == 'base') return base;
    final i = raw.indexOf(':');
    if (i < 0) return null;
    final head = raw.substring(0, i), rest = raw.substring(i + 1);
    switch (head) {
      case 'c' || 'g' || 's':
        if (!_swatches[head]!.containsKey(rest)) return null;
        return HeartStyle._(switch (head) {
          'c' => HeartGroup.color,
          'g' => HeartGroup.gradient,
          _ => HeartGroup.special,
        }, rest);
      case 'i' || 'r' || 'm':
        if (!_file.hasMatch(rest)) return null;
        return HeartStyle._(switch (head) {
          'i' => HeartGroup.item,
          'r' => HeartGroup.ribbon,
          _ => HeartGroup.mark,
        }, rest);
      case 't':
        return _word.hasMatch(rest) ? HeartStyle.type(rest) : null;
      case 'bd':
        final n = int.tryParse(rest);
        return n != null && n >= 1 && n <= 999 && '$n' == rest ? HeartStyle.badge(n) : null;
      case 'p':
        final parts = rest.split(':');
        final dex = int.tryParse(parts.first);
        final art = parts.length > 1 ? _art[parts[1]] : null;
        // 새 포켓몬이 나와도 읽히게 번호는 넉넉히 (그림이 없으면 기본 하트로 그린다)
        if (dex == null || '$dex' != parts.first || dex < 0 || dex > pokemonCount + 500 || art == null) return null;
        if (art != PokeArt.shadow) return parts.length == 2 ? HeartStyle.pokemon(dex, art) : null;
        final fill = parts.length == 2 ? base : parse(parts.sublist(2).join(':'));
        if (fill == null || !const {HeartGroup.base, HeartGroup.color, HeartGroup.gradient}.contains(fill.group)) {
          return null;
        }
        return HeartStyle.pokemon(dex, art, fill: fill);
    }
    return null;
  }

  /// 자동(번호 0)이면 그 태그의 포켓몬 [dex] 로. 태그가 없는 곳(단계 칸 · 여러 장 바)은 그림자면 그 색 ♥, 아니면 기본 ♥
  HeartStyle forDex(int dex) {
    if (!auto) return this;
    if (dex > 0) return HeartStyle.pokemon(dex, art, fill: fill);
    return art == PokeArt.shadow ? fill ?? base : base;
  }

  @override
  bool operator ==(Object other) => other is HeartStyle && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

/// 한 사람의 하트 모양 — 전체 모양 + 태그마다 따로 (태그 id = 인쇄 id 의 @ 앞)
class HeartStyleSet {
  const HeartStyleSet({this.theme = '', this.tags = const {}});

  /// 전체 모양 id ('' = 아직 안 고름 → 기본)
  final String theme;
  final Map<String, String> tags;

  static const none = HeartStyleSet();

  /// 이 태그 하트의 모양 — 태그마다 고른 것 → 전체 모양 → 기본. 자동이면 그 태그의 포켓몬 [dex] 로
  HeartStyle styleFor({String? tagId, int dex = 0}) => heartStyleOf(theme: theme, tags: tags, tagId: tagId, dex: dex);

  /// 같이 쓰는 도감 서버 모양 {t, tags} — id 모양이 아닌 것은 버리고 [heartStyleMaxTags] 장까지
  static HeartStyleSet? parse(Object? raw) {
    if (raw is! Map) return null;
    final tags = <String, String>{};
    for (final e in jMap(raw['tags']).entries) {
      if (tags.length >= heartStyleMaxTags) break;
      final v = e.value;
      if (e.key.startsWith('mz-') && e.key.length <= 120 && heartStyleIdOk(v)) tags[e.key] = v as String;
    }
    final t = raw['t'];
    return HeartStyleSet(theme: heartStyleIdOk(t) ? t as String : '', tags: tags);
  }

  Map<String, Object?> toJson() => {'t': theme, 'tags': tags};

  @override
  bool operator ==(Object other) =>
      other is HeartStyleSet &&
      other.theme == theme &&
      other.tags.length == tags.length &&
      tags.entries.every((e) => other.tags[e.key] == e.value);

  @override
  int get hashCode => Object.hash(theme, tags.length);
}

/// 이 태그 하트의 모양 — [tags] 에 고른 것이 이기고, 없으면 [theme], 둘 다 못 읽으면 기본.
/// 자동(「포켓몬」 · 「포켓몬 그림자」)은 [dex] 로 그 태그의 포켓몬이 된다
HeartStyle heartStyleOf({String? theme, Map<String, String> tags = const {}, String? tagId, int dex = 0}) {
  final own = tagId == null ? null : HeartStyle.parse(tags[tagId]);
  return (own ?? HeartStyle.parse(theme) ?? HeartStyle.base).forDex(dex);
}
