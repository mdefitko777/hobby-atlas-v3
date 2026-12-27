// 컬렉션 넷째 줄 작은 탭 (2026-12-28 대개편): 전체 · 프라모델 · 완성품 · 굿즈
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/logic/collection_rules.dart';
import 'package:hobby_atlas/models.dart';

Kit _kit(String id, String type) => Kit.fromJson({'id': id, 'name': id, 'franchise': 'gundam', 'type': type})!;

void main() {
  test('유형 → 프라모델 · 완성품(피규어 · 액션 · 인형) · 그 밖은 굿즈', () {
    expect(collectionKindOf(_kit('a', '프라모델')), '프라모델');
    expect(collectionKindOf(_kit('b', '피규어')), '완성품');
    expect(collectionKindOf(_kit('c', '인형')), '완성품');
    expect(collectionKindOf(_kit('d', '카드')), '굿즈');
  });

  test('한 종류뿐이면 작은 탭을 나누지 않고, 여럿이면 정한 차례로', () {
    expect(collectionKindsOf([_kit('a', '프라모델'), _kit('b', '프라모델')]), isEmpty);
    expect(collectionKindsOf([_kit('d', '굿즈'), _kit('a', '프라모델')]), ['프라모델', '굿즈']);
  });
}
