// 넓은 화면을 왼쪽 · 오른쪽으로 나누는 틀 한 벌 — 앱 셸의 반반 화면과 메자스타 도구(배틀 추천 · 배틀 기록 · 통계)가 같이 쓴다.
// 폴드 접힘선(힌지)이 세로로 있으면 거기서, 없으면 왼쪽 45% (320–460). 반쯤 접어 세운 화면(가로 힌지)은 [halfFoldOf].
import 'dart:ui' show DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';

/// 이만큼 넓으면(폴드 펼침 · 태블릿 · 넓은 창) 좌우로 나눈다
const twoPaneBreakpoint = 700.0;

/// 이 자리가 좌우로 나눌 만큼 넓은가 (오른쪽 칸 안에서는 그 칸 너비로 본다)
bool isSplitWidth(BuildContext context) => MediaQuery.sizeOf(context).width >= twoPaneBreakpoint;

/// 노트북처럼 반쯤 접어 세웠을 때의 가로 접힘선 (아니면 null) — 다 펼친 화면의 접힘선은 치지 않는다
Rect? halfFoldOf(BuildContext context) {
  final mq = MediaQuery.of(context);
  for (final f in mq.displayFeatures) {
    if (f.type == DisplayFeatureType.cutout || f.state != DisplayFeatureState.postureHalfOpened) continue;
    final b = f.bounds;
    final across = b.width > mq.size.width / 2 && b.width > b.height;
    if (across && b.top > mq.size.height * 0.25 && b.bottom < mq.size.height * 0.75) return b;
  }
  return null;
}

class SplitView extends StatelessWidget {
  const SplitView({super.key, required this.left, required this.right});
  final Widget left, right;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // 세로로 긴 접힘선 · 힌지 (화면을 좌우로 나누는 것)
        final fold = mq.displayFeatures
            .where((f) => f.type != DisplayFeatureType.cutout && f.bounds.height > box.maxHeight / 2)
            .firstOrNull;
        final leftW = fold != null ? fold.bounds.left : (box.maxWidth * 0.45).clamp(320.0, 460.0);
        final gap = fold != null ? fold.bounds.width : 1.0;
        final rightW = box.maxWidth - leftW - gap;
        // 각 칸 안의 화면이 자기 칸 너비를 화면 너비로 알게 (폰 화면 · 상세 화면 배치가 그대로 동작)
        MediaQuery sized(double w, Widget child) => MediaQuery(
          data: mq.copyWith(size: Size(w, mq.size.height)),
          child: child,
        );
        return Row(
          children: [
            SizedBox(width: leftW, child: sized(leftW, left)),
            if (fold != null) SizedBox(width: gap) else const VerticalDivider(width: 1),
            SizedBox(width: rightW, child: sized(rightW, right)),
          ],
        );
      },
    );
  }
}
