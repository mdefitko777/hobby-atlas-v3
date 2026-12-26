// 태그 하트 그리기 — 하트 단계(HeartLevel)와 하트 한 칸(HeartGlyph). 모양은 lib/logic/heart_style.dart.
// 2026-12-27 주인: 사람마다 하트 모양 (색 · 그라데이션 · 특별 · 몬스터볼 · 포켓몬 · 아이템 · 배지 · 리본 · 증표 · 타입).
// 같이 쓰는 도감 상대 하트는 그 사람 모양을 흐리게 (회색 대신).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/net_image_files.dart';
import '../data/pokemon_names.dart';
import '../l10n/l10n.dart';
import '../logic/heart_style.dart';
import '../marks.dart';
import '../sync/account.dart';
import '../sync/books_service.dart' show bookKindMezastar;
import '../theme.dart';

/// 상대 하트의 진하기 — 내 하트와 섞여도 누구 것인지 보이게
const friendHeartOpacity = 0.55;

/// 태그 하트 (호감도 0 ~ 3) — 켜진 수만큼 모양, 나머지는 빈 ♡. [compact] 면 켜진 것만 (칸 · 줄).
/// 모양: [style] 을 주면 그것(고르는 화면 미리보기), 아니면 내 모양 — [tagId] 로 태그마다 고른 것, [dex] 로 「포켓몬」 자동.
/// [friend] = 같이 쓰는 도감 상대 하트 (그 사람 모양 · 흐리게 · 보기만). [color] 를 주면 모양 없이 그 색 ♥ (옛 부르는 곳)
class HeartLevel extends StatelessWidget {
  const HeartLevel(
    this.level, {
    super.key,
    this.max = 3,
    this.size = 14,
    this.compact = false,
    this.color,
    this.style,
    this.tagId,
    this.dex = 0,
    this.friend = false,
  });
  final int level;
  final int max;
  final double size;
  final bool compact;
  final Color? color;
  final HeartStyle? style;
  final String? tagId;
  final int dex;
  final bool friend;

  @override
  Widget build(BuildContext context) {
    final s = style?.forDex(dex) ?? heartStyleIn(context, tagId: tagId, dex: dex, friend: friend);
    Widget row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < (compact ? level : max); i++)
          color != null
              ? Icon(i < level ? Icons.favorite : Icons.favorite_border, size: size, color: color)
              : HeartGlyph(s, size: size, on: i < level),
      ],
    );
    if (friend) row = Opacity(opacity: friendHeartOpacity, child: row);
    return Semantics(
      label: trf('하트 {n}', {'n': '$level'}),
      child: ExcludeSemantics(child: row),
    );
  }
}

/// 지금 그릴 하트 모양 — 내 모양(기기 기록) 또는 같이 쓰는 도감 상대 모양. 위에 기록이 없으면(테스트) 기본
HeartStyle heartStyleIn(BuildContext context, {String? tagId, int dex = 0, bool friend = false}) {
  final HeartStyleSet set;
  if (friend) {
    set = AccountScope.of(context).books.activeOf(bookKindMezastar)?.friendStyle ?? HeartStyleSet.none;
  } else {
    set = context.dependOnInheritedWidgetOfExactType<Marks>()?.store.heartStyles ?? HeartStyleSet.none;
  }
  return set.styleFor(tagId: tagId, dex: dex);
}

