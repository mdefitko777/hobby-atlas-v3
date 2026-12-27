// 컬렉션 규칙 — 여러 상품 중 가장 높은 상태 · 휴지통에 보일 것 · 바코드 겹침 (순수 Dart)
import '../data/user_store.dart';
import '../models.dart';
import 'kit_filter.dart' show comparePrice, currencyFor;
import 'preorder.dart';

/// 여러 상태 중 가장 높은 것 (구매함 > 좋아요 > 없음) — 도감 칸 · 작품 수집 수
CollectStatus bestStatus(Iterable<CollectStatus> all) {
  var best = CollectStatus.none;
  for (final s in all) {
    if (s == CollectStatus.owned) return s;
    if (s == CollectStatus.wanted) best = s;
  }
  return best;
}

/// 휴지통에 보여 줄 것: 지운 뒤 다시 좋아요 · 구매함에 넣지 않은 상품 → 구매함에서 지웠나
Map<String, bool> trashView(UserStore me) => {
  for (final e in me.trash.entries)
    if (me.statusOf(e.key) != CollectStatus.owned && me.statusOf(e.key) != CollectStatus.wanted)
      e.key: e.value.from == 'owned',
};

/// 바코드로 찾은 상품 중 이미 내 컬렉션에 있는 것 — 구매함 > 예약 > 좋아요 순으로 하나 (E-6b 겹침 경고)
typedef ScanDup = ({Kit kit, ScanDupKind kind, int quantity, Preorder? preorder});

enum ScanDupKind { owned, preorder, liked }

/// [kits] 에서 가장 "가진 쪽"인 상품 (없으면 null). [statusOf] = 앱 전체 상태(Marks.statusOf)
ScanDup? scanDuplicate(List<Kit> kits, UserStore me, CollectStatus Function(Kit) statusOf) {
  ScanDup? best;
  for (final k in kits) {
    final st = statusOf(k);
    final pre = me.preorderOf(k.id);
    final kind = switch (st) {
      CollectStatus.owned => ScanDupKind.owned,
      CollectStatus.wanted when pre != null && pre.active => ScanDupKind.preorder,
      CollectStatus.wanted => ScanDupKind.liked,
      CollectStatus.none => null,
    };
    if (kind == null) continue;
    if (best == null || kind.index < best.kind.index) {
      best = (kit: k, kind: kind, quantity: me.quantityOf(k.id), preorder: kind == ScanDupKind.preorder ? pre : null);
    }
  }
  return best;
}

/// 컬렉션 목록 정렬 (F-14) — 이름(name)을 local_state 'collection_sort' 에 적으니 바꾸지 않는다
enum CollectionSort { newest, bought, paidHigh, paidLow, arrival, release, priceLow, priceHigh }

/// 탭마다 고를 수 있는 정렬 (첫 것 = 기본)
const likedSorts = [CollectionSort.newest, CollectionSort.release, CollectionSort.priceLow, CollectionSort.priceHigh];
const ownedSorts = [
  CollectionSort.newest,
  CollectionSort.bought,
  CollectionSort.paidHigh,
  CollectionSort.paidLow,
  CollectionSort.release,
];
const preorderSorts = [CollectionSort.newest, CollectionSort.arrival, CollectionSort.release];

/// [kits] 를 [sort] 순서로 (newest = 받은 순서 그대로). 값이 없는 상품은 늘 뒤로, 같은 값은 받은 순서대로.
/// 구매가순은 [paid] — 적은 구매가, 없으면 목록 합계와 같은 어림값 (한 개 값)
List<Kit> sortCollection(List<Kit> kits, CollectionSort sort, UserStore me, {required int? Function(Kit) paid}) {
  if (sort == CollectionSort.newest) return kits;
  final currency = currencyFor(kits, null);
  final at = {for (final (i, k) in kits.indexed) k.id: i};
  int by<T extends Comparable<Object>>(T? a, T? b, {bool high = false}) {
    if (a == null || b == null) return a == b ? 0 : (a == null ? 1 : -1);
    return high ? b.compareTo(a) : a.compareTo(b);
  }

  String? text(String s) => s.isEmpty ? null : s;
  int compare(Kit a, Kit b) => switch (sort) {
    CollectionSort.newest => 0,
    CollectionSort.bought => by(text(me.boughtOrder(a.id).trim()), text(me.boughtOrder(b.id).trim()), high: true),
    CollectionSort.paidHigh => by<num>(paid(a), paid(b), high: true),
    CollectionSort.paidLow => by<num>(paid(a), paid(b)),
    CollectionSort.arrival => by(text(me.preorderOf(a.id)?.arrival ?? ''), text(me.preorderOf(b.id)?.arrival ?? '')),
    CollectionSort.release => by(text(a.date), text(b.date)),
    CollectionSort.priceLow => comparePrice(a, b, currency),
    CollectionSort.priceHigh => comparePrice(a, b, currency, high: true),
  };
  return [...kits]..sort((a, b) {
    final c = compare(a, b);
    return c != 0 ? c : at[a.id]!.compareTo(at[b.id]!);
  });
}

/// 컬렉션 넷째 줄 작은 탭 — 상품 유형을 셋으로 (2026-12-28 대개편: 전체 · 프라모델 · 완성품 · 굿즈)
const collectionKinds = ['프라모델', '완성품', '굿즈'];

/// 상품 하나의 컬렉션 종류 — 프라모델 · 완성품(피규어 · 액션 · 인형) · 그 밖은 굿즈
String collectionKindOf(Kit k) => switch (k.type) {
  '프라모델' => '프라모델',
  '피규어' || '액션' || '인형' => '완성품',
  _ => '굿즈',
};

/// 이 목록에 있는 종류만 (하나뿐이면 나눌 것이 없어 빈 목록 → 작은 탭은 「전체」 하나)
List<String> collectionKindsOf(Iterable<Kit> kits) {
  final have = {for (final k in kits) collectionKindOf(k)};
  if (have.length < 2) return const [];
  return [
    for (final c in collectionKinds)
      if (have.contains(c)) c,
  ];
}
