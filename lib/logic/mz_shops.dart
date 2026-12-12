// 메자스타 가게 찾기 (순수 Dart) — 공식 설치 장소 목록(lib/data/mz_stores.dart)을 지역 · 시군구로 나누고, 가까운 곳을 고른다.
library;

import 'dart:math' as math;

import '../data/mz_stores.dart';

/// 목록에 있는 지역 (목록 순서: 서울 · 강원 · 경기 …)
final List<String> mzAreas = {for (final s in mzShops) s.area}.toList();

/// 주소의 시 · 군 · 구 (「경기 부천시 원미구 …」 → 부천시, 「서울 강동구 …」 → 강동구). 없으면 지역 이름
String mzCityOf(MzShop s) {
  final parts = s.addr.split(' ');
  if (parts.length > 1 && RegExp(r'[시군구]$').hasMatch(parts[1])) return parts[1];
  return s.area;
}

/// 지역의 시 · 군 · 구 (가나다)
List<String> mzCities(String area) => {
  for (final s in mzShops)
    if (s.area == area) mzCityOf(s),
}.toList()..sort();

/// 이름 · 주소에 찾는 말이 다 들어 있는 가게 (띄어 쓰면 모두)
List<MzShop> mzFindShops(String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  return [
    for (final s in mzShops)
      if (words.every('${s.name} ${s.addr}'.toLowerCase().contains)) s,
  ];
}

/// 두 곳 사이 거리 (m, 지구를 공으로 본 값)
double mzDistance(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371000 * math.asin(math.sqrt(a.toDouble()).clamp(0.0, 1.0));
}

/// 가까운 가게 [limit] 곳 (가까운 쪽부터, 위치를 모르는 가게는 뺀다)
List<(MzShop, double)> mzNearest(double lat, double lng, {int limit = 10}) {
  final out = [
    for (final s in mzShops)
      if (s.lat != 0) (s, mzDistance(lat, lng, s.lat, s.lng)),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return out.take(limit).toList();
}

/// 320m · 1.4km · 23km
String mzDistanceLabel(double m) => m < 1000
    ? '${(m / 10).round() * 10}m'
    : m < 10000
    ? '${(m / 1000).toStringAsFixed(1)}km'
    : '${(m / 1000).round()}km';
