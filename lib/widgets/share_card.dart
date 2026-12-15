// 공유 카드 그림 — 내 컬렉션 요약 · 도감 작품 진행. RepaintBoundary 로 감싸 PNG 로 찍는다 (lib/screens/v_share_sheet.dart).
// 모든 카드 아래에 워터마크 "HA · @아이디". 글자보다 아이콘 (♡ · 리본 · 예약)
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;

import '../l10n/l10n.dart';
import '../theme.dart';
import 'icons.dart';
import 'images.dart';
import 'qr_mark.dart';
import 'sections.dart';
import 'tier_cell.dart' show CellTier;

/// 공유 카드 너비 (논리 px) — 찍을 때 ×3 → 1080px
const shareCardWidth = 360.0;

/// 워터마크 글자: "HA · @아이디" (아이디가 없으면 "HA · Hobby Atlas")
String shareWatermark(String handle) => handle.isEmpty ? 'HA · Hobby Atlas' : 'HA · @$handle';

/// [key] 의 RepaintBoundary → PNG 바이트 (못 찍으면 null)
Future<Uint8List?> captureCard(GlobalKey key, {double pixelRatio = 3}) async {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary) return null;
  final img = await box.toImage(pixelRatio: pixelRatio);
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } finally {
    img.dispose();
  }
}

/// 카드 틀 — 흰 면 · 큰 모서리 · 아래 워터마크
class ShareCardFrame extends StatelessWidget {
  const ShareCardFrame({super.key, required this.handle, required this.child, this.qr});
  final String handle;
  final Widget child;

  /// 오른쪽 아래 QR (상품 카드) — 있으면 워터마크가 그 왼쪽 아래로
  final Widget? qr;

  @override
  Widget build(BuildContext context) => Container(
    width: shareCardWidth,
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
    decoration: BoxDecoration(
      color: Gp.panel,
      borderRadius: BorderRadius.circular(Gp.rLarge),
      border: Border.all(color: Gp.line),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              width: 14,
              height: 4,
              decoration: BoxDecoration(gradient: Gp.accentGradient, borderRadius: BorderRadius.circular(99)),
            ),
            const Spacer(),
            Text(
              shareWatermark(handle),
              key: const ValueKey('share-watermark'),
              style: TextStyle(fontSize: Gp.t11, color: Gp.faint, fontWeight: FontWeight.w700),
            ),
            if (qr case final q?) ...[const SizedBox(width: 12), q],
          ],
        ),
      ],
    ),
  );
}

/// (a) 내 컬렉션 요약: 아바타 · 이름 · @아이디 · Lv / ♡ · 리본 · 예약 / 최근 산 것 박스 아트 (미조립 칸은 2026-11-20 뺐다)
class CollectionShareCard extends StatelessWidget {
  const CollectionShareCard({
    super.key,
    required this.avatar,
    required this.name,
    required this.handle,
    required this.liked,
    required this.owned,
    required this.preorders,
    required this.thumbs,
    this.level,
  });

  final Widget avatar;
  final String name;
  final String handle;

  /// Lv 알약 (lib/level.dart LevelChip)
  final Widget? level;
  final int liked, owned, preorders;

  /// 박스 아트 (최근 산 것부터, 앞의 8개)
  final List<String> thumbs;

  static const maxThumbs = 8;

