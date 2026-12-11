// 화면 R-12: 오른쪽 끝 손잡이 → 태그 도감(메자스타 · 프렌다) 입구 판.
// 2026-12-08: 태그 도감이 도감 › 포켓몬 › 태그 줄 안쪽에만 있어 찾기 어렵다는 말을 듣고, 휴대폰 엣지 패널처럼 화면 끝에 손잡이를 둔다.
// 포켓몬 채널을 고른 사람에게만 보인다. 켤지는 처음 한 번 묻고(askTagEdgeOnce), 설정 › 앱 에서 언제든 끄고 켠다.
// 손잡이: 누르기 · 안쪽으로 밀기 = 판 열기, 끌기 = 옮기기 — 손가락을 따라오고 놓으면 가까운 쪽(왼쪽 · 오른쪽) 끝으로 미끄러져 붙는다
// (높이 · 쪽은 기기에 저장, 2026-12-11 주인: 좌우로도). 판은 손잡이가 붙은 쪽에서 나온다.
// 판: 오른쪽에서 밀려 나오고, 바깥 · ✕ · 뒤로 = 닫기. 입구 칸을 고르면 판을 닫고 태그 도감(R)을 연다.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show TagGameCards;
import 'r_mezastar_tools.dart' show MzToolRow;

/// 앱 셸 전체를 감싼다. [enabled] = 포켓몬 채널 · 손잡이 켬 (앱 셸이 정한다)
class TagEdge extends StatefulWidget {
  const TagEdge({super.key, required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  State<TagEdge> createState() => _TagEdgeState();
}

class _TagEdgeState extends State<TagEdge> {
  bool _open = false;

  /// 끄는 동안 손잡이 자리 (왼쪽 위 모서리, 픽셀). 놓으면 가까운 쪽 끝으로 미끄러져 붙고 null
  Offset? _drag;

  /// 끄기 시작한 자리 — 놓을 때 얼마나 옮겼는지 (조금 + 안쪽으로 빠르게 = 판 열기)
  Offset? _dragStart;

  void _setOpen(bool v) {
    if (v != _open) setState(() => _open = v); // STATE: 판 열기 · 닫기
  }

  @override
  void didUpdateWidget(TagEdge old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _open = false; // 포켓몬 채널을 빼거나 설정에서 끄면 판도 닫는다
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final store = Marks.of(context).store;
    final dur = fadeDuration(context, const Duration(milliseconds: 220));
    final left = store.tagEdgeLeft;
    return PopScope(
      canPop: !_open, // 판이 열려 있으면 뒤로 = 판 닫기
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setOpen(false);
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final panelW = math.min(320.0, box.maxWidth * 0.82);
          const hw = _TagEdgeHandle.width, hh = _TagEdgeHandle.height;
          double topOf(double ratio) => (ratio * box.maxHeight - hh / 2).clamp(0, box.maxHeight - hh);
          final restX = left ? 0.0 : box.maxWidth - hw;
          final pos = _drag ?? Offset(restX, topOf(store.tagEdgeY));
          // 끄는 동안은 바로 따라가고, 놓으면 끝으로 미끄러진다
          final handleDur = _drag != null ? Duration.zero : dur;
          return Stack(
            children: [
              widget.child,
              // 판 뒤 어둡게 — 누르면 닫기
              IgnorePointer(
                ignoring: !_open,
                child: AnimatedOpacity(
                  opacity: _open ? 1 : 0,
                  duration: dur,
                  child: GestureDetector(
                    onTap: () => _setOpen(false),
                    child: ColoredBox(color: Gp.shadow, child: const SizedBox.expand()),
                  ),
                ),
              ),
              // 판은 손잡이가 붙은 쪽에서 밀려 나온다
              AnimatedPositioned(
                duration: dur,
                curve: Curves.easeOutCubic,
                top: 0,
                bottom: 0,
                left: left ? (_open ? 0 : -(panelW + 24)) : (_open ? box.maxWidth - panelW : box.maxWidth + 24),
                width: panelW,
                child: _TagEdgePanel(
                  left: left,
                  onClose: () => _setOpen(false),
                  // 도구 화면에서 돌아오면 판을 다시 연다 (홈으로 떨어지지 않게)
                  onReopen: () {
                    if (mounted && widget.enabled) _setOpen(true);
                  },
                ),
              ),
              if (!_open)
                AnimatedPositioned(
                  duration: handleDur,
                  curve: Curves.easeOutBack,
                  left: pos.dx,
                  top: pos.dy,
                  width: hw,
                  height: hh,
                  child: GestureDetector(
                    key: const Key('tag-edge-handle'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setOpen(true),
                    onPanStart: (d) => setState(() {
                      // STATE: 끌기 시작
                      _dragStart = pos;
                      _drag = pos;
                    }),
                    onPanUpdate: (d) => setState(() {
                      // STATE: 손잡이가 손가락을 따라온다 (위아래 · 좌우)
                      final p = (_drag ?? pos) + d.delta;
                      _drag = Offset(p.dx.clamp(0, box.maxWidth - hw), p.dy.clamp(0, box.maxHeight - hh));
                    }),
                    onPanEnd: (d) => _release(store, box.biggest, d.velocity.pixelsPerSecond),
                    onPanCancel: () => setState(() => _drag = _dragStart = null),
                    child: _TagEdgeHandle(left: left, lifted: _drag != null),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// 놓기: 조금만 옮기고 안쪽으로 빠르게 밀었으면 판 열기, 아니면 가까운 쪽 끝에 붙인다 (높이 · 쪽 저장)
  void _release(UserStore store, Size size, Offset v) {
    final cur = _drag, start = _dragStart;
    if (cur == null || start == null) return;
    const hw = _TagEdgeHandle.width, hh = _TagEdgeHandle.height;
    final left = store.tagEdgeLeft;
    final movedX = (cur.dx - start.dx).abs();
    final inward = left ? v.dx > 400 : v.dx < -400;
    if (movedX < size.width * 0.25 && inward && (cur.dy - start.dy).abs() < 40) {
      setState(() => _drag = _dragStart = null); // STATE: 제자리로 · 판 열기
      _setOpen(true);
      return;
    }
    // 화면 가운데를 넘었거나 그쪽으로 빠르게 던졌으면 반대쪽
    final center = cur.dx + hw / 2 + v.dx * 0.15;
    final toLeft = center < size.width / 2;
    final ratio = ((cur.dy + hh / 2) / size.height).clamp(0.15, 0.85);
    store.setTagEdge(y: ratio, left: toLeft);
    setState(() => _drag = _dragStart = null); // STATE: 끝으로 미끄러져 붙음
  }
}

/// 손잡이 — 화면 끝에 붙은 반쯤 둥근 칸 + 태그 아이콘. 붙은 쪽은 테두리 없이, 안쪽이 둥글다. 끄는 동안 살짝 떠 보인다
class _TagEdgeHandle extends StatelessWidget {
  const _TagEdgeHandle({this.left = false, this.lifted = false});
  final bool left;
  final bool lifted;

  static const width = 26.0;
  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: Gp.line);
    return Semantics(
      button: true,
      label: tr('태그 도감'),
      // 테두리 모양은 바로 바꾼다 (AnimatedContainer 로 섞으면 한쪽만 있는 테두리 + 둥근 모서리가 그려지지 않는다)
      child: Container(
        decoration: BoxDecoration(
          color: Gp.bg.withValues(alpha: 0.94),
          borderRadius: lifted
              ? BorderRadius.circular(14)
              : (left
                    ? const BorderRadius.horizontal(right: Radius.circular(14))
                    : const BorderRadius.horizontal(left: Radius.circular(14))),
          border: lifted
              ? Border.fromBorderSide(line)
              : Border(
                  left: left ? BorderSide.none : line,
                  right: left ? line : BorderSide.none,
                  top: line,
                  bottom: line,
                ),
          boxShadow: [
            BoxShadow(color: Gp.shadow, blurRadius: lifted ? 16 : 8, offset: Offset(left ? 1 : -1, lifted ? 6 : 2)),
          ],
        ),
        // 아이콘만 포켓몬 채널 색 (도감 › 포켓몬 의 MEZASTAR · Frienda 칸과 같은 색) — 바탕은 조용히 그대로. 오류 빨강(Gp.danger)과 다르다
        child: Icon(Icons.style_outlined, size: Gp.iS, color: Gp.channelColor('pokemon')),
      ),
    );
  }
}

/// 판 — 제목 · ✕ + 태그 도감 입구 칸 (도감 › 포켓몬 의 태그 줄과 같은 칸)
class _TagEdgePanel extends StatelessWidget {
  const _TagEdgePanel({required this.onClose, this.onReopen, this.left = false});
  final VoidCallback onClose;
  final VoidCallback? onReopen;

  /// 왼쪽에서 나오면 오른쪽 모서리가 둥글다
  final bool left;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.bg,
    elevation: 8,
    borderRadius: left
        ? const BorderRadius.horizontal(right: Radius.circular(Gp.rLarge))
        : const BorderRadius.horizontal(left: Radius.circular(Gp.rLarge)),
    clipBehavior: Clip.antiAlias,
    child: SafeArea(
      left: left,
      right: !left,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('태그 도감'),
                      style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(tooltip: tr('닫기'), icon: const Icon(Icons.close), onPressed: onClose),
                ],
              ),
            ),
            TagGameCards(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), onPicked: onClose),
            // 메자스타 도구 (기계 앞에서 바로 QR · 기록)
            MzToolRow(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), onPicked: onClose, onReturned: onReopen),
          ],
        ),
      ),
    ),
  );
}

/// 처음 한 번: 손잡이를 둘까요? — 포켓몬 채널이고 아직 고르지 않았을 때만. 앱 셸이 켤 때 부른다.
/// 바깥을 눌러 닫으면 고르지 않은 것으로 보고 다음에 켤 때 다시 묻는다
Future<void> askTagEdgeOnce(BuildContext context, UserStore store) async {
  await store.load();
  if (!context.mounted || store.tagEdgeAsked || !store.myChannels.contains('pokemon')) return;
  if (ModalRoute.of(context)?.isCurrent != true) return; // 다른 창이 떠 있으면 다음에
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      key: const Key('tag-edge-ask'),
      icon: Icon(Icons.style_outlined, color: Gp.muted),
      title: Text(tr('태그 도감 손잡이를 둘까요?')),
      content: Text(tr('화면 오른쪽 끝의 손잡이를 누르거나 왼쪽으로 밀면 메자스타 · 프렌다 태그 도감이 열려요. 설정에서 언제든 끌 수 있어요.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('안 둠'))),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tr('두기'))),
      ],
    ),
  );
  if (yes != null) store.setTagEdge(on: yes);
}