/// 하트 한 칸 — [on] 이 false 면 빈 ♡ (색 모양은 그 색 · 그림 모양 · 테두리는 옅은 회색)
class HeartGlyph extends StatelessWidget {
  const HeartGlyph(this.style, {super.key, this.size = 14, this.on = true});
  final HeartStyle style;
  final double size;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final sw = style.swatch;
    if (!on) {
      // 테두리 모양은 켜진 칸도 ♡ 라 빈 칸은 회색으로 (같은 색이면 몇 개 켜졌는지 안 보인다)
      final colored = sw != null && sw.effect != HeartEffect.outline;
      final empty = Icon(Icons.favorite_border, size: size, color: colored ? null : Gp.faint);
      return colored ? _Paint(colors: sw.colors, holo: sw.effect == HeartEffect.holo, child: empty) : empty;
    }
    final Widget child = switch (style.group) {
      HeartGroup.base => _plain(size),
      HeartGroup.color ||
      HeartGroup.gradient ||
      HeartGroup.special => sw == null ? _plain(size) : _SwatchGlyph(swatch: sw, size: size),
      // 아이템 · 포켓몬 도트는 점 그림, 배지 · 리본 · 증표는 매끈한 그림 (2026-12-27 실측 85 · 128 px)
      HeartGroup.item => _Sprite(pokeItemUrl(style.key), size: size),
      HeartGroup.badge => _Sprite(pokeBadgeUrl(style.dex), size: size, pixel: false),
      HeartGroup.ribbon => _Sprite(pokeRibbonUrl(style.key), size: size, pixel: false),
      HeartGroup.mark => _Sprite(pokeMarkUrl(style.key), size: size, pixel: false),
      HeartGroup.pokemon =>
        style.dex <= 0
            ? _plain(size)
            : _Sprite(
                pokemonArtUrl(style.dex, style.art),
                size: size,
                pixel: pokemonArtPixel(style.art),
                big: !pokemonArtPixel(style.art),
                tint: style.art == PokeArt.shadow ? style.fill?.swatch?.colors ?? [Gp.accent.toARGB32()] : null,
              ),
      HeartGroup.type => SvgPicture.asset(
        'assets/gp/types/${style.key}.svg',
        width: size,
        height: size,
        placeholderBuilder: (_) => SizedBox.square(dimension: size),
      ),
    };
    return SizedBox.square(
      dimension: size,
      child: Center(child: child),
    );
  }
}

/// 기본 ♥ — 앱 포인트 색 (밤 모드를 따른다). 그림을 못 받았을 때도 이것
Widget _plain(double size) => Icon(Icons.favorite, size: size, color: Gp.accent);

/// 색 · 그라데이션 · 특별 한 칸
class _SwatchGlyph extends StatelessWidget {
  const _SwatchGlyph({required this.swatch, required this.size});
  final HeartSwatch swatch;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shape = _shape(swatch.shape, swatch.effect == HeartEffect.outline, size);
    final painted = _Paint(colors: swatch.colors, holo: swatch.effect == HeartEffect.holo, child: shape);
    final glow = swatch.glow;
    if (glow == null) return painted;
    // 둘레 빛: 같은 모양을 빛 색으로 흐리게 깔고 위에 칠한 모양 (ShaderMask 가 그림자까지 칠하지 않게 따로)
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: size * 0.16, sigmaY: size * 0.16),
          child: ColorFiltered(colorFilter: ColorFilter.mode(Color(glow), BlendMode.srcIn), child: shape),
        ),
        painted,
      ],
    );
  }
}

