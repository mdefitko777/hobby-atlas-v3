// 화면 꺼짐 막기 — 배틀 추천을 열어 둔 동안 (기계 앞에서 폰을 세워 두고 본다). 안 되는 기기 · 테스트에서는 조용히 지나간다.
import 'package:wakelock_plus/wakelock_plus.dart';

Future<void> keepAwake(bool on) async {
  try {
    await WakelockPlus.toggle(enable: on);
  } on Object {
    // 지원하지 않는 기기 — 화면은 평소처럼 꺼진다
  }
}
