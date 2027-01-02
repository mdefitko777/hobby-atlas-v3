// 버튼 — 떠 있는 원 · 켜고 끄기 · 주 버튼(그라데이션 테두리) · 작은 칩 버튼
import 'package:flutter/material.dart';

import '../theme.dart';

/// 떠 있는 흰 원형 버튼 — 아바타 · 가운데 + 버튼
class RaisedCircleButton extends StatelessWidget {
  const RaisedCircleButton({
    super.key,
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.size = 40,
    this.filled = false,
  });

  /// 바탕을 파랑 → 민트로 채운다 (가운데 카메라)
  final bool filled;
  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: filled
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Gp.accent, Gp.accent2],
                    ),
                  )
                : Gp.raised(shape: BoxShape.circle),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 켜고 끄는 버튼 (좋아요 · 구매함) — 켜지면 옅은 하늘색 바탕 + 브랜드 색 테두리·아이콘
class TogglePill extends StatelessWidget {
  // const 를 뗀 까닭: 기본 색이 팔레트에서 오는 값이라 const 식이 될 수 없다 (밤 모드)
  TogglePill({
    super.key,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.active,
    required this.onTap,
    this.height = 44,
    Color? color,
  }) : color = color ?? Gp.accent;

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool active;
  final VoidCallback onTap;
  final double height;

  /// 켜졌을 때 색 — 좋아요 · 알림 = 파랑, 구매함 · 인증 = 민트(Gp.own)
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: onTap,
        // 좁은 칸(폴드 반반 화면 + 옆 탭 띠)에서도 글자를 자르지 않는다 — 안쪽 여백을 줄이고, 그래도 모자라면 글자를 조금 작게
        child: LayoutBuilder(
          builder: (context, box) {
            final tight = box.maxWidth < 110;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: height,
              padding: EdgeInsets.symmetric(horizontal: tight ? 6 : 12),
              decoration: BoxDecoration(
                color: active ? color.withValues(alpha: 0.07) : Gp.panel,
                borderRadius: BorderRadius.circular(Gp.rSmall),
                border: Border.all(color: active ? color : Gp.line, width: active ? 1.3 : 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(active ? activeIcon : icon, size: Gp.iM, color: active ? color : Gp.ink),
                  SizedBox(width: tight ? 3 : 5),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 주 버튼 (화면에 하나) — 흰 바탕 + 아바타 고리와 같은 파랑 → 민트 테두리 (2027-01-02 주인이 고름). 누를 수 없으면 회색 테두리
class GradientButton extends StatelessWidget {
  const GradientButton({super.key, required this.label, required this.onPressed, this.height = 48, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final double height;

  /// 글자 앞 그림
  final Widget? icon;

  static const _edge = 2.0;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return Semantics(
      button: true,
      enabled: on,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.all(_edge),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gp.radius),
          gradient: on ? Gp.accentGradient : null,
          color: on ? null : Gp.line,
        ),
        child: Material(
          color: Gp.bg,
          borderRadius: BorderRadius.circular(Gp.radius - _edge),
          child: InkWell(
            borderRadius: BorderRadius.circular(Gp.radius - _edge),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height - _edge * 2),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon case final w?) ...[w, const SizedBox(width: 10)],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: on ? Gp.ink : Gp.faint),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 작은 칩 버튼 (아이콘 + 짧은 말) — 상세에서 아직 적은 것이 없는 줄 대신 한 줄에 나란히 (시세 찾아보기 · 예약 적기 · 구매가 적기).
/// 빈 줄을 전체 폭으로 깔면 정가 아래가 회색 칸으로 길어져 상품보다 칸이 먼저 보였다 (2026-11-14)
class ChipButton extends StatelessWidget {
  ChipButton({super.key, required this.icon, required this.label, required this.onTap, Color? color})
    : color = color ?? Gp.accent;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 아이콘 색 — 그 일의 색 (예약 = Gp.reserve · 구매가 = Gp.own)
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Gp.panel,
      borderRadius: BorderRadius.circular(Gp.rSmall),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Gp.rSmall),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Gp.rSmall),
            border: Border.all(color: Gp.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: Gp.iS, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
