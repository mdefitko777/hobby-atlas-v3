// 코치마크 — 화면을 어둡게 하고 단추 하나에 동그라미 + 화살표 + 문장 하나 (2026-12-23 주인).
// 처음 그 화면을 열 때 앞 몇 장만 저절로 한 번([Coach.firstRun]), 그 뒤로는 ? 를 누르면 전부 ‹ › 로 넘겨 본다.
// 문구 규칙 (docs/coach-text.md): 제목은 명사, 아래는 쉼표 없는 문장 하나.
// 동그라미 칠 단추는 [CoachStep.target] 키 → 없으면 같은 아이콘을 화면에서 찾는다. 못 찾으면(다른 화면 · 가려짐)
// 가운데 카드로 그림 + 문장을 보인다 — 서랍 › 사용법에서 열 때도 그렇다.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/blob_store.dart';
import '../l10n/l10n.dart';
import '../theme.dart';

/// 한 장 — 제목(명사) + 문장. 그림은 아이콘 · 색 점 · 작은 위젯 중 하나
@immutable
class CoachStep {
  /// 화면의 [icon] 단추에 동그라미 (못 찾으면 가운데 카드)
  const CoachStep(IconData this.icon, this.title, this.text, {this.color, this.target, this.card = false})
    : leading = null,
      dot = false,
      hollow = false;

  /// 캘린더 점처럼 색 하나 — 늘 가운데 카드
  const CoachStep.dot(Color this.color, this.title, this.text, {this.hollow = false})
    : icon = null,
      leading = null,
      dot = true,
      card = true,
      target = null;

  /// 아이콘이 아닌 그림 (도감 칸 · Lv 칩) — [target] 이 없으면 가운데 카드
  const CoachStep.widget(Widget this.leading, this.title, this.text, {this.target})
    : icon = null,
      color = null,
      dot = false,
      hollow = false,
      card = target == null;

  final IconData? icon;
  final Color? color;
  final Widget? leading;
  final bool dot;
  final bool hollow;
  final String title;
  final String text;

  /// 동그라미 칠 위젯의 키 (같은 아이콘이 여럿이거나 아이콘이 없는 단추)
  final Key? target;

  /// 단추를 찾지 않고 늘 가운데 카드 (점 색 · 표시 뜻처럼 단추가 아닌 설명)
  final bool card;
}

/// 한 화면의 안내 — [id] 는 본 것을 적어 두는 이름, [first] 는 처음 저절로 보일 장 수
@immutable
class CoachTour {
  const CoachTour(this.id, this.title, this.steps, {this.first = 4});
  final String id;
  final String title;
  final List<CoachStep> steps;
  final int first;
}

abstract final class Coach {
  static const storeKey = 'coach-seen.json';

  /// main() 이 [load] 한 뒤에만 저절로 띄운다 — 화면 테스트에서는 뜨지 않는다
  static bool enabled = false;
  static final Set<String> _seen = {};
  static OverlayEntry? _entry;

  /// 지금 안내가 떠 있나
  static bool get showing => _entry != null;

  /// [allSeen] = 처음 안내를 띄우지 않는다 (기말 시연판 — 발표 중에 화면을 막지 않게)
  static Future<void> load({bool allSeen = false}) async {
    try {
      final raw = await BlobStore.read(storeKey);
      if (raw != null) _seen.addAll((jsonDecode(raw) as List).whereType<String>());
    } catch (_) {}
    enabled = !allSeen;
  }

  static Future<void> _save() async {
    try {
      await BlobStore.write(storeKey, jsonEncode(_seen.toList()));
    } catch (_) {}
  }

  @visibleForTesting
  static void debugReset({bool enabled = false}) {
    _seen.clear();
    Coach.enabled = enabled;
    _entry?.remove();
    _entry = null;
  }

