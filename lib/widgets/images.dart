// 그림 한 곳 — 인터넷(캐시) · 앱 안 그림 · 내 사진(`local:파일`) 경로를 여기서만 가른다
import 'dart:async' show Completer, scheduleMicrotask;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';

import '../data/catalog.dart' show Catalog;
import '../data/net_image_files.dart';
import '../data/photo_files.dart';
import '../logic/image_size.dart';
import '../l10n/l10n.dart';
import '../models.dart' show Kit;
import '../theme.dart';
import 'sections.dart' show PageDots;
import 'tags.dart' show SoftTag;

/// 상품·로고 이미지. 경로가 비었거나 못 읽으면 회색 칸 + 글자.
/// [grayscale] = 흑백 (베이 조합 만들기의 안 가진 부품만 — 도감 칸은 늘 컬러)
/// [nextOnError] = 못 열면 그 상품의 다음 사진으로 (목록 사진 [PhotoThumb] — 대표 사진 주소가 막혀도 회색 칸 대신 공식 사진.
/// 상세 사진 넘기기 · 크게 보기는 [BrokenImages.keep] 이 장을 빼니 켜지 않는다)
/// [fullSize] = 원본 주소 · 원본 크기로 풀기 (크게 보기 — 두 손가락으로 키운다). 나머지는 칸 크기만큼만 풀고,
/// 작은 칸은 작은 그림 주소로 받는다 (lib/logic/image_size.dart)
/// [fallback] = 회색 칸 + 글자 대신 그릴 것 (분류 칸의 종류 아이콘 — 로고가 404 · 오프라인이어도 회색 칸이 없게).
/// 받는 동안은 빈 칸 (아이콘 → 로고로 바뀌며 깜빡이지 않게)
class AppImage extends StatelessWidget {
  const AppImage(
    this.path, {
    super.key,
    this.fit = BoxFit.cover,
    this.placeholder = '',
    this.grayscale = false,
    this.nextOnError = false,
    this.fullSize = false,
    this.fallback,
  }) : _rest = null,
       _decodeScale = 1,
       _noThumb = false;

  /// 앞 사진이 열리지 않아 이어 그리는 다음 사진 — [rest] = 그다음 후보들
  const AppImage._next(
    this.path,
    List<String> rest, {
    required this.fit,
    required this.placeholder,
    required this.fallback,
  }) : grayscale = false,
       nextOnError = true,
       fullSize = false,
       _rest = rest,
       _decodeScale = 1,
       _noThumb = false;

  /// 흐리게 깔 뒤 그림 — 칸의 1/4 로만 풀어도 흐림(sigma 18) 뒤에서는 차이가 없다
  const AppImage._blurred(this.path)
    : fit = BoxFit.cover,
      placeholder = '',
      grayscale = false,
      nextOnError = false,
      fullSize = false,
      fallback = null,
      _rest = null,
      _decodeScale = 0.25,
      _noThumb = false;

  /// 작은 그림이 열리지 않아 다시 그리는 같은 사진 — 원본 주소로 (다음 후보 · 흐린 뒤 그림 크기는 그대로)
  AppImage._original(AppImage o)
    : path = o.path,
      fit = o.fit,
      placeholder = o.placeholder,
      grayscale = false, // 흑백은 바깥(처음 그린 쪽)이 이미 씌웠다
      nextOnError = o.nextOnError,
      fullSize = o.fullSize,
      fallback = o.fallback,
      _rest = o._rest,
      _decodeScale = o._decodeScale,
      _noThumb = true;

  final String path;
  final BoxFit fit;
  final String placeholder;
  final bool grayscale;
  final bool nextOnError;
  final bool fullSize;
  final Widget? fallback;
  final List<String>? _rest;
  final double _decodeScale;
  final bool _noThumb;