/// 모양 그림 (흰색 — 바깥 [_Paint] 가 칠한다)
Widget _shape(HeartShape shape, bool outline, double size) {
  final icon = switch (shape) {
    HeartShape.heart => outline ? Icons.favorite_border : Icons.favorite,
    HeartShape.star => Icons.star_rounded,
    HeartShape.bolt => Icons.bolt,
    HeartShape.snow => Icons.ac_unit,
    HeartShape.note => Icons.music_note,
    HeartShape.flower => Icons.local_florist,
    HeartShape.sun => Icons.wb_sunny,
    HeartShape.moon => Icons.dark_mode,
    _ => null,
  };
  if (icon != null) return Icon(icon, size: size, color: Colors.white);
  // Material 에 없는 기호 (왕관 · 카드 무늬 · 네 갈래 별) — 24 칸 경로
  return CustomPaint(size: Size.square(size), painter: _ShapePainter(shape));
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape);
  final HeartShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.scale(k);
    final p = Paint()..color = Colors.white;
    final path = Path();
    switch (shape) {
      case HeartShape.crown:
        path
          ..moveTo(3, 7.5)
          ..lineTo(7.5, 12)
          ..lineTo(12, 4.5)
          ..lineTo(16.5, 12)
          ..lineTo(21, 7.5)
          ..lineTo(19, 17.5)
          ..lineTo(5, 17.5)
          ..close()
          ..addRect(const Rect.fromLTRB(5, 18.8, 19, 21));
      case HeartShape.diamond:
        path
          ..moveTo(12, 2)
          ..lineTo(19.5, 12)
          ..lineTo(12, 22)
          ..lineTo(4.5, 12)
          ..close();
      case HeartShape.club:
        path
          ..addOval(Rect.fromCircle(center: const Offset(12, 7.2), radius: 4.4))
          ..addOval(Rect.fromCircle(center: const Offset(7, 13.2), radius: 4.4))
          ..addOval(Rect.fromCircle(center: const Offset(17, 13.2), radius: 4.4))
          ..addPolygon(const [Offset(11, 10), Offset(13, 10), Offset(14.8, 21.5), Offset(9.2, 21.5)], true);
      case HeartShape.spade:
        path
          ..moveTo(12, 2)
          ..cubicTo(9, 6.5, 3, 9.5, 3, 13.5)
          ..cubicTo(3, 16.5, 5.5, 18.3, 8, 18.3)
          ..cubicTo(9.6, 18.3, 10.9, 17.5, 11.4, 16.4)
          ..lineTo(9.6, 21.5)
          ..lineTo(14.4, 21.5)
          ..lineTo(12.6, 16.4)
          ..cubicTo(13.1, 17.5, 14.4, 18.3, 16, 18.3)
          ..cubicTo(18.5, 18.3, 21, 16.5, 21, 13.5)
          ..cubicTo(21, 9.5, 15, 6.5, 12, 2)
          ..close();
      default: // sparkle — 네 갈래 별
        path
          ..moveTo(12, 2)
          ..quadraticBezierTo(13, 11, 22, 12)
          ..quadraticBezierTo(13, 13, 12, 22)
          ..quadraticBezierTo(11, 13, 2, 12)
          ..quadraticBezierTo(11, 11, 12, 2)
          ..close();
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.shape != shape;
}

/// 흰 모양을 색 · 그라데이션으로 칠한다. [holo] = 무지개가 천천히 흐른다 (휴대폰의 애니메이션 제거면 멈춤)
class _Paint extends StatelessWidget {
  const _Paint({required this.colors, required this.child, this.holo = false});
  final List<int> colors;
  final bool holo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (colors.length == 1) {
      return ColorFiltered(colorFilter: ColorFilter.mode(Color(colors.first), BlendMode.srcIn), child: child);
    }
    final list = [for (final c in colors) Color(c)];
    if (!holo || MediaQuery.maybeDisableAnimationsOf(context) == true) return _mask(list, 0, child);
    return _Holo(colors: list, child: child);
  }
}

Widget _mask(List<Color> colors, double shift, Widget child) => ShaderMask(
  blendMode: BlendMode.srcIn,
  shaderCallback: (r) =>
      LinearGradient(colors: colors, tileMode: TileMode.repeated, transform: _Slide(shift)).createShader(r),
  child: child,
);

/// 그라데이션을 옆으로 민다 (0 ~ 1 = 한 바퀴)
class _Slide extends GradientTransform {
  const _Slide(this.t);
  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * t, 0, 0);
}

class _Holo extends StatefulWidget {
  const _Holo({required this.colors, required this.child});
  final List<Color> colors;
  final Widget child;

  @override
  State<_Holo> createState() => _HoloState();
}

class _HoloState extends State<_Holo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => _mask(widget.colors, _c.value, child!),
    child: widget.child,
  );
}