  /// 이 화면을 처음 열었으면 앞 [CoachTour.first] 장을 한 번 (화면이 자리 잡은 뒤)
  static void firstRun(BuildContext context, CoachTour tour) {
    if (!enabled || _seen.contains(tour.id)) return;
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!context.mounted || showing || _seen.contains(tour.id)) return;
      if (ModalRoute.of(context)?.isCurrent == false) return; // 그 사이 다른 화면을 열었다
      // 가리킬 단추가 하나도 안 보이면 그 사이 다른 화면(설정 · 서랍 …)이 덮은 것 — 본 것으로 치지 않고 다음에 연다.
      // (탭 안내가 설정 화면 가운데에 엉뚱하게 뜨던 일, 2026-12-25)
      if (tour.steps.any((s) => !s.card) && !tour.steps.any((s) => _find(context, s) != null)) return;
      _seen.add(tour.id);
      _save().ignore();
      show(context, tour, count: tour.first, pointedOnly: true);
    });
  }

  /// 안내를 띄운다 ([count] 장까지, null = 전부). ? · 서랍 › 사용법이 부른다.
  /// [pointedOnly] = 처음 한 번: 지금 화면에서 동그라미 칠 단추가 있는 장만 골라 앞 [count] 장 (없으면 그냥 앞 [count] 장)
  static void show(BuildContext context, CoachTour tour, {int? count, bool pointedOnly = false}) {
    if (showing) return;
    // 동그라미 자리는 띄우기 전에 다 찾는다 (뜬 뒤에는 안내 판이 화면을 덮어 단추가 눌리지 않는다)
    final all = [for (final s in tour.steps) (s, _find(context, s))];
    var picked = all;
    if (count != null) {
      final pointed = [
        for (final p in all)
          if (p.$2 != null) p,
      ];
      picked = (pointedOnly && pointed.isNotEmpty ? pointed : all).take(count).toList();
    }
    if (picked.isEmpty) return;
    final steps = [for (final p in picked) p.$1];
    final rects = [for (final p in picked) p.$2];
    final overlay = Overlay.of(context, rootOverlay: true);
    final seenAll = _seen.add(tour.id);
    if (seenAll) _save().ignore();
    _entry = OverlayEntry(
      builder: (_) => _CoachLayer(
        steps: steps,
        rects: rects,
        onClose: () {
          _entry?.remove();
          _entry = null;
        },
      ),
    );
    overlay.insert(_entry!);
  }

  @visibleForTesting
  static Rect? debugFind(BuildContext context, CoachStep s) => _find(context, s);

  /// 화면에 보이고 눌리는 단추의 자리 (못 찾으면 null).
  /// 같은 아이콘이 여럿이면 ? 와 가장 가까운 것 (위젯 나무에서 갈라지는 곳이 가장 깊은 것) — 나란히 보기에서
  /// 왼쪽 목록의 ♡ 가 아니라 오른쪽 상세의 ♡ 를 잡게
  static Rect? _find(BuildContext context, CoachStep s) {
    if (s.card) return null;
    final view = View.maybeOf(context);
    if (view == null) return null;
    final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio); // 나란히 보기 칸의 MediaQuery 는 칸 크기라 쓰지 않는다
    final hits = <(Element, Rect)>[];
    void visit(Element e) {
      final w = e.widget;
      final hit = s.target != null ? w.key == s.target : (w is Icon && s.icon != null && w.icon == s.icon);
      if (hit) {
        final ro = e.renderObject;
        if (ro is RenderBox && ro.attached && ro.hasSize && ro.size.width > 0) {
          final r = ro.localToGlobal(Offset.zero) & ro.size;
          if (screen.contains(r.center) && _onTop(ro, r.center, view.viewId)) {
            hits.add((e, r));
            return;
          }
        }
      }
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    if (hits.length < 2) return hits.firstOrNull?.$2;
    // ? 의 조상들 (깊이) → 각 후보가 처음 만나는 조상의 깊이가 클수록 가깝다
    final depth = <Element, int>{};
    final chain = <Element>[if (context is Element) context];
    context.visitAncestorElements((e) {
      chain.add(e);
      return true;
    });
    for (final (i, e) in chain.indexed) {
      depth[e] = chain.length - i;
    }
    int score(Element e) {
      var best = 0;
      e.visitAncestorElements((a) {
        final d = depth[a];
        if (d == null) return true;
        best = d;
        return false;
      });
      return best;
    }

    var pick = hits.first;
    var top = score(pick.$1);
    for (final h in hits.skip(1)) {
      final sc = score(h.$1);
      if (sc > top) (pick, top) = (h, sc);
    }
    return pick.$2;
  }

  /// 그 점을 누르면 이 위젯에 닿나 (아래 화면 · 접힌 칸 · 가려진 것은 아니다)
  static bool _onTop(RenderBox ro, Offset p, int viewId) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, p, viewId);
    return result.path.any((e) => e.target == ro);
  }
}