  /// 이 사진 다음 후보 중 아직 열리지 않은 적 없는 것 (앱을 켠 동안 [BrokenImages] 가 기억).
  /// 멈춘 서버([ImageHosts])의 사진은 뒤로 — 기다리지 않고 빨리 열리는 쪽부터
  List<String> _alive() {
    final all = [
      for (final u in _rest ?? (nextOnError ? ImageAlternates.of(path) : const <String>[]))
        if (u != path && !BrokenImages.has(u)) u,
    ];
    return [...all.where((u) => !ImageHosts.isDown(u)), ...all.where(ImageHosts.isDown)];
  }

  /// 못 열었을 때 — 다음 후보가 있으면 그것, 없으면 [fallback] 이나 이름 글자 자리표시
  Widget _failed() {
    final rest = nextOnError ? _alive() : const <String>[];
    if (rest.isEmpty) return fallback ?? _Placeholder(placeholder);
    return AppImage._next(rest.first, rest.sublist(1), fit: fit, placeholder: placeholder, fallback: fallback);
  }

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) return fallback ?? _Placeholder(placeholder);
    if (path.startsWith(localPhotoPrefix)) return LocalPhotoImage(path.substring(localPhotoPrefix.length), fit: fit);
    // 이미 열리지 않은 사진 · 멈춘 서버의 사진이면 다시 받지 않고 바로 다음 후보
    // (목록을 내렸다 올릴 때마다 막힌 주소를 또 부르지 않게 · 멈춘 서버를 기다리지 않게)
    final Widget img = nextOnError && (BrokenImages.has(path) || ImageHosts.isDown(path)) && _alive().isNotEmpty
        ? _failed()
        : path.startsWith('http')
        ? LayoutBuilder(builder: _network)
        : Image.asset(
            path,
            fit: fit,
            errorBuilder: (_, _, _) {
              if (nextOnError) BrokenImages.mark(path);
              return _failed();
            },
          );
    if (!grayscale) return img;
    return Opacity(
      opacity: 0.55,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: img,
      ),
    );
  }

  /// 인터넷 사진: 기기에 남겨 두고(비행기 모드에서도 본 것은 보인다 — [NetImageFiles]), 칸 크기만큼만 풀고,
  /// 받는 동안은 바로 회색 칸. 실패하면 작은 그림 → 원본 → 다음 후보 → 이름 글자 자리표시
  Widget _network(BuildContext context, BoxConstraints box) {
    final dpr = MediaQuery.devicePixelRatioOf(context) * _decodeScale;
    final w = decodeBucket(box.maxWidth * dpr);
    final h = decodeBucket(box.maxHeight * dpr);
    final url = fullSize || _noThumb ? path : networkImageUrl(path, math.max(w, h));
    ImageProvider image = CachedNetworkImageProvider(url, cacheManager: NetImageFiles.manager);
    final rule = _decodeFit(fit);
    if (!fullSize && rule != null && (w.isFinite || h.isFinite)) {
      image = BoxDecodeImage(image, width: w, height: h, fit: rule);
    }
    return Image(
      image: image,
      fit: fit,
      // 원래는 cached_network_image 가 회색 칸을 그림 위에 얹고 1초 동안 걷어 내서(fadeOut 기본값),
      // 기기에 있는 그림도 1초씩 늦게 보였다. 메모리에 있으면 바로, 아니면 짧게만 나타나게
      frameBuilder: (_, child, frame, sync) => sync
          ? child
          : frame == null
          ? (fallback == null ? ColoredBox(color: Gp.soft) : const SizedBox.expand())
          : _FadeIn(child: child),
      errorBuilder: (_, error, _) {
        // 잠깐의 실패(시간 초과 · 멈춘 서버)는 기억하지 않는다 — 다음에 다시 그리면 다시 받는다
        final transient = NetImageFiles.isTransient(error);
        if (!transient) BrokenImages.mark(url);
        // 작은 그림이 안 되면 원본부터 (작은 그림 서버만 느린 때도 — 원본은 다른 서버일 수 있다)
        if (url != path) return AppImage._original(this);
        return _failed();
      },
    );
  }

  static DecodeFit? _decodeFit(BoxFit fit) => switch (fit) {
    BoxFit.cover => DecodeFit.cover,
    BoxFit.contain || BoxFit.scaleDown => DecodeFit.contain,
    BoxFit.fitWidth => DecodeFit.width,
    BoxFit.fitHeight => DecodeFit.height,
    BoxFit.fill => DecodeFit.fill,
    BoxFit.none => null, // 원본 크기 그대로 그린다
  };
}

