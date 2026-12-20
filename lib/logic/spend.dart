// 지출 계산 — 구매함 기록(collection-store 모양)의 구매가 × 수량 · 구매일 (순수 Dart)
import '../format.dart';
import '../json_util.dart';

/// 기록 한 줄의 수량 1–99 (기록이 없거나 값이 없으면 1)
int entryQuantity(Map<String, Object?>? e) => switch (e?['quantity']) {
  final num q => q.toInt().clamp(1, 99),
  _ => 1,
};

/// 구매가(한 개 값) × 수량 — 적어 둔 구매가, 없으면 [listPrice] (정가 × 환율), 그것도 없으면 0
int paidFor(String id, Map<String, Object?> e, int? Function(String id)? listPrice) =>
    switch (e['purchase_price']) {
      final num p => p.toInt(),
      _ => listPrice?.call(id) ?? 0,
    } *
    entryQuantity(e);

/// 구매함 지출 합 (원)
int spendTotal(Map<String, Map<String, Object?>> items, int? Function(String id)? listPrice) =>
    items.entries.fold(0, (s, e) => e.value['status'] == 'owned' ? s + paidFor(e.key, e.value, listPrice) : s);

/// 구매일 'YYYY-MM-DD' (기기 시간) — 적어 둔 날 [bought], 없으면 (구매일을 적기 전에 넣은 상품) 기록을 마지막으로 바꾼 날.
/// 둘 다 없으면 빈 글자
String boughtDayOf(String? bought, Map<String, Object?>? entry) {
  if (bought != null && isDayKey(bought)) return bought;
  final at = DateTime.tryParse(jStr(entry?['updated_at']))?.toLocal();
  return at == null ? '' : dayKey(at);
}

/// 'YYYY-MM-DD' 모양이고 달력에 있는 날인가
bool isDayKey(String s) =>
    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) &&
    switch (DateTime.tryParse(s)) {
      final d? => dayKey(d) == s,
      _ => false,
    };

/// 달('YYYY-MM')마다 지출 (원) — [boughtDay] = 그 상품의 구매일
Map<String, int> spendByMonth(
  Map<String, Map<String, Object?>> items,
  String Function(String id) boughtDay,
  int? Function(String id)? listPrice,
) {
  final out = <String, int>{};
  for (final e in items.entries) {
    if (e.value['status'] != 'owned') continue;
    final day = boughtDay(e.key);
    if (day.length < 7) continue;
    out.update(
      day.substring(0, 7),
      (s) => s + paidFor(e.key, e.value, listPrice),
      ifAbsent: () => paidFor(e.key, e.value, listPrice),
    );
  }
  return out;
}

/// 막대로 보일 달들 — 첫 구매 달부터 이번 달까지, 사이에 산 것이 없는 달도 (많아야 [limit] 달, 적어도 [least] 달)
List<String> spendMonths(Iterable<String> used, DateTime now, {int limit = 24, int least = 6}) {
  final first = used.fold(monthKey(now), (a, b) => b.compareTo(a) < 0 ? b : a);
  final out = <String>[];
  for (var i = 0; i < limit; i++) {
    final m = monthKey(DateTime(now.year, now.month - i));
    if (i >= least && m.compareTo(first) < 0) break;
    out.add(m);
  }
  return out.reversed.toList();
}