class _CoachLayer extends StatefulWidget {
  const _CoachLayer({required this.steps, required this.rects, required this.onClose});
  final List<CoachStep> steps;
  final List<Rect?> rects;
  final VoidCallback onClose;

  @override
  State<_CoachLayer> createState() => _CoachLayerState();
}

class _CoachLayerState extends State<_CoachLayer> {
  int _i = 0;

  bool get _last => _i == widget.steps.length - 1;

  void _next() => _last ? widget.onClose() : setState(() => _i++); // STATE: 다음 장 · 마지막이면 닫기
  void _prev() => setState(() => _i = math.max(0, _i - 1));

  @override
  Widget build(BuildContext context) {
    final s = widget.steps[_i];
    final rect = widget.rects[_i];
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final hole = rect == null ? null : _Hole.around(rect);
    final low = hole != null && hole.center.dy + hole.radius > size.height - pad.bottom - 72;
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        key: const Key('coach-layer'),
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(key: Key(hole == null ? 'coach-dim' : 'coach-ring'), painter: _DimPainter(hole)),
            ),
            if (hole == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: _Card(step: s),
                ),
              )
            else
              ..._pointed(s, hole, size, pad),
            // 동그라미가 아래쪽 단추(상세 아래 줄 · 탭 줄)면 넘기는 줄은 위로 — 단추를 덮지 않게
            Positioned(
              left: 8,
              right: 8,
              top: low ? pad.top + 8 : null,
              bottom: low ? null : pad.bottom + 8,
              child: _Bar(
                index: _i,
                count: widget.steps.length,
                onPrev: _i == 0 ? null : _prev,
                onNext: _next,
                onClose: widget.onClose,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 동그라미 옆 문장 + 화살표 — 단추가 위쪽이면 문장은 아래에, 아래쪽이면 위에
  List<Widget> _pointed(CoachStep s, _Hole hole, Size size, EdgeInsets pad) {
    final below = hole.center.dy < size.height / 2;
    final w = math.min(size.width - 48, 300.0);
    final left = (hole.center.dx - w / 2).clamp(24.0, size.width - 24 - w);
    const gap = 76.0; // 동그라미와 문장 사이 (화살표가 지나가는 자리)
    final textTop = below ? hole.center.dy + hole.radius + gap : null;
    final textBottom = below ? null : size.height - (hole.center.dy - hole.radius - gap);
    // 화살표 시작: 문장 블록 가운데 위(아래) 끝
    final start = Offset(left + w / 2, below ? textTop! - 10 : size.height - textBottom! + 10);
    return [
      Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: _ArrowPainter(start, hole))),
      ),
      Positioned(
        left: left,
        width: w,
        top: textTop,
        bottom: textBottom,
        child: _Words(step: s, align: TextAlign.center),
      ),
    ];
  }
}

/// 동그라미 (단추를 감싼다)
class _Hole {
  const _Hole(this.center, this.radius);
  factory _Hole.around(Rect r) => _Hole(r.center, math.max(r.longestSide / 2 + 10, 26));
  final Offset center;
  final double radius;
}

class _DimPainter extends CustomPainter {
  const _DimPainter(this.hole);
  final _Hole? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final h = hole;
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.66);
    if (h == null) {
      canvas.drawPath(all, dim);
      return;
    }
    final circle = Path()..addOval(Rect.fromCircle(center: h.center, radius: h.radius));
    canvas.drawPath(Path.combine(PathOperation.difference, all, circle), dim);
    canvas.drawCircle(
      h.center,
      h.radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole?.center != hole?.center || old.hole?.radius != hole?.radius;
}

