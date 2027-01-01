// 화면 R-12: 오른쪽 끝 손잡이 → 태그 도감(메자스타 · 프렌다) 입구 판.
// 2026-12-08: 태그 도감이 도감 › 포켓몬 › 태그 줄 안쪽에만 있어 찾기 어렵다는 말을 듣고, 휴대폰 엣지 패널처럼 화면 끝에 손잡이를 둔다.
// 포켓몬 채널을 고른 사람에게만 보인다. 켤지는 위 줄의 빨간 점 단추(TagEdgeIntroButton)에서 고르고, 설정 › 앱 에서 언제든 끄고 켠다.
// 손잡이: 누르기 · 안쪽으로 밀기 = 판 열기, 끌기 = 옮기기 — 손가락을 따라오고 놓으면 가까운 쪽(왼쪽 · 오른쪽) 끝으로 미끄러져 붙는다
// (높이 · 쪽은 기기에 저장, 2026-12-11 주인: 좌우로도). 판은 손잡이가 붙은 쪽에서 나온다.
// 판: 오른쪽에서 밀려 나오고, 바깥 · ✕ · 뒤로 = 닫기. 입구 칸을 고르면 판을 닫고 태그 도감(R)을 연다.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart' show TagGame, TagGameInfo;
import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import '../api.dart';
import '../channels.dart';
import 'r_mezastar_screen.dart' show tagGameCover, tagGameTiles;
import 'r_mezastar_tools.dart' show MzToolRow;
import 't_bbx_tools.dart' show BbxToolRow, bbxEdgeTile;

/// 앱 셸 전체를 감싼다. [enabled] = 포켓몬 · 베이블레이드 X 채널 중 하나 · 손잡이 켬 (앱 셸이 정한다).
/// [tags] · [bey] = 판에 넣을 묶음 (2026-12-23: 베이블레이드 X 도구 줄도 — 메자스타와 같은 모양)
class TagEdge extends StatefulWidget {
  const TagEdge({
    super.key,
    required this.enabled,
    required this.child,
    this.tags = true,
    this.bey = false,
    this.loaders = const Loaders(),
    this.insetLeft = 0,
    this.insetRight = 0,
  });

  /// 넓은 화면 옆 탭 띠 너비 (설정 › 탭 자리) — 손잡이는 그 띠 안쪽 끝에 붙는다 (띠 위를 가리지 않게)
  final double insetLeft, insetRight;
  final bool enabled;
  final Widget child;
  final bool tags;
  final bool bey;
  final Loaders loaders;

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
          final restX = left ? widget.insetLeft : box.maxWidth - hw - widget.insetRight;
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
                  tags: widget.tags,
                  bey: widget.bey,
                  loaders: widget.loaders,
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
                    child: _TagEdgeHandle(left: left, lifted: _drag != null, beyOnly: !widget.tags && widget.bey),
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
  const _TagEdgeHandle({this.left = false, this.lifted = false, this.beyOnly = false});
  final bool left;
  final bool lifted;

  /// 포켓몬 채널 없이 베이블레이드 X 만 — 손잡이 아이콘도 팽이
  final bool beyOnly;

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
        child: beyOnly
            ? Center(
                child: BeyGlyph(size: Gp.iS, color: Gp.channelColor('beyblade')),
              )
            : Icon(Icons.style_outlined, size: Gp.iS, color: Gp.channelColor('pokemon')),
      ),
    );
  }
}

/// 판 A (2026-12-28 주인): 맨 위 공식 로고 탭(MEZASTAR · Frienda · 베이블레이드 X) → 그 도감 입구 큰 그림 칸 →
/// 도구 칸 한 줄 셋 (메자스타: 배틀 추천 · 순위 · 배틀 기록 · 통계 · 하트 · QR, 베이: 조합 · 저장 · 덱 · 배틀 기록 · 통계 · 카메라)
class _TagEdgePanel extends StatefulWidget {
  const _TagEdgePanel({
    required this.onClose,
    this.onReopen,
    this.left = false,
    this.tags = true,
    this.bey = false,
    this.loaders = const Loaders(),
  });
  final VoidCallback onClose;
  final VoidCallback? onReopen;
  final bool tags;
  final bool bey;
  final Loaders loaders;

  /// 왼쪽에서 나오면 오른쪽 모서리가 둥글다
  final bool left;

  @override
  State<_TagEdgePanel> createState() => _TagEdgePanelState();
}

class _TagEdgePanelState extends State<_TagEdgePanel> {
  /// 고른 탭 — 'mezastar' · 'frienda' · 'bey' (처음은 첫 탭)
  String? _pick;

