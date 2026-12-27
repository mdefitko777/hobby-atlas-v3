// 홈 「예약 마감」 줄 규칙 (lib/logic/closing_soon.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/logic/closing_soon.dart';
import 'package:hobby_atlas/models.dart';

Kit _kit(String id, String closes) => Kit.fromSlim(
  {'id': id, 'name': id, 'franchiseId': 'gundam', 'pbCloses': closes},
  recentSince: '2026-12-01',
  monthPrefix: '2026-12',
);

void main() {
  final now = DateTime.utc(2026, 12, 28, 3); // 일본 12:00

  test('지난 마감 · 마감 모름은 빼고 빠른 순 · 오늘은 0일', () {
    final items = closingSoon(
      [_kit('c', '2026-12-31'), _kit('a', '2026-12-28'), _kit('x', '2026-12-27'), _kit('n', '')],
      const [],
      now,
    );
    expect(items.map((i) => i.kit!.id), ['a', 'c']);
    expect(items.first.daysFrom(now), 0);
    expect(items.last.daysFrom(now), 3);
  });

  test('칸 수는 limit 까지', () {
    final many = [for (var i = 0; i < 20; i++) _kit('k$i', '2026-12-30')];
    expect(closingSoon(many, const [], now, limit: 5), hasLength(5));
  });
}