/// 문장에서 동그라미로 휘어 가는 화살표 (손으로 그린 듯 한 번 굽은 줄 + 끝 화살촉)
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.start, this.hole);
  final Offset start;
  final _Hole hole;

  @override
  void paint(Canvas canvas, Size size) {
    final toStart = start - hole.center;
    final dir = toStart / toStart.distance;
    final end = hole.center + dir * (hole.radius + 8);
    final mid = Offset.lerp(start, end, 0.5)!;
    final normal = Offset(-(end - start).dy, (end - start).dx);
    final bend = normal / normal.distance * math.min(40, (end - start).distance * 0.35);
    final ctrl = mid + (start.dx < hole.center.dx ? bend : -bend);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    canvas.drawPath(path, paint);
    // 화살촉: 마지막 방향(ctrl → end)에서 양쪽 25도
    final tip = end - ctrl;
    final a = math.atan2(tip.dy, tip.dx);
    const len = 12.0;
    final head = Path()
      ..moveTo(end.dx - len * math.cos(a - 0.45), end.dy - len * math.sin(a - 0.45))
      ..lineTo(end.dx, end.dy)
      ..lineTo(end.dx - len * math.cos(a + 0.45), end.dy - len * math.sin(a + 0.45));
    canvas.drawPath(head, paint);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.start != start || old.hole.center != hole.center;
}

/// 흰 글 아래 그림자 — 어둡게 한 사진 위에서도 읽히게
const _shade = [Shadow(color: Colors.black, blurRadius: 8), Shadow(color: Colors.black54, blurRadius: 2)];

/// 제목 + 문장 (어두운 바탕 위 흰 글)
class _Words extends StatelessWidget {
  const _Words({required this.step, this.align = TextAlign.start});
  final CoachStep step;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        step.title,
        textAlign: align,
        style: const TextStyle(color: Colors.white, fontSize: Gp.t19, fontWeight: FontWeight.w700, shadows: _shade),
      ),
      const SizedBox(height: 6),
      Text(
        step.text,
        key: const Key('coach-text'),
        textAlign: align,
        style: const TextStyle(color: Colors.white, fontSize: Gp.t14, height: 1.45, shadows: _shade),
      ),
    ],
  );
}

/// 가운데 카드 — 그림 + 제목 + 문장 (단추가 아닌 설명 · 사용법에서 연 안내)
class _Card extends StatelessWidget {
  const _Card({required this.step});
  final CoachStep step;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 340),
    child: DecoratedBox(
      decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.rLarge)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 56, child: Center(child: _picture(step))),
            const SizedBox(height: 12),
            Text(
              step.title,
              textAlign: TextAlign.center,
              style: TextStyle(color: Gp.ink, fontSize: Gp.t16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              step.text,
              key: const Key('coach-text'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Gp.ink, fontSize: Gp.t14, height: 1.45),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _picture(CoachStep s) {
  if (s.dot) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: s.hollow ? null : s.color,
        border: s.hollow ? Border.all(color: s.color!, width: 2.2) : null,
      ),
    );
  }
  if (s.icon case final icon?) return Icon(icon, size: 36, color: s.color ?? Gp.ink);
  return FittedBox(child: s.leading ?? const SizedBox.shrink());
}

/// 아래 줄 — 건너뛰기(마지막 장이면 닫기) · 몇 째 장 · ‹ ›
class _Bar extends StatelessWidget {
  const _Bar({required this.index, required this.count, this.onPrev, required this.onNext, required this.onClose});
  final int index;
  final int count;
  final VoidCallback? onPrev;
  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final last = index == count - 1;
    return Row(
      children: [
        TextButton(
          key: const Key('coach-skip'),
          onPressed: onClose,
          child: Text(last ? tr('닫기') : tr('건너뛰기'), style: const TextStyle(color: white)),
        ),
        Expanded(
          child: count > 8
              ? Text(
                  '${index + 1} / $count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: white, fontSize: Gp.t12),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == index ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == index ? white : white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
        ),
        // 첫 장에서는 ‹ 를 두지 않는다 (흐린 단추 대신 빈자리)
        SizedBox(
          width: 44,
          child: onPrev == null
              ? null
              : IconButton(
                  key: const Key('coach-prev'),
                  onPressed: onPrev,
                  icon: const Icon(Icons.chevron_left, color: white),
                ),
        ),
        IconButton(
          key: const Key('coach-next'),
          onPressed: onNext,
          icon: Icon(last ? Icons.check : Icons.chevron_right, color: white),
        ),
      ],
    );
  }
}
