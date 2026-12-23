// 설정 › 개발자 — 보통 사용자에게는 숨기는 줄 (상품 데이터 지금 새로 받기 등). 2026-12-23 주인.
// 여는 법: 설정 › 버전 글자를 7번 누른다 (안드로이드 개발자 옵션과 같은 방식). 기말판은 비밀번호 없이 열린다
// (main 은 관리자 계정만). json-server · 다크패턴 예시 줄도 이 안에 있다.
// 연 상태는 이 기기에만 (기기 파일 하나).
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'data/blob_store.dart';
import 'data/class_demo_seed.dart' show classDemo;

abstract final class DevMode {
  static const storeKey = 'dev-mode.json';

  /// 버전 글자를 이만큼 누르면 연다
  static const taps = 7;

  static final ValueNotifier<bool> notifier = ValueNotifier(false);
  static bool get on => notifier.value;

  static Future<void> load() async {
    try {
      final raw = await BlobStore.read(storeKey);
      // 기말 시연판(CLASS_DEMO)은 처음부터 열어 둔다 — 채점 · 발표 때 json-server 줄을 찾지 않게. 닫으면 닫힌 채로
      notifier.value = raw == null ? classDemo : (jsonDecode(raw) as Map)['on'] == true;
    } catch (_) {
      notifier.value = classDemo;
    }
  }

  static Future<void> set(bool on) async {
    notifier.value = on;
    try {
      await BlobStore.write(storeKey, jsonEncode({'on': on}));
    } catch (_) {}
  }

  @visibleForTesting
  static void debugSet(bool on) => notifier.value = on;
}