  @override
  Widget build(BuildContext context) {
    Widget stat(Widget icon, int n, String tip) => Expanded(
      child: Semantics(
        label: '$tip $n',
        child: Column(
          children: [
            SizedBox(height: 20, child: Center(child: icon)),
            const SizedBox(height: 3),
            Text(
              '$n',
              style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
    final shown = thumbs.take(maxThumbs).toList();
    return ShareCardFrame(
      handle: handle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w800),
                    ),
                    if (handle.isNotEmpty)
                      Text(
                        '@$handle',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                  ],
                ),
              ),
              ?level,
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
            child: Row(
              children: [
                stat(LikedIcon(size: Gp.iM), liked, tr('좋아요')),
                stat(OwnedIcon(size: Gp.iM), owned, tr('구매함')),
                stat(Icon(preorderIcon, size: Gp.iM, color: Gp.reserve), preorders, tr('예약')),
              ],
            ),
          ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (final img in shown)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Gp.rSmall),
                    child: ColoredBox(
                      color: Gp.soft,
                      child: AppImage(img, fit: BoxFit.cover),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// (b) 도감 작품 진행: 작품 그림 · 이름 · 켜진 칸 / 전체 · 칸 격자 (단계 색)
class GuideShareCard extends StatelessWidget {
  const GuideShareCard({super.key, required this.image, required this.name, required this.handle, required this.tiers});

  final String image;
  final String name;
  final String handle;

  /// 기체 칸마다 단계 (도감 순서 그대로)
  final List<CellTier> tiers;

  int get lit => tiers.where((t) => t.index >= CellTier.owned.index).length;

  static Color cellColor(CellTier t) => switch (t) {
    CellTier.none => Gp.soft,
    CellTier.liked => Gp.accent.withValues(alpha: 0.35),
    CellTier.owned => Gp.own,
    CellTier.photo => Gp.accent2,
  };

  @override
  Widget build(BuildContext context) {
    final total = tiers.length;
    final pct = total == 0 ? 0 : (lit * 100 / total).round();
    // 칸이 많으면 작게 (한 장에 다 들어가게)
    final cell = total > 300 ? 7.0 : (total > 120 ? 10.0 : 14.0);
    return ShareCardFrame(
      handle: handle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Gp.rSmall),
                child: SizedBox.square(
                  dimension: 48,
                  child: AppImage(image, fit: BoxFit.contain, placeholder: name),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$lit / $total',
                      key: const ValueKey('share-lit'),
                      style: TextStyle(fontSize: Gp.t12, color: Gp.own, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Text(
                '$pct%',
                style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AccentBar(value: total == 0 ? 0 : lit / total, color: Gp.own),
          const SizedBox(height: 12),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [for (final t in tiers) Container(width: cell, height: cell, color: cellColor(t))],
          ),
        ],
      ),
    );
  }
}

/// 공유 카드의 공식 로고 한 칸 — 높이를 맞추고 너비는 로고 모양대로 (흰 로고는 [bg] 를 깐다)
class KitLogo extends StatelessWidget {
  const KitLogo(this.image, {super.key, this.bg, this.width = 92});
  final String image;
  final Color? bg;

  /// 로고 칸 너비 (넓은 로고는 줄여서 들어간다)
  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: Container(
      width: width,
      height: 26,
      color: bg,
      padding: bg == null ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: AppImage(image, fit: BoxFit.contain),
    ),
  );
}

/// (c) 상품 하나 (B 站 공유 카드처럼, 2026-12-15) — 공식 로고 · 이름과 정가 · 발매일 / 같은 크기 사진 칸 / 아래 띠에 로고 · QR.
/// 그림은 눌러 볼 수 없으니 사진을 모두 같은 크기로 (주인 2026-12-15). 밤 모드와 상관없이 같은 색
class KitShareCard extends StatelessWidget {
  const KitShareCard({
    super.key,
    required this.image,
    required this.name,
    required this.handle,
    required this.link,
    this.subName = '',
    this.gallery = const [],
    this.logos = const [],
    this.date = '',
    this.price = '',
    this.pbRange = '',
  });

  final String image;
  final String name;

  /// 이름 아래 작은 줄 (일본어 이름)
  final String subName;
  final String handle;

  /// QR 에 담을 주소 (kitShareUrl)
  final String link;
  final List<String> gallery;

  /// 공식 로고 (라인 · 작품) — 맨 위 줄. 글자는 쓰지 않는다 (주인 2026-12-15: 한정 · 피규어 같은 글은 빼고 공식 아이콘만)
  final List<KitLogo> logos;

  /// 발매일 (달력 아이콘과) · 정가 (오른쪽 큰 글자) · PB 예약 기간
  final String date, price, pbRange;

  static const _ink = Color(0xFF16181D);
  static const _muted = Color(0xFF8A8F99);

  /// 사진 수 → (보일 장 수, 한 줄 칸 수): 1 → 1, 2 → 2, 3 → 3, 4–5 → 2 × 2, 6 이상 → 3 × 2
  static (int, int) grid(int n) => switch (n) {
    <= 0 => (0, 1),
    1 => (1, 1),
    2 => (2, 2),
    3 => (3, 3),
    4 || 5 => (4, 2),
    _ => (6, 3),
  };

  @override
  Widget build(BuildContext context) {
    final pics = <String>[
      if (image.isNotEmpty) image,
      for (final g in gallery)
        if (g.isNotEmpty && g != image) g,
    ];
    final (shown, cols) = grid(pics.length);
    return SizedBox(
      width: shareCardWidth,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 위 → 아래: 공식 로고 / 이름 ─ 정가 / 일본어 이름 ─ 발매일 / (PB 예약)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (logos.isNotEmpty) ...[
                      Row(
                        children: [
                          for (final (i, l) in logos.indexed) ...[if (i > 0) const SizedBox(width: 12), l],
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: _ink,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (price.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Text(
                            price,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _ink),
                          ),
                        ],
                      ],
                    ),
                    if (subName.isNotEmpty || date.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                subName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: _muted, height: 1.4),
                              ),
                            ),
                            if (date.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              const Icon(Icons.event_outlined, size: 14, color: _muted),
                              const SizedBox(width: 3),
                              Text(
                                date,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (pbRange.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            const Icon(Icons.schedule, size: 14, color: _muted),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                pbRange,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: _muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (shown > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    children: [
                      for (final p in pics.take(shown))
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: ColoredBox(
                            color: const Color(0xFFF4F5F7),
                            child: AppImage(p, fit: BoxFit.cover, placeholder: name),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                decoration: BoxDecoration(gradient: Gp.accentGradient),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Image.asset('assets/app_icon.png', width: 22, height: 22),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hobby Atlas',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          if (handle.isNotEmpty)
                            Text(
                              '@$handle',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: QrMark(link, key: const ValueKey('share-qr'), size: 58),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
