// 필터 시트의 로고 칸 (작품 · 라인) — 2026-12-28 대개편 §5 「필터_통일.png」.
// 묶음 머리(UC · C.E. · 건프라 · SD …) 아래 4열 로고 칸. 누르면 고름(파란 테 + 오른쪽 위 ✓),
// 길게 누르면 뺌(옅게 + 오른쪽 위 빨간 ×). 로고가 없는 값은 이름 글자 칸.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'images.dart';

/// 로고 칸 묶음 하나 (머리 글자가 비면 머리 없이)
typedef LogoGroup = (String head, List<String> values);

class LogoPickGrid extends StatelessWidget {
  const LogoPickGrid({
    super.key,
    required this.groups,
    required this.imageOf,
    required this.label,
    required this.selected,
    this.excluded = const {},
    required this.countOf,
    required this.onToggle,
    this.onExclude,
  });

  final List<LogoGroup> groups;

  /// 값 → 공식 로고 (없으면 '')
  final String Function(String) imageOf;
  final String Function(String) label;
  final Set<String> selected;
  final Set<String> excluded;
  final int Function(String) countOf;
  final ValueChanged<String> onToggle;

  /// 없으면 고르기만 (도감 필터)
  final ValueChanged<String>? onExclude;

  @override
  Widget build(BuildContext context) {
    bool live(String v) => selected.contains(v) || excluded.contains(v) || countOf(v) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onExclude != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 0, 6),
            child: Text(
              tr('로고를 길게 누르면 그 항목을 뺄 수 있어요.'),
              style: TextStyle(fontSize: Gp.t11, color: Gp.faint),
            ),
          ),
        for (final (head, values) in groups)
          if (values.any(live)) ...[
            if (head.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 0, 6),
                child: Text(
                  head,
                  style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                ),
              ),
            LayoutBuilder(
              builder: (context, box) {
                const gap = 8.0;
                final w = (box.maxWidth - gap * 3) / 4;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final v in values)
                      if (live(v)) SizedBox(width: w, height: w * 0.62, child: _tile(v)),
                  ],
                );
              },
            ),
          ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _tile(String v) {
    final on = selected.contains(v);
    final off = excluded.contains(v);
    final image = imageOf(v);
    final face = image.isEmpty
        ? Center(
            child: Text(
              label(v),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t11, fontWeight: FontWeight.w600, color: Gp.ink, height: 1.2),
            ),
          )
        : AppImage(image, fit: BoxFit.contain);
    return Semantics(
      button: true,
      selected: on,
      label: off ? '${label(v)} · ${tr('제외')}' : label(v),
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('logo-pick-$v'),
        onTap: () => onToggle(v),
        onLongPress: switch (onExclude) {
          final ex? => () => ex(v),
          null => null,
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 120),
                opacity: off ? 0.4 : 1,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: image.isEmpty ? Gp.panel : Colors.white, // 로고는 흰 바탕 (밤 모드에도 로고 색이 보이게)
                    borderRadius: BorderRadius.circular(Gp.rSmall + 2),
                    border: Border.all(color: on ? Gp.accent : Gp.line, width: on ? 2 : 1),
                  ),
                  child: face,
                ),
              ),
            ),
            if (on || off)
              Positioned(
                right: -5,
                top: -5,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: on ? Gp.accent : Gp.danger),
                  child: Icon(on ? Icons.check : Icons.close, size: 12, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
