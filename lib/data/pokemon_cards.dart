// 포켓몬 카드 도감 — Gunpula data/atlas/pokemon-cards-<지역>.json (app tool/cards_kr.py · tool/cards_tcgdex.py).
//   KR = 포켓몬코리아 카드 화면 (pokemoncard.co.kr), JP · TW · US = TCGdex (중국판은 그림이 없어 아직 없음). 스칼렛&바이올렛 · MEGA 시대.
// 지역마다 처음 열 때 받아 기기에 둔다 (lazyAuxFiles). 같은 카드의 다른 지역 판은 (탄 코드, 번호)로 맞춘다 —
// 한국 카드 그림 주소 · TCGdex 일본 · 대만 판은 일본 탄 코드(SV9 · M5 …)를 같이 쓴다. 미국 판은 따로.
import '../json_util.dart';
import 'catalog.dart';

/// 카드 지역 (화면 표시 = 코드)
enum CardRegion {
  kr('KR', '한국'),
  jp('JP', '일본'),
  tw('TW', '대만'),
  us('US', '미국');

  const CardRegion(this.code, this.label);
  final String code;
  final String label;

  String get file => 'atlas/pokemon-cards-$name.json';
}

class PokeCard {
  const PokeCard({
    required this.id,
    required this.region,
    required this.setId,
    required this.no,
    required this.name,
    required this.image,
    this.dex = 0,
    this.rarity = '',
    this.kind = '',
    this.hp = 0,
    this.illust = '',
  });

  /// 좋아요 · 구매함 키 (지역 + 카드 id)
  final String id;
  final CardRegion region;
  final String setId;

  /// 번호 (001/078 · 001)
  final String no;
  final String name;
  final String image;
  final int dex;
  final String rarity;
  final String kind;
  final int hp;
  final String illust;

  /// 다른 지역 판과 맞추는 열쇠: 일본 탄 코드 + 번호 (미국 판은 없음)
  String get matchKey {
    final n = int.tryParse(no.split('/').first.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (region == CardRegion.kr) {
      // …/wmimages/SV/SV9/SV9_001.webp → SV9
      final m = RegExp(r'/([A-Za-z0-9-]+)/[A-Za-z0-9-]+_\d+\.\w+$').firstMatch(image);
      return m == null ? '' : '${m.group(1)!.toUpperCase()}#$n';
    }
    if (region == CardRegion.us) return '';
    final code = setId.substring(setId.indexOf('-') + 1).toUpperCase();
    return '$code#$n';
  }

  /// 큰 그림 (TCGdex 는 high, 한국은 원본)
  String get large => image.endsWith('/low.webp') ? image.replaceFirst('/low.webp', '/high.webp') : image;
}

class CardSet {
  const CardSet({
    required this.id,
    required this.name,
    required this.date,
    required this.cover,
    required this.cards,
    this.total = 0,
  });
  final String id;
  final String name;
  final String date;
  final String cover;

  final List<PokeCard> cards;

  /// 줄 표시용 짧은 이름 — 「」 안 (MEGA 확장팩 「어비스아이」 → 어비스아이)
  String get shortName {
    final m = RegExp(r'[「『]([^」』]+)[」』]').firstMatch(name);
    return m == null ? name : m.group(1)!;
  }

  /// 정규 카드 수 (001/081 의 81) — 그다음 카드가 첫 일러스트 레어
  final int total;

  /// 표지 — 제품 그림, 없으면 첫 일러스트 레어(정규 수 + 1번째), 그것도 없으면 첫 카드 (포켓몬이 아니면 첫 포켓몬 카드).
  /// 맨 끝 카드는 금색 카드라 탄마다 비슷해 보여 쓰지 않는다
  String get image {
    if (cover.isNotEmpty) return cover;
    if (cards.isEmpty) return '';
    final n = total > 0 ? total : (int.tryParse(cards.first.no.split('/').last) ?? 0);
    final pick = n > 0 && n < cards.length ? cards[n] : cards.first;
    // 덱 · 세트는 그 자리가 트레이너스 카드라 세트마다 같은 그림이 된다 → 첫 포켓몬 카드
    if (pick.dex > 0) return pick.image;
    return cards.firstWhere((c) => c.dex > 0, orElse: () => pick).image;
  }
}

class CardBook {
  CardBook(this.region, this.sets);
  final CardRegion region;
  final List<CardSet> sets;

  Iterable<PokeCard> get cards => sets.expand((s) => s.cards);

  factory CardBook.fromJson(CardRegion region, Object? raw) {
    final sets = <CardSet>[];
    for (final s in jList(jMap(raw)['sets'])) {
      final m = jMap(s);
      final setId = jStr(m['id']);
      sets.add(
        CardSet(
          id: setId,
          name: jStr(m['name']),
          date: jStr(m['date']),
          cover: jStr(m['cover']),
          total: jInt(m['total']),
          cards: [
            for (final c in jList(m['cards']))
              if (jMap(c) case final j when jStr(j['img']).isNotEmpty)
                PokeCard(
                  id: '${region.name}:${jStr(j['id'])}',
                  region: region,
                  setId: setId,
                  no: jStr(j['no']),
                  name: jStr(j['name']),
                  image: jStr(j['img']),
                  dex: jInt(j['dex']),
                  rarity: jStr(j['rarity']),
                  kind: jStr(j['kind']),
                  hp: jInt(j['hp']),
                  illust: jStr(j['illust']),
                ),
          ],
        ),
      );
    }
    return CardBook(region, sets);
  }
}

/// 카드 도감 불러오기 (지역마다 한 번)
abstract final class PokemonCards {
  /// 화면 테스트에서 바꿔 끼운다
  static Future<Object?> Function(String file) source = Catalog.instance.aux;
  static final Map<CardRegion, Future<CardBook?>> _books = {};

  static void reset() => _books.clear();

  static Future<CardBook?> book(CardRegion r) => _books[r] ??= source(r.file).then((raw) {
    if (raw == null) {
      _books.remove(r); // 못 받았으면 다음에 다시
      return null;
    }
    return CardBook.fromJson(r, raw);
  });

  /// 있는 지역 전부 (수집 탭 · 다른 지역 판)
  static Future<List<CardBook>> all() async => [for (final b in await Future.wait(CardRegion.values.map(book))) ?b];
}
