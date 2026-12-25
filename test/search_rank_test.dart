// 검색 관련순 · 「혹시 ○○?」 (2026-12-25 사용자 시험: 「에어리얼」에 옷이 먼저, 「에어리엘」은 0개)
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/logic/kit_rules.dart';
import 'package:hobby_atlas/models.dart';

Kit _k(String id, String name, {String type = '프라모델'}) => Kit(
  id: id,
  franchiseId: 'gundam',
  name: name,
  nameJa: '',
  series: '수성의 마녀',
  line: '',
  type: type,
  scale: '',
  universe: '',
  date: '2026-11-01',
  priceJpy: null,
  image: '',
  gallery: const [],
  limited: false,
  pb: false,
  status: CollectStatus.none,
  wantedQty: 0,
  recent: false,
  month: false,
  market: null,
  keywords: const [],
  blob: '${name.toLowerCase()} 수성의 마녀',
);

void main() {
  final shirt = _k('shirt', 'STRICT-G 건담 에어리얼 티셔츠', type: '굿즈');
  final hg = _k('hg', 'HG 건담 에어리얼');
  final calib = _k('calib', 'HG 건담 캘리번');

  test('관련순: 같은 이름 칸이면 프라모델이 굿즈보다 앞', () {
    final list = [shirt, hg]..sort((a, b) => kitRelevance(b, '에어리얼').compareTo(kitRelevance(a, '에어리얼')));
    expect(list.first.id, 'hg');
  });

  test('관련순: 이름에 없는 상품(작품으로만 찾힌 것)은 뒤', () {
    expect(kitRelevance(hg, '에어리얼'), greaterThan(kitRelevance(calib, '에어리얼')));
  });

  test('혹시: 글자 하나 틀리면 고친 검색어, 맞으면 null', () {
    final kits = [shirt, hg, calib];
    expect(didYouMean(kits, '에어리엘'), '에어리얼');
    expect(didYouMean(kits, 'hg 에어리엘'), 'hg 에어리얼');
    expect(didYouMean(kits, '에어리얼'), isNull);
    expect(didYouMean(kits, '자쿠'), isNull);
  });
}
