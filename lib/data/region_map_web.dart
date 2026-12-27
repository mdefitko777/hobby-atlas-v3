// 웹 미리보기에는 기기 안 서버가 없어 지도를 열지 않는다.
import 'region_map.dart' show MapProgress;

Future<Uri> prepareRegionMap(String region, void Function(MapProgress)? onProgress) =>
    Future.error(UnsupportedError('region map needs the Android app'));
