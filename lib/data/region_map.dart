// 포켓몬 지역 3D 지도 — 지도 묶음(비공개 저장소 mdefitko777/pokemon-map 의 Actions 가 Supabase Storage 공개 버킷 maps/<지역>/ 에 올림)을
// 기기에 받아 두고 기기 안 작은 서버(127.0.0.1)로 웹뷰에 연다. 110 MB 라 APK 에 넣지 않고(2026-12-27), manifest.json 의 sha1 이 다른 파일만 새로 받는다.
// 안드로이드: 파일 + 서버 / 웹(미리보기): 열 수 없음
library;

import 'region_map_io.dart' if (dart.library.js_interop) 'region_map_web.dart' as impl;

/// 받는 중인 양 (바이트)
class MapProgress {
  const MapProgress(this.bytes, this.totalBytes);
  final int bytes;
  final int totalBytes;
  double get fraction => totalBytes <= 0 ? 0 : (bytes / totalBytes).clamp(0, 1).toDouble();
}

/// [region] 지도를 받아 두고(바뀐 파일만) 열 주소를 준다. 인터넷이 없어도 전에 다 받아 둔 지도가 있으면 그것을 연다.
Future<Uri> prepareRegionMap(String region, {void Function(MapProgress)? onProgress}) =>
    impl.prepareRegionMap(region, onProgress);