/// 칸 긴 변이 [px](물리 px)일 때 받을 주소 — 작은 그림이 있고 열리지 않은 적 · 멈춘 서버가 아니면 그것
/// (미리 받기도 같은 주소로)
String networkImageUrl(String path, double px) {
  final small = imageThumbUrl(path, px);
  return small != path && !BrokenImages.has(small) && !ImageHosts.isDown(small) ? small : path;
}

class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 120),
    builder: (_, t, c) => Opacity(opacity: t, child: c),
    child: child,
  );
}

/// [inner] 를 칸([width]×[height] 물리 px)에 [fit] 으로 그릴 만큼만 푼다. Flutter ResizeImage 와 같은 길이지만,
/// ResizeImage 는 「정확히 이 크기」 · 「안에 맞추기」뿐이라 잘라 채우기(cover)에서 그림이 작아지거나 일그러진다
@immutable
class BoxDecodeImage extends ImageProvider<BoxDecodeKey> {
  const BoxDecodeImage(this.inner, {required this.width, required this.height, required this.fit});
  final ImageProvider inner;
  final double width;
  final double height;
  final DecodeFit fit;

  @override
  Future<BoxDecodeKey> obtainKey(ImageConfiguration configuration) {
    // 안쪽 키가 바로 나오면 이 키도 바로 — 메모리에 있는 그림이 회색 칸 없이 그려지게 (ResizeImage 와 같은 방법)
    Completer<BoxDecodeKey>? completer;
    SynchronousFuture<BoxDecodeKey>? result;
    inner.obtainKey(configuration).then((Object key) {
      final k = BoxDecodeKey._(key, width, height, fit);
      if (completer == null) {
        result = SynchronousFuture<BoxDecodeKey>(k);
      } else {
        completer.complete(k);
      }
    });
    if (result != null) return result!;
    completer = Completer<BoxDecodeKey>();
    return completer.future;
  }

  @override
  ImageStreamCompleter loadImage(BoxDecodeKey key, ImageDecoderCallback decode) {
    Future<ui.Codec> sized(ui.ImmutableBuffer buffer, {ui.TargetImageSizeCallback? getTargetSize}) => decode(
      buffer,
      getTargetSize: (iw, ih) {
        final s = decodeSize(iw, ih, width, height, fit);
        return s == null ? ui.TargetImageSize() : ui.TargetImageSize(width: s.width, height: s.height);
      },
    );
    final completer = inner.loadImage(key._inner, sized);
    // 안쪽(cached_network_image)은 실패하면 자기 키만 메모리 캐시에서 지운다 — 이 키도 지워야 다음에 그릴 때 다시 받는다
    late final ImageStreamListener once;
    once = ImageStreamListener(
      (_, _) => completer.removeListener(once),
      onError: (_, _) {
        completer.removeListener(once);
        scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      },
    );
    completer.addListener(once);
    return completer;
  }

  @override
  bool operator ==(Object other) =>
      other is BoxDecodeImage &&
      other.inner == inner &&
      other.width == width &&
      other.height == height &&
      other.fit == fit;

  @override
  int get hashCode => Object.hash(inner, width, height, fit);
}

@immutable
class BoxDecodeKey {
  const BoxDecodeKey._(this._inner, this.width, this.height, this.fit);
  final Object _inner;
  final double width;
  final double height;
  final DecodeFit fit;

  @override
  bool operator ==(Object other) =>
      other is BoxDecodeKey &&
      other._inner == _inner &&
      other.width == width &&
      other.height == height &&
      other.fit == fit;

  @override
  int get hashCode => Object.hash(_inner, width, height, fit);
}

