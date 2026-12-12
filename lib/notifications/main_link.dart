// 뒤 작업(WorkManager isolate) ↔ 앱 화면 isolate 잇기. 웹에는 isolate 가 없어 빈 것을 쓴다.
export 'main_link_io.dart' if (dart.library.js_interop) 'main_link_web.dart';