  List<String> get _tabs => [
    if (widget.tags) ...['mezastar', 'frienda'],
    if (widget.bey) 'bey',
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final cur = tabs.contains(_pick) ? _pick! : tabs.first;
    final w = widget;
    String logo(String id) => switch (id) {
      'mezastar' => tagGameCover(TagGame.mezastar),
      'frienda' => tagGameCover(TagGame.frienda),
      _ => lineCovers['beyblade']?['BX'] ?? '',
    };
    String label(String id) => switch (id) {
      'mezastar' => TagGame.mezastar.label,
      'frienda' => TagGame.frienda.label,
      _ => tr(channelOf('beyblade').label),
    };
    // 도감 입구 큰 칸 (도감 칸과 같은 그림 · 같은 열기)
    final entry = switch (cur) {
      'mezastar' => tagGameTiles(context, only: TagGame.mezastar, onPicked: w.onClose).first,
      'frienda' => tagGameTiles(context, only: TagGame.frienda, onPicked: w.onClose).first,
      _ => bbxEdgeTile(context, loaders: w.loaders, onPicked: w.onClose),
    };
    return Material(
      color: Gp.bg,
      elevation: 8,
      borderRadius: w.left
          ? const BorderRadius.horizontal(right: Radius.circular(Gp.rLarge))
          : const BorderRadius.horizontal(left: Radius.circular(Gp.rLarge)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        left: w.left,
        right: !w.left,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: MainTabRow(
                        keyPrefix: 'edge-tab-',
                        tabs: [
                          for (final id in tabs)
                            MainTab(id: id, label: label(id), image: logo(id), icon: Icons.style_outlined),
                        ],
                        selected: cur,
                        onSelect: (id) => setState(() => _pick = id), // STATE: 판 탭 → 그 게임 입구 · 도구
                      ),
                    ),
                    IconButton(tooltip: tr('종료'), icon: const Icon(Icons.close), onPressed: w.onClose),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                // 도감 칸과 같은 칸을 크게 (정사각 그림 + 이름)
                child: Center(
                  child: SizedBox(width: 180, height: 180 + categoryNameExtent(context, 180), child: entry),
                ),
              ),
              if (cur == 'mezastar')
                MzToolRow(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  perRow: 3,
                  onPicked: w.onClose,
                  onReturned: w.onReopen,
                ),
              if (cur == 'bey')
                BbxToolRow(
                  loaders: w.loaders,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  perRow: 3,
                  onPicked: w.onClose,
                  onReturned: w.onReopen,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// R-12b 위 줄(아바타 줄)의 손잡이 소개 단추 — 포켓몬 채널인데 아직 켤지 고르지 않았을 때만, 빨간 점과 함께.
/// 2026-12-23 주인: 처음 한 번 뜨던 대화상자는 지나치기 쉬워서, 앱을 열면 늘 보이는 위 줄 단추로.
/// 누르면 무엇을 하는지 보여 주는 시트 → 켜기 / 끄기. 고르면 단추는 사라진다 (끄면 설정에서 켠다고 알려 준다)
class TagEdgeIntroButton extends StatelessWidget {
  const TagEdgeIntroButton({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store; // 손잡이를 고르면 다시 그려 단추를 뺀다
    if (store.tagEdgeAsked || !(store.myChannels.contains('pokemon') || store.myChannels.contains('beyblade'))) {
      return const SizedBox.shrink();
    }
    return IconButton(
      key: const Key('tag-edge-intro'),
      tooltip: tr('태그 도감 손잡이'),
      onPressed: () => showTagEdgeIntro(context, store),
      icon: Badge(
        smallSize: 8,
        backgroundColor: Gp.danger, // 새 기능 = 빨간 점 (친구 소식 점과 같은 색)
        child: Icon(Icons.style_outlined, color: Gp.ink),
      ),
    );
  }
}

/// 손잡이 소개 시트: 손잡이 그림 · 열리는 것 다섯 가지 · 끄기 / 켜기
Future<void> showTagEdgeIntro(BuildContext context, UserStore store) async {
  final on = await showGpSheet<bool>(
    context,
    builder: (sheet) => Padding(
      key: const Key('tag-edge-sheet'),
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(tr('태그 도감 손잡이'), padding: const EdgeInsets.fromLTRB(0, 0, 0, 12)),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('화면 끝의 손잡이를 누르면 메자스타 · 프렌다 태그 도감이 열려요.'),
                  style: const TextStyle(fontSize: Gp.t16, height: 1.4),
                ),
              ),
              const SizedBox(width: 12),
              const _HandlePreview(),
            ],
          ),
          const SizedBox(height: 12),
          // 판에서 열리는 것 (여기서는 보기만 — 누르지 않는다)
          const IgnorePointer(child: MzToolRow(padding: EdgeInsets.zero)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('tag-edge-off'),
                  onPressed: () => Navigator.pop(sheet, false),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  child: Text(tr('미사용')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                // 앱의 주 단추와 같은 모양 (내 기록 시트의 저장과 같다)
                child: GradientButton(
                  key: const Key('tag-edge-on'),
                  label: tr('사용'),
                  onPressed: () => Navigator.pop(sheet, true),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  if (on == null) return; // 바깥을 눌러 닫음 → 단추 · 빨간 점은 그대로
  store.setTagEdge(on: on); // STATE: 손잡이 켜짐/꺼짐 · 고름 → 위 줄 단추가 빠진다
  if (!context.mounted) return;
  showToast(context, on ? tr('화면 오른쪽 끝의 손잡이를 눌러 보세요') : tr('이 단추는 다시 보이지 않아요. 설정 › 태그 도감 손잡이에서 켤 수 있어요'));
}

/// 화면 끝에 붙은 손잡이 모양 (실제 손잡이와 같은 아이콘 · 색)
class _HandlePreview extends StatelessWidget {
  const _HandlePreview();

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 84,
    alignment: Alignment.centerRight,
    decoration: BoxDecoration(
      border: Border.all(color: Gp.line),
      borderRadius: BorderRadius.circular(Gp.radius),
    ),
    child: Container(
      width: 22,
      height: 44,
      decoration: BoxDecoration(
        color: Gp.panel,
        border: Border(left: Gp.bandLine, top: Gp.bandLine, bottom: Gp.bandLine),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
      ),
      child: Icon(Icons.style_outlined, size: Gp.iS, color: Gp.channelColor('pokemon')),
    ),
  );
}
