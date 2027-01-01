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
  const SplitView({
    super.key,
    required this.left,
    required this.right,
    this.start,
    this.end,
    this.sideWidth = 0,
    this.full = false,
    this.cover = false,
  });
  final Widget left, right;

  /// 왼쪽 칸을 화면 전체로 (도감 · 종류의 ▯ 단추). 오른쪽 칸은 숨기고, [cover] 면 오른쪽 반 위에 덮는다 —
  /// 왼쪽을 다시 줄이면 칸 수가 달라져 보던 자리를 잃는다 (2027-01-02)
  final bool full, cover;

  /// 두 칸 바깥 왼쪽 · 오른쪽 끝에 붙는 좁은 띠 (넓은 화면 탭 줄 — 앱 셸 [TabSide]). 접힘선 자리는 이만큼 빼고 잰다
  final Widget? start, end;
  final double sideWidth;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // 세로로 긴 접힘선 · 힌지 (화면을 좌우로 나누는 것)
        final fold = mq.displayFeatures
            .where((f) => f.type != DisplayFeatureType.cutout && f.bounds.height > box.maxHeight / 2)
            .firstOrNull;
        final before = start != null ? sideWidth : 0.0;
        final inner = box.maxWidth - before - (end != null ? sideWidth : 0.0);
        final leftW = fold != null && fold.bounds.left - before > 200
            ? fold.bounds.left - before
            : (inner * 0.45).clamp(320.0, 460.0);
        final gap = fold != null ? fold.bounds.width : 1.0;
        final rightW = inner - leftW - gap;
        // 각 칸 안의 화면이 자기 칸 너비를 화면 너비로 알게 (폰 화면 · 상세 화면 배치가 그대로 동작)
        MediaQuery sized(double w, Widget child) => MediaQuery(
          data: mq.copyWith(size: Size(w, mq.size.height)),
          child: child,
        );
        final mainW = full ? inner : leftW;
        return Row(
          children: [
            if (start != null) SizedBox(width: sideWidth, child: start),
            SizedBox(
              width: inner,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(left: 0, top: 0, bottom: 0, width: mainW, child: sized(mainW, left)),
                  if (fold == null && (!full || cover))
                    Positioned(left: leftW, top: 0, bottom: 0, child: const VerticalDivider(width: 1)),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: rightW,
                    // 숨겨도 칸 Navigator 는 살려 둔다 — openPage 가 여기에 연다
                    child: Offstage(offstage: full && !cover, child: sized(rightW, right)),
                  ),
                ],
              ),
            ),
            if (end != null) SizedBox(width: sideWidth, child: end),
          ],
        );
      },
    );
  }
}