/// 목록 사진의 다음 후보 — 대표 사진 주소 → 그 상품의 나머지 사진 (Kit.gallery, 대표 사진이 맨 앞).
/// 점검(2026-11-11): 건담 박스 아트 253장이 Fandom(static.wikia.nocookie.net)이라 Cloudflare 가 앱 요청을 막을 수 있는데,
/// 그중 252개는 반다이 공식 사진이 두 번째에 있다. 사진이 열리지 않을 때만 처음 만들고, 목록이 바뀌면 다시 만든다.
abstract final class ImageAlternates {
  /// 상품 목록 (테스트는 바꿔 끼운다)
  static Map<String, Kit> Function() source = () => Catalog.instance.byId;

  static Object? _builtFrom;
  static Map<String, List<String>> _byCover = const {};

  /// [url] 다음에 그릴 사진들 (없으면 빈 목록). 같은 상품 사진만, 최대 3장
  static List<String> of(String url) {
    final kits = source();
    if (!identical(kits, _builtFrom)) {
      _builtFrom = kits;
      _byCover = {
        for (final k in kits.values)
          if (k.image.isNotEmpty && k.gallery.length > 1) k.image: k.gallery,
      };
    }
    return [
      for (final u in _byCover[url] ?? const <String>[])
        if (u.isNotEmpty && u != url) u,
    ].take(3).toList();
  }

  @visibleForTesting
  static void reset() {
    _builtFrom = null;
    _byCover = const {};
    source = () => Catalog.instance.byId;
  }
}

/// 열리지 않은 인터넷 사진 — 공식 사이트에서 지워졌거나, 번호만 짐작해 만든 주소(반다이 상품 사진 _1 … _10)라 없는 것.
/// 상세 사진 넘기기 · 크게 보기에서 그 장을 뺀다. 앱을 켜 둔 동안만 기억 (다음에 켜면 다시 한 번 시도)
abstract final class BrokenImages {
  static final _urls = <String>{};

  /// 새로 열리지 않은 사진이 생길 때마다 +1
  static final changes = ValueNotifier<int>(0);

  static bool has(String url) => _urls.contains(url);

  static void mark(String url) {
    if (!_urls.add(url)) return;
    // 그리는 도중(errorWidget)에 불리므로, 지금 그리기가 끝난 뒤 알린다
    scheduleMicrotask(() => changes.value++);
  }

  /// 열리는 사진만 — 다 안 열리면 첫 장은 남겨 이름 자리표시가 보이게
  static List<String> keep(List<String> images) {
    final ok = [
      for (final u in images)
        if (!_urls.contains(u)) u,
    ];
    return ok.isEmpty && images.isNotEmpty ? [images.first] : ok;
  }

  @visibleForTesting
  static void reset() => _urls.clear();
}

/// AppImage 경로 앞에 붙이면 내 사진 파일 (도감 칸 등 그림 경로 하나만 받는 곳)
const localPhotoPrefix = 'local:';

/// 내 사진 (기기 파일 — lib/data/photo_files.dart, 되찾은 사진은 처음 볼 때 서버에서 받는다). 못 읽으면 회색 칸, [fallback] 을 주면 파일이 없거나 깨졌을 때 그것
/// (아바타 · 배경 · 친구 아바타는 첫 글자)
class LocalPhotoImage extends StatefulWidget {
  const LocalPhotoImage(this.file, {super.key, this.fit = BoxFit.cover, this.fallback});
  final String file;
  final BoxFit fit;
  final Widget? fallback;

  @override
  State<LocalPhotoImage> createState() => _LocalPhotoImageState();
}

class _LocalPhotoImageState extends State<LocalPhotoImage> {
  late Future<ImageProvider?> _img = PhotoFiles.instance.providerOrFetch(widget.file);

