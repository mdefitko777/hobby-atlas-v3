// 화면 R-12: 오른쪽 끝 손잡이 → 태그 도감(메자스타 · 프렌다) 입구 판.
// 2026-12-08: 태그 도감이 도감 › 포켓몬 › 태그 줄 안쪽에만 있어 찾기 어렵다는 말을 듣고, 휴대폰 엣지 패널처럼 화면 끝에 손잡이를 둔다.
// 포켓몬 채널을 고른 사람에게만 보인다. 켤지는 처음 한 번 묻고(askTagEdgeOnce), 설정 › 앱 에서 언제든 끄고 켠다.
// 손잡이: 누르기 · 왼쪽으로 밀기 = 판 열기, 위아래로 끌기 = 옮기기 (높이는 기기에 저장 — 목록 끝의 › 를 가리면 옮긴다).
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

  /// 위아래로 끄는 동안의 높이 (놓으면 저장하고 null)
  double? _dragY;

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
    return PopScope(
      canPop: !_open, // 판이 열려 있으면 뒤로 = 판 닫기
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setOpen(false);
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final panelW = math.min(320.0, box.maxWidth * 0.82);
          final y = (_dragY ?? store.tagEdgeY) * box.maxHeight;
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
              AnimatedPositioned(
                duration: dur,
                curve: Curves.easeOutCubic,
                top: 0,
                bottom: 0,
                right: _open ? 0 : -(panelW + 24),
                width: panelW,
                child: _TagEdgePanel(onClose: () => _setOpen(false)),
              ),
              if (!_open)
                Positioned(
                  right: 0,
                  top: (y - _TagEdgeHandle.height / 2).clamp(0, box.maxHeight - _TagEdgeHandle.height),
                  child: GestureDetector(
                    key: const Key('tag-edge-handle'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setOpen(true),
                    onHorizontalDragEnd: (d) {
                      if ((d.primaryVelocity ?? 0) < 0) _setOpen(true); // 왼쪽으로 밀기
                    },
                    onVerticalDragUpdate: (d) => setState(
                      // STATE: 손잡이 높이 (끄는 동안)
                      () => _dragY = ((_dragY ?? store.tagEdgeY) + d.delta.dy / box.maxHeight).clamp(0.15, 0.85),
                    ),
                    onVerticalDragEnd: (_) {
                      if (_dragY case final v?) store.setTagEdge(y: v);
                      setState(() => _dragY = null);
                    },
                    child: const _TagEdgeHandle(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 손잡이 — 화면 끝에 붙은 반쯤 둥근 칸 + 태그 아이콘
class _TagEdgeHandle extends StatelessWidget {
  const _TagEdgeHandle();

  static const height = 64.0;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('태그 도감'),
    child: Container(
      width: 26,
      height: height,
      decoration: BoxDecoration(
        color: Gp.bg.withValues(alpha: 0.94),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
        border: Border(
          left: BorderSide(color: Gp.line),
          top: BorderSide(color: Gp.line),
          bottom: BorderSide(color: Gp.line),
        ),
        boxShadow: [BoxShadow(color: Gp.shadow, blurRadius: 8, offset: const Offset(-1, 2))],
      ),
      // 아이콘만 포켓몬 채널 색 (도감 › 포켓몬 의 MEZASTAR · Frienda 칸과 같은 색) — 바탕은 조용히 그대로. 오류 빨강(Gp.danger)과 다르다
      child: Icon(Icons.style_outlined, size: Gp.iS, color: Gp.channelColor('pokemon')),
    ),
  );
}

/// 판 — 제목 · ✕ + 태그 도감 입구 칸 (도감 › 포켓몬 의 태그 줄과 같은 칸)
class _TagEdgePanel extends StatelessWidget {
  const _TagEdgePanel({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.bg,
    elevation: 8,
    borderRadius: const BorderRadius.horizontal(left: Radius.circular(Gp.rLarge)),
    clipBehavior: Clip.antiAlias,
    child: SafeArea(
      left: false,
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
            MzToolRow(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), onPicked: onClose),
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
