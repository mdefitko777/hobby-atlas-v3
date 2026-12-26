// 뜻이 정해진 아이콘 — ♡ 좋아요 · 책갈피 구매함 · 인증 배지 · 채널 관리
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';

/// 예약 · 도착 · 재판매 — 같은 뜻은 어디서나 이 아이콘 (상세 · 컬렉션 · 캘린더 · 공유 카드 · 도움말)
const preorderIcon = Icons.event_available_outlined;
const arrivedIcon = Icons.move_to_inbox_outlined;
const restockIcon = Icons.autorenew;

/// 국내 시세 · 내 구매가 (상세). ↗ north_east 는 공식 · 바깥 링크에만 — 시세가 같은 화살표라 링크로 읽혔다 (2026-11-14)
const marketIcon = Icons.show_chart;
const paidIcon = Icons.account_balance_wallet_outlined;

/// 내 기록의 보관 장소 · 메모 (상세 D-5c)
const storageIcon = Icons.inventory_2_outlined;
const noteIcon = Icons.sticky_note_2_outlined;

/// 채널 관리 아이콘: 짧은 선(왼쪽 위) · 긴 선(가운데) · 짧은 선(오른쪽 아래)
class ChannelGlyph extends StatelessWidget {
  ChannelGlyph({super.key, this.size = 22, Color? color}) : color = color ?? Gp.ink;

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _ChannelGlyphPainter(color));
}

class _ChannelGlyphPainter extends CustomPainter {
  const _ChannelGlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = s.width * 0.085
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(s.width * 0.12, s.height * 0.26), Offset(s.width * 0.52, s.height * 0.26), p)
      ..drawLine(Offset(s.width * 0.12, s.height * 0.5), Offset(s.width * 0.88, s.height * 0.5), p)
      ..drawLine(Offset(s.width * 0.48, s.height * 0.74), Offset(s.width * 0.88, s.height * 0.74), p);
  }

  @override
  bool shouldRepaint(_ChannelGlyphPainter old) => old.color != color;
}

/// 좋아요 표시 (♡, 파랑) — 글자 대신. 상세 · 필터 · 서랍 · 내 정보 · 친구 소식 공통
class LikedIcon extends StatelessWidget {
  LikedIcon({super.key, this.filled = true, this.size = Gp.iS, Color? color}) : color = color ?? Gp.accent;
  final bool filled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Icon(filled ? Icons.favorite : Icons.favorite_border, size: size, color: color);
}

/// 태그 갖고 싶음 표시 (장바구니, 파랑) — 태그는 ♡ 를 하트(호감도)에 쓴다 (2026-12-26)
class WantIcon extends StatelessWidget {
  WantIcon({super.key, this.filled = true, this.size = Gp.iS, Color? color}) : color = color ?? Gp.accent;
  final bool filled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(filled ? Icons.shopping_bag : Icons.shopping_bag_outlined, size: size, color: color);
}

/// 태그 하트 (호감도 0 ~ 3) — 켜진 수만큼 채운 ♥, 나머지는 빈 ♡. [compact] 면 켜진 것만 (칸 · 줄)
class HeartLevel extends StatelessWidget {
  const HeartLevel(this.level, {super.key, this.max = 3, this.size = 14, this.compact = false, this.color});
  final int level;
  final int max;
  final double size;
  final bool compact;

  /// 없으면 포인트 색 (내 하트). 상대 하트는 흐린 색 (2026-12-27)
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: trf('하트 {n}', {'n': '$level'}),
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < (compact ? level : max); i++)
            Icon(i < level ? Icons.favorite : Icons.favorite_border, size: size, color: color ?? Gp.accent),
        ],
      ),
    ),
  );
}

/// 구매함 표시 (책갈피, 민트) — 상품 카드의 리본과 같은 뜻
class OwnedIcon extends StatelessWidget {
  OwnedIcon({super.key, this.filled = true, this.size = Gp.iS, Color? color}) : color = color ?? Gp.own;
  final bool filled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Icon(filled ? Icons.bookmark : Icons.bookmark_border, size: size, color: color);
}

/// 3점(내 사진 인증) 배지 — 도감 칸 · 게시물 · 숫자에 같이 쓴다
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Gp.own, // 인증 = 구매함과 같은 민트
        border: Border.all(color: Gp.panel, width: 1.5),
      ),
      child: Icon(Icons.workspace_premium, size: size * 0.66, color: Colors.white),
    );
  }
}

/// 베이 조합 아이콘 — 옆에서 본 팽이 (위 원판 · 아래 뾰족). Material 외곽선 아이콘과 같은 굵기 (24 칸에 2).
/// 홈 화면 위젯의 그림(android res/drawable-nodpi/wg_bb_combo.png)도 같은 모양 — 2026-12-23 주인: 사진 말고 다른 아이콘과 같은 그림체로
class BeyGlyph extends StatelessWidget {
  BeyGlyph({super.key, this.size = 24, Color? color}) : color = color ?? Gp.ink;

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _BeyGlyphPainter(color));
}

class _BeyGlyphPainter extends CustomPainter {
  _BeyGlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawOval(Rect.fromCenter(center: Offset(12 * k, 8.5 * k), width: 20 * k, height: 6.4 * k), p);
    canvas.drawPath(
      Path()
        ..moveTo(5 * k, 10.8 * k)
        ..lineTo(12 * k, 21 * k)
        ..lineTo(19 * k, 10.8 * k),
      p,
    );
    canvas.drawLine(Offset(12 * k, 3 * k), Offset(12 * k, 5.3 * k), p);
  }

  @override
  bool shouldRepaint(_BeyGlyphPainter old) => old.color != color;
}