  @override
  void didUpdateWidget(LocalPhotoImage old) {
    super.didUpdateWidget(old);
    if (old.file != widget.file) _img = PhotoFiles.instance.providerOrFetch(widget.file);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ImageProvider?>(
    future: _img,
    builder: (context, snap) => switch (snap.data) {
      final img? => Image(
        image: img,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => widget.fallback ?? const _Placeholder(''),
      ),
      _ when widget.fallback != null && snap.connectionState == ConnectionState.done => widget.fallback!,
      _ => ColoredBox(color: Gp.soft),
    },
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Gp.soft,
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Gp.faint, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// 메모리에 있는 사진 (찍은 · 공유로 받은 · 서버에서 받은 바이트). 못 풀면 회색 칸
class BytesImage extends StatelessWidget {
  const BytesImage(this.bytes, {super.key, this.fit = BoxFit.cover});
  final Uint8List bytes;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.memory(
    bytes,
    fit: fit,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) => ColoredBox(color: Gp.soft),
  );
}

/// 원 안에 사진(또는 첫 글자) — 채널 아이콘 · 아바타
class CircleThumb extends StatelessWidget {
  const CircleThumb({super.key, required this.image, required this.label, this.size = 40});

  final String image;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Gp.soft,
        border: Border.all(color: Gp.line),
      ),
      child: image.isEmpty
          ? Center(
              child: Text(
                label.characters.first,
                style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w800),
              ),
            )
          : AppImage(image),
    );
  }
}

/// 둥근 모서리 상품 사진 (회백색 바탕) + 0.5 머리카락 테두리 (Gp.photoEdge — 흰 페이지에 녹지 않게)
class PhotoThumb extends StatelessWidget {
  const PhotoThumb(this.image, {super.key, this.radius = Gp.radius, this.edge = true});
  final String image;
  final double radius;

  /// 머리카락 줄 테두리 (격자에 붙여 놓는 칸은 없이)
  final bool edge;

  @override
  Widget build(BuildContext context) {
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(color: Gp.soft, child: AppImage(image, nextOnError: true)),
    );
    if (!edge) return photo;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.fromBorderSide(Gp.photoEdge),
      ),
      child: photo,
    );
  }
}

/// 칸보다 작은 사진 — 남는 곳을 흰색 대신 같은 사진을 크게 · 흐리게 · 어둡게 깔고, 위에 사진 전체를 얹는다
/// (공식 예고 배너. 포켓몬 예고 이미지처럼 가장자리가 번져 보이게)
class BlurFitImage extends StatelessWidget {
  const BlurFitImage(this.path, {super.key, this.blur = 18, this.dim = 0.35});
  final String path;
  final double blur;

  /// 뒤 사진 어둡게 (0 = 그대로, 1 = 검정)
  final double dim;

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) return const AppImage('');
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.clamp),
            child: Transform.scale(scale: 1.15, child: AppImage._blurred(path)), // cover
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: dim)),
        AppImage(path, fit: BoxFit.contain),
      ],
    );
  }
}

/// 공식 사진 넘기기 (정사각형, 전체가 보이게 contain) — 상품 상세 D-2 · 예고 상품 소개 J-8.
/// 누르면 크게 보기, 열리지 않는 사진은 빼고 점도 그만큼 줄인다. [padding] = 사진 둘레 (상품 상세는 위에 버튼이 떠 있어 위가 넓다)
class ImagePager extends StatefulWidget {
  const ImagePager({
    super.key,
    required this.images,
    required this.label,
    this.reference = false,
    this.padding = const EdgeInsets.fromLTRB(16, 56, 16, 28),
  });
  final List<String> images;
  final String label;

  /// D-2c 이 상품 사진이 없어 같은 기체의 다른 상품 사진을 빌린 것
  final bool reference;
  final EdgeInsets padding;

  @override
  State<ImagePager> createState() => _ImagePagerState();
}