/// PokeAPI 그림 한 칸 — 둘레 빈 칸을 잘라 칸을 채운다 (포켓몬 도트는 96 칸에 몸이 반쯤이라 16 칸에서 안 보였다).
/// [pixel] = 점 그림이라 키울 때 섞지 않는다, [big] = 큰 그림(HOME · 공식 그림)은 작게 풀어 자른다,
/// [tint] = 그림자 (모양만 그 색으로). 받는 중엔 빈 칸, 못 받으면(오프라인 · 그림 없음) 기본 ♥
class _Sprite extends StatefulWidget {
  const _Sprite(this.url, {required this.size, this.pixel = true, this.big = false, this.tint});
  final String url;
  final double size;
  final bool pixel, big;
  final List<int>? tint;

  @override
  State<_Sprite> createState() => _SpriteState();
}

/// 그림 주소 → 그림이 있는 칸 (한 번 잰 것은 앱을 켠 동안 기억)
final _trims = <String, Rect>{};

class _SpriteState extends State<_Sprite> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_Sprite old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.big != widget.big) _resolve();
  }

  void _resolve() {
    ImageProvider p = CachedNetworkImageProvider(widget.url, cacheManager: NetImageFiles.manager);
    if (widget.big) p = ResizeImage(p, width: 160, policy: ResizeImagePolicy.fit);
    final next = p.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stop();
    _failed = false;
    _listener = ImageStreamListener(
      _onFrame,
      onError: (_, _) {
        if (mounted) setState(() => _failed = true);
      },
    );
    _stream = next..addListener(_listener!);
  }

  void _onFrame(ImageInfo info, bool _) {
    final img = info.image.clone();
    info.dispose();
    if (!mounted) return img.dispose();
    if (!_trims.containsKey(widget.url)) _measure(img.clone(), widget.url);
    setState(() {
      _image?.dispose();
      _image = img;
    });
  }

  /// 투명하지 않은 칸 (첫 장 기준 — 움직이는 도트는 둘레를 조금 남긴다)
  Future<void> _measure(ui.Image img, String url) async {
    final data = await img.toByteData();
    final w = img.width, h = img.height;
    img.dispose();
    if (data == null) return;
    _trims[url] = opaqueBounds(data.buffer.asUint8List(), w, h) ?? Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    if (mounted) setState(() {});
  }

  void _stop() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stop();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return _plain(widget.size);
    final img = _image;
    if (img == null) return SizedBox.square(dimension: widget.size);
    final trim = _trims[widget.url] ?? Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    return CustomPaint(size: Size.square(widget.size), painter: _SpritePainter(img, trim, widget.pixel, widget.tint));
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.image, this.src, this.pixel, this.tint);
  final ui.Image image;
  final Rect src;
  final bool pixel;
  final List<int>? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / src.width, size.height / src.height);
    final dst = Rect.fromCenter(center: size.center(Offset.zero), width: src.width * k, height: src.height * k);
    final quality = pixel ? FilterQuality.none : FilterQuality.medium;
    final tint = this.tint;
    if (tint == null) {
      canvas.drawImageRect(image, src, dst, Paint()..filterQuality = quality);
      return;
    }
    // 그림자: 모양(알파)만 남기고 색 · 그라데이션으로 채운다
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(image, src, dst, Paint()..filterQuality = quality);
    final fill = Paint()..blendMode = BlendMode.srcIn;
    if (tint.length == 1) {
      fill.color = Color(tint.first);
    } else {
      fill.shader = LinearGradient(colors: [for (final c in tint) Color(c)]).createShader(dst);
    }
    canvas.drawRect(dst, fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpritePainter old) =>
      old.image != image || old.src != src || old.pixel != pixel || old.tint != tint;
}

/// RGBA 바이트에서 그림이 있는 칸 (알파 16 넘는 점) — 하나도 없으면 null
Rect? opaqueBounds(Uint8List rgba, int width, int height) {
  var l = width, t = height, r = -1, b = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (rgba[(y * width + x) * 4 + 3] > 16) {
        l = math.min(l, x);
        r = math.max(r, x);
        t = math.min(t, y);
        b = math.max(b, y);
      }
    }
  }
  return r < 0 ? null : Rect.fromLTRB(l * 1.0, t * 1.0, r + 1.0, b + 1.0);
}
