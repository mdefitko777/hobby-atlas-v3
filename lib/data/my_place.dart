// 지금 있는 곳 한 번 읽기 (가까운 메자스타 가게 찾기). 위치는 기기 안에서 거리 계산에만 쓰고, 저장하지도 보내지도 않는다.
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:geolocator/geolocator.dart';

typedef MyPlace = ({double lat, double lng});

enum PlaceProblem {
  /// 기기의 위치 기능이 꺼져 있다
  off,

  /// 권한을 주지 않았다
  denied,

  /// 시간 안에 못 찾았다 · 지원하지 않는 기기
  failed,
}

/// (위치, null) 또는 (null, 까닭). 테스트는 바꿔 끼운다
@visibleForTesting
Future<(MyPlace?, PlaceProblem?)> Function() placeReader = _read;

Future<(MyPlace?, PlaceProblem?)> findMyPlace() => placeReader();

Future<(MyPlace?, PlaceProblem?)> _read() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return (null, PlaceProblem.off);
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return (null, PlaceProblem.denied);
    Position? at;
    try {
      at = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
      );
    } on Object {
      at = await Geolocator.getLastKnownPosition(); // 지하 매장 — 마지막으로 잡힌 곳
    }
    return at == null ? (null, PlaceProblem.failed) : ((lat: at.latitude, lng: at.longitude), null);
  } on Object {
    return (null, PlaceProblem.failed);
  }
}
