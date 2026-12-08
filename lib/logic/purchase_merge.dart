// 기기 구매함 ↔ json-server /purchases 맞추기 규칙 (순수 Dart).
// 상품마다 두 쪽 기록을 비교해 늦게 바꾼 쪽(updated_at)을 남긴다. 시각이 같으면 기기 쪽.
// 서버에는 구매함(owned)만 둔다 — 좋아요 · 지움 기록은 보내지 않고, 구매함에서 빼면 서버 줄도 지운다.
import '../data/purchase_repository.dart';
import '../json_util.dart';
import 'spend.dart' show entryQuantity;

/// 한 번 맞출 때 할 일
class PurchasePlan {
  const PurchasePlan({this.create = const [], this.update = const [], this.delete = const [], this.pull = const []});

  /// POST — 서버에 없는 구매함 상품
  final List<PurchaseRecord> create;

  /// PATCH — 기기 쪽이 늦게 바뀐 상품 (id 가 붙어 있다)
  final List<PurchaseRecord> update;

  /// DELETE — 기기에서 구매함에서 뺀 상품 · 같은 상품의 겹친 줄 (서버 id)
  final List<String> delete;

  /// 기기에 들일 것 — 서버 쪽이 늦게 바뀐 상품 · 기기에 없는 상품
  final List<PurchaseRecord> pull;

  bool get isEmpty => create.isEmpty && update.isEmpty && delete.isEmpty && pull.isEmpty;
  int get sent => create.length + update.length + delete.length;
}

/// 기기 기록 한 줄(UserStore items 모양 + 구매일 'bought_at') → 서버 기록. 빈 보관 장소 · 메모는 null
PurchaseRecord purchaseFromEntry(String kitId, Map<String, Object?> e, {String? id}) {
  String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
  return PurchaseRecord(
    id: id,
    kitId: kitId,
    quantity: entryQuantity(e),
    purchasePrice: switch (e['purchase_price']) {
      final num p => p.toInt(),
      _ => null,
    },
    storage: text(e['storage']),
    note: text(e['note']),
    boughtAt: text(e['bought_at']),
    updatedAt: jStr(e['updated_at']),
  );
}

/// 시각 비교 — 읽지 못하는 시각은 가장 옛날로 본다
int compareStamps(String a, String b) {
  final x = DateTime.tryParse(a)?.millisecondsSinceEpoch ?? 0;
  final y = DateTime.tryParse(b)?.millisecondsSinceEpoch ?? 0;
  return x.compareTo(y);
}

PurchasePlan planPurchaseSync(Map<String, Map<String, Object?>> local, List<PurchaseRecord> remote) {
  final create = <PurchaseRecord>[];
  final update = <PurchaseRecord>[];
  final delete = <String>[];
  final pull = <PurchaseRecord>[];

  // 같은 상품이 서버에 두 줄 이상(손으로 db.json 을 고쳤거나 두 기기가 동시에 POST) → 늦은 것 하나만 남긴다
  final byKit = <String, PurchaseRecord>{};
  for (final r in remote) {
    final had = byKit[r.kitId];
    if (had == null) {
      byKit[r.kitId] = r;
      continue;
    }
    final keep = compareStamps(r.updatedAt, had.updatedAt) > 0 ? r : had;
    final drop = identical(keep, r) ? had : r;
    byKit[r.kitId] = keep;
    if (drop.id != null) delete.add(drop.id!);
  }

  for (final kitId in {...local.keys, ...byKit.keys}) {
    final l = local[kitId];
    final r = byKit[kitId];
    final owned = l?['status'] == 'owned';
    if (r == null) {
      if (owned) create.add(purchaseFromEntry(kitId, l!));
      continue;
    }
    if (r.status != 'owned') continue; // 서버에 손으로 넣은 다른 상태는 건드리지 않는다
    if (l == null) {
      pull.add(r);
      continue;
    }
    final mine = purchaseFromEntry(kitId, l, id: r.id);
    final order = compareStamps(mine.updatedAt, r.updatedAt);
    if (order >= 0) {
      if (!owned) {
        if (r.id != null) delete.add(r.id!);
      } else if (!mine.sameValues(r) && r.id != null) {
        update.add(mine);
      }
    } else if (!owned || !mine.sameValues(r)) {
      pull.add(r);
    }
  }
  return PurchasePlan(create: create, update: update, delete: delete, pull: pull);
}
