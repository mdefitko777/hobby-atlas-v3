// 넓은 화면(폴드 펼침 · 태블릿)에서 탭 줄을 어디에 둘지 (2026-12-23 주인) —
// 옆 띠(왼쪽 · 오른쪽) 또는 아래 탭 바(왼쪽 칸 아래 · 오른쪽 칸 아래 · 아래 전체).
// 요즘 앱은 넓은 화면에서 탭을 옆으로 옮기는데 오른손잡이 기준이라, 쓰는 손에 맞춰 고르게 한다.
// 이 기기에만 (밤 모드 · 언어와 같은 방식: 기기 파일 하나). 좁은 화면은 늘 아래.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'data/blob_store.dart';

/// bottom = 왼쪽 칸 아래 (처음 값, 좁은 화면과 같은 모양). 저장 이름은 바꾸지 않는다
enum TabSide {
  left,
  bottom,
  bottomFull,
  bottomRight,
  right;

  /// 옆 띠인가 (아니면 아래 탭 바)
  bool get rail => this == left || this == right;
}

abstract final class TabPlace {
  static const storeKey = 'tab-side.json';
  static final ValueNotifier<TabSide> notifier = ValueNotifier(TabSide.bottom);

  static TabSide get side => notifier.value;

  static Future<void> load() async {
    try {
      final raw = await BlobStore.read(storeKey);
      final name = raw == null ? null : (jsonDecode(raw) as Map)['side'];
      notifier.value = TabSide.values.firstWhere((s) => s.name == name, orElse: () => TabSide.bottom);
    } catch (_) {
      notifier.value = TabSide.bottom;
    }
  }

  static Future<void> set(TabSide side) async {
    if (notifier.value == side) return;
    notifier.value = side;
    try {
      await BlobStore.write(storeKey, jsonEncode({'side': side.name}));
    } catch (_) {}
  }

  @visibleForTesting
  static void debugSet(TabSide side) => notifier.value = side;
}
