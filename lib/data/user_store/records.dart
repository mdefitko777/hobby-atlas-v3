// 구매일 · 직접 연결한 바코드 · 컬렉션 정렬 (기기 local_state) — UserStore 의 한 부분
//   bought_at       {kit_id: YYYY-MM-DD}    구매함에 넣은 날 (고칠 수 있다)
//   barcodes        {바코드 13자리: kit_id}   데이터에 없는 바코드를 내가 상품에 연결한 것
//   collection_sort {탭 이름: 정렬 이름}        기기에만
// 수집 기록(items[kit_id])에 칸을 더하지 않는 까닭은 kit_progress 와 같다 (옛 앱이 모르는 칸을 버린다).
// 앞의 둘은 lib/sync/device_state.dart 의 deviceSections 로 기기끼리 맞춘다.
part of '../user_store.dart';

mixin _Records on ChangeNotifier {
  void _changed();
  Map<String, Object?>? entry(String kitId);

  final Map<String, String> boughtAt = {};
  final Map<String, String> barcodes = {};
  final Map<String, String> collectionSort = {};

  /// 이 상품의 구매일 'YYYY-MM-DD' (lib/logic/spend.dart boughtDayOf)
  String boughtDay(String kitId) => boughtDayOf(boughtAt[kitId], entry(kitId));

  /// 최근에 산 순서로 세울 때의 열쇠 — 구매일, 같은 날은 기록을 바꾼 순서
  String boughtOrder(String kitId) => '${boughtDay(kitId)} ${jStr(entry(kitId)?['updated_at'])}';

  void setBoughtDay(String kitId, String day) {
    if (!isDayKey(day) || boughtAt[kitId] == day) return;
    boughtAt[kitId] = day;
    _changed();
  }

  /// 기록을 바꾸기 바로 전에 부른다 (화면에 알리는 것은 부른 쪽).
  /// - 구매함에 있던 상품: 구매일이 아직 없으면 지금까지 보이던 날로 굳힌다 — 값 · 메모를 고쳐도 산 달이 옮겨 가지 않게
  /// - [owned] 새로 구매함에 넣는다: 오늘. 빼고 [UserStore.trashDays] 일 안에 다시 넣으면 (되돌리기 · 휴지통 복원) 앞의 날 그대로
  void _stampBought(String kitId, {bool owned = false}) {
    final old = entry(kitId);
    if (old?['status'] == 'owned') {
      final day = boughtDay(kitId);
      if (day.isNotEmpty) boughtAt.putIfAbsent(kitId, () => day);
      return;
    }
    if (!owned) return;
    final left = DateTime.tryParse(jStr(old?['updated_at']));
    final before = boughtAt[kitId];
    final back =
        left != null &&
        before != null &&
        DateTime.now().difference(left).inDays < UserStore.trashDays &&
        before != dayKey(left.toLocal()); // 넣은 날 바로 뺀 것은 잘못 누른 것 — 그날을 산 날로 남기지 않는다
    if (!back) boughtAt[kitId] = dayKey(appNow());
  }

  void linkBarcode(String code, String kitId) {
    if (code.isEmpty || kitId.isEmpty || barcodes[code] == kitId) return;
    barcodes[code] = kitId;
    _changed();
  }

  void unlinkBarcode(String code) {
    if (barcodes.remove(code) != null) _changed();
  }

  void setCollectionSort(String tab, String? sort) {
    if (collectionSort[tab] == sort) return;
    sort == null ? collectionSort.remove(tab) : collectionSort[tab] = sort;
    _changed();
  }

  void _loadRecords(Map<String, Object?> local) {
    Map<String, String> texts(Object? raw) => {
      for (final e in jMap(raw).entries)
        if (e.value case final String v when v.isNotEmpty) e.key: v,
    };
    boughtAt
      ..clear()
      ..addAll(texts(local['bought_at'])..removeWhere((_, v) => !isDayKey(v)));
    barcodes
      ..clear()
      ..addAll(texts(local['barcodes']));
    collectionSort
      ..clear()
      ..addAll(texts(local['collection_sort']));
  }

  /// 비어 있으면 키를 쓰지 않는다 (저장 파일 골든 · 옛 파일과 같은 모양)
  Map<String, Object?> _recordsJson() => {
    if (boughtAt.isNotEmpty) 'bought_at': {...boughtAt},
    if (barcodes.isNotEmpty) 'barcodes': {...barcodes},
    if (collectionSort.isNotEmpty) 'collection_sort': {...collectionSort},
  };
}