class _ImagePagerState extends State<ImagePager> {
  int _page = 0;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    // D-2d 열리지 않는 사진(지워졌거나 없는 번호)은 빼고 점도 그만큼 줄인다
    valueListenable: BrokenImages.changes,
    builder: (context, _, _) => _build(context, BrokenImages.keep(widget.images)),
  );

  Widget _build(BuildContext context, List<String> images) {
    final page = _page.clamp(0, images.isEmpty ? 0 : images.length - 1);
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        children: [
          PageView.builder(
            allowImplicitScrolling: true, // 옆 장을 미리 불러 열리지 않는 사진을 넘기기 전에 뺀다
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _page = i), // STATE: 사진 번호 → 점
            itemBuilder: (context, i) => GestureDetector(
              // D-2b 누르면 크게 (확대 · 넘기기)
              onTap: () => openImageViewer(context, images, index: i, label: widget.label),
              child: Padding(
                padding: widget.padding,
                child: AppImage(images[i], fit: BoxFit.contain, placeholder: widget.label),
              ),
            ),
          ),
          if (images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              child: PageDots(count: images.length, index: page),
            ),
          if (widget.reference)
            Positioned(
              // D-2c
              left: 16,
              bottom: 10,
              child: Tooltip(
                message: tr('공식 사진이 없어 같은 기체의 다른 상품 사진을 보여 줘요'),
                triggerMode: TooltipTriggerMode.tap,
                child: SoftTag(tr('참고 그림 · 같은 기체')),
              ),
            ),
        ],
      ),
    );
  }
}

/// 공식 그림 크게 보기 — 검은 바탕 전체 화면, 두 손가락으로 확대, 여러 장이면 옆으로 넘기기 (태그 앞 · 뒤, 상품 사진)
Future<void> openImageViewer(BuildContext context, List<String> images, {int index = 0, String label = ''}) {
  final list = [
    for (final s in images)
      if (s.isNotEmpty) s,
  ];
  if (list.isEmpty) return Future.value();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ImageViewerScreen(images: list, index: index.clamp(0, list.length - 1), label: label),
    ),
  );
}

class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.images, this.index = 0, this.label = ''});
  final List<String> images;
  final int index;
  final String label;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  late int _page = widget.index;
  late final _pages = PageController(initialPage: widget.index);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    // 열리지 않은 사진은 빠진다
    valueListenable: BrokenImages.changes,
    builder: (context, _, _) {
      final images = BrokenImages.keep(widget.images);
      final many = images.length > 1;
      final page = _page.clamp(0, images.isEmpty ? 0 : images.length - 1);
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: many ? Text('${page + 1} / ${images.length}', style: const TextStyle(fontSize: Gp.t14)) : null,
        ),
        body: PageView.builder(
          key: const ValueKey('image-viewer'),
          controller: _pages,
          allowImplicitScrolling: true, // 옆 장을 미리 불러 열리지 않는 사진을 넘기기 전에 뺀다
          itemCount: images.length,
          onPageChanged: (i) => setState(() => _page = i), // STATE: 몇 번째 그림
          itemBuilder: (_, i) => InteractiveViewer(
            maxScale: 5,
            // 두 손가락으로 5배까지 키우니 원본 그대로
            child: Center(
              child: AppImage(images[i], fit: BoxFit.contain, placeholder: widget.label, fullSize: true),
            ),
          ),
        ),
      );
    },
  );
}

/// 다음에 열 화면 · 옆으로 밀 줄의 그림을 기기에 받아 둔다 (풀지는 않는다). [size] = 그 사진 칸의 긴 변(dp) —
/// 작은 그림 주소를 칸과 같게 고르려고. 안드로이드에서만, 지금 화면 그림이 먼저 받도록 조금 뒤에 ([NetImageFiles.prefetch])
void prefetchImages(BuildContext context, Iterable<String> paths, {required double size}) {
  final px = decodeBucket(size * MediaQuery.devicePixelRatioOf(context));
  NetImageFiles.prefetch([
    for (final p in paths)
      if (p.startsWith('http')) networkImageUrl(p, px),
  ]);
}

/// 나라 국기 (assets/flags — flagcdn.com, 국기는 공공 그림). [code] = KR · JP · TW · HK · CN · US. 없으면 글자
class RegionFlag extends StatelessWidget {
  const RegionFlag(this.code, {super.key, this.height = 16});
  final String code;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    // 일본 · 한국 국기는 흰 바탕이라 가는 테두리
    decoration: BoxDecoration(
      border: Border.all(color: Gp.line, width: 0.8),
      borderRadius: BorderRadius.circular(2),
    ),
    clipBehavior: Clip.antiAlias,
    child: Image.asset(
      'assets/flags/${code.toLowerCase()}.png',
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Text(
        code,
        style: TextStyle(fontSize: height * 0.7, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
