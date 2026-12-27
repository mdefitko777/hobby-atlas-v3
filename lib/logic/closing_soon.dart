// 홈 「예약 마감」 줄 (2026-12-28 대개편): 곧 예약이 닫히는 상품 · 예고를 마감 순서로 (순수 Dart).
// 상품 = 프리미엄 반다이 마감일(pbCloses, 날짜만), 예고 = 지금 예약 중인 것의 마감(preorderEndAt · preorderEndDay).
// 지난 것 · 마감을 모르는 것은 뺀다. 화면은 오늘 = 빨강(남은 시간) · 내일 = 주황 · 그 뒤 = 회색 날짜.
import '../models.dart';
import 'preorder_open.dart';

/// 줄 한 칸 — 상품 또는 예고 하나와 그 마감
class ClosingItem {
  const ClosingItem({required this.day, this.at, this.kit, this.ann});

  /// 마감일 'yyyy-mm-dd' (일본 날짜)
  final String day;

  /// 마감 시각 (아는 예고만) — 오늘 마감이면 남은 시간을 센다
  final DateTime? at;
  final Kit? kit;
  final Announcement? ann;

  /// 오늘부터 며칠 뒤 (0 = 오늘)
  int daysFrom(DateTime now) {
    final t = DateTime.parse(jstDay(now));
    return DateTime.parse(day).difference(t).inDays;
  }

  /// 오늘 마감 · 시각을 알면 남은 시간 (최소 1). 모르면 null
  int? hoursLeft(DateTime now) {
    final a = at;
    if (a == null) return null;
    final h = a.difference(now).inMinutes / 60;
    return h <= 0 ? null : h.ceil();
  }
}

/// 곧 닫히는 예약 — 마감 빠른 순, 같은 날은 상품 먼저. [limit] 칸까지
List<ClosingItem> closingSoon(Iterable<Kit> kits, Iterable<Announcement> anns, DateTime now, {int limit = 12}) {
  final today = jstDay(now);
  final out = <ClosingItem>[
    for (final k in kits)
      if (k.pbCloses.length >= 10 && k.pbCloses.substring(0, 10).compareTo(today) >= 0)
        ClosingItem(day: k.pbCloses.substring(0, 10), kit: k),
    for (final a in anns)
      if (annPreorderStage(a, now) == PreorderStage.open)
        if (_endDay(a) case final d? when d.compareTo(today) >= 0) ClosingItem(day: d, at: a.preorderEndAt, ann: a),
  ];
  out.sort((x, y) {
    final c = x.day.compareTo(y.day);
    if (c != 0) return c;
    return (x.kit == null ? 1 : 0) - (y.kit == null ? 1 : 0);
  });
  return out.take(limit).toList();
}

/// 예고의 마감일 (시각이 있으면 그 일본 날짜)
String? _endDay(Announcement a) {
  if (a.preorderEndAt case final at?) return jstDay(at);
  return a.preorderEndDay.length >= 10 ? a.preorderEndDay.substring(0, 10) : null;
}
