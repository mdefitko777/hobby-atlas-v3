// 왼쪽 묶음 목록 + 오른쪽 칸 격자 한 벌 — 검색 탭 종류 · 세대(B-20 · B-21)와 도감(G)이 같은 틀을 쓴다.
//   목록 너비 108dp · 밀기 + ≡ 손잡이로 펴고 접기(240ms easeOutCubic) · 펴면 한 줄 3칸, 접으면 4칸(폰) · 칸은 정사각 그림 + 이름.
//   펴 둔 상태는 쓰는 화면이 기기에 따로 기억한다 (검색 browse_dir_open · 도감 guide_dir_open).
//   [SideDirectory.horizontal] = 같은 줄들을 위 가로 한 줄로 (로고 탭 줄과 같은 모양). 바꾸는 단추는 DirFlipButton (main_tabs.dart)
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'feedback.dart' show navClearance;
import 'tiles.dart' show KeepWordsText, categoryGridGap, categoryNameExtent, keepWords;
import 'images.dart' show AppImage;
import 'sections.dart' show StageBand, TabLine;

/// 왼쪽 묶음 목록 너비 — 묶음 이름이 두 줄 안에 든다 (한 줄 한글 7자 안팎)
const sideDirWidth = 108.0;

/// 칸 하나의 가장 작은 너비 — 넓은 화면은 이만큼씩 칸을 늘린다. 폰은 이것보다 좁아도 펴면 3칸, 접으면 4칸
/// (2026-11-20 주인: 칸이 너무 크다 · 한 줄 3 / 2 칸 → 4 / 3 칸, 360dp 폰에서 칸 너비 약 70dp)
const sideCellMinWidth = 80.0;

/// 오른쪽 칸 격자 재기 — 열 수 · 칸 너비 · 칸 높이(정사각 그림 + 이름 두 줄). 분류 칸 · 도감 칸이 같은 크기
class SideGrid {
  const SideGrid._(this.cols, this.cellW, this.nameExtent, this.flush);

  /// [width] = 오른쪽 칸 자리 너비, [open] = 묶음 목록이 펴짐 (폰에서 3칸, 접히면 4칸)
  /// [flush] = 그림을 칸 끝까지 붙여 놓는다 (도감 칸 — 옆 여백 · 모서리 없이)
  factory SideGrid.of(BuildContext context, double width, {required bool open, bool flush = false}) {
    final inner = flush ? width : width - pad * 2;
    final gap = flush ? _flushGap : categoryGridGap;
    final cols = (inner / sideCellMinWidth).floor().clamp(open ? 3 : 4, 8);
    final cellW = (inner - gap * (cols - 1)) / cols;
    return SideGrid._(cols, cellW, categoryNameExtent(context, cellW), flush);
  }

  static const _flushGap = 3.0;
  final bool flush;

  /// 격자 옆 여백
  static const pad = 12.0;
  final int cols;
  final double cellW;

  /// 그림 아래 이름 두 줄 + 틈 높이 ([categoryNameExtent] — 칸 너비에 따라 이름 크기가 다르다)
  final double nameExtent;

  /// 칸 그림 자리 높이 — 정사각 (반다이 남코 Collectibles 칸처럼, 2026-11-20 주인. 전에는 1.25 : 1)
  double get imageHeight => cellW;

  SliverGridDelegate get delegate => SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    mainAxisSpacing: flush ? 6 : categoryGridGap + 4,
    crossAxisSpacing: flush ? _flushGap : categoryGridGap,
    mainAxisExtent: imageHeight + nameExtent,
  );

  /// 칸 격자 한 덩이 (그릴 때만 칸을 만든다)
  Widget sliver(int count, IndexedWidgetBuilder cell) => SliverPadding(
    padding: flush ? const EdgeInsets.only(top: _flushGap) : const EdgeInsets.fromLTRB(pad, 4, pad, 0),
    sliver: SliverGrid(
      gridDelegate: delegate,
      delegate: SliverChildBuilderDelegate(cell, childCount: count),
    ),
  );
}

/// 오른쪽 칸 자리에 넘기는 것 — 묶음 목록이 펴졌는지 · 손잡이가 든 머리 줄
class SidePane {
  const SidePane._(this.open, this._toggle, this._handleKey, [this._horizontal = false]);

  /// 펴짐 (반 넘게) — 칸 수를 정한다
  final bool open;
  final VoidCallback _toggle;
  final Key _handleKey;

  /// 목록이 위 가로 줄 (손잡이 없음)
  bool get horizontal => _horizontal;
  final bool _horizontal;

  /// 머리 줄: 색 띠 위에 ≡ 손잡이 · 제목 · [actions] (? · 공유 …). 제목이 없으면 도구뿐이라 띠도 없다
  Widget head(String title, {List<Widget> actions = const []}) {
    final band = title.isNotEmpty;
    final row = SizedBox(
      height: headHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            // 가로 줄일 때는 접고 펼 목록이 없어 손잡이도 없다
            if (_horizontal)
              const SizedBox(width: 12)
            else
              IconButton(
                key: _handleKey,
                tooltip: open ? tr('묶음 축소') : tr('묶음 확장'),
                visualDensity: VisualDensity.compact,
                onPressed: _toggle,
                icon: Icon(open ? Icons.menu_open : Icons.menu, size: Gp.iM, color: band ? Gp.stageInk : Gp.muted),
              ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: band ? Gp.stageInk : Gp.ink),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
    return band ? StageBand(child: row) : row;
  }

  /// 머리 띠 높이 = 묶음 목록의 로고 한 줄 높이 (나란히 서면 한 띠가 된다)
  static const headHeight = 60.0;
}

/// 왼쪽 묶음 목록([rows] = [SideDirHead] · [SideDirItem]) + 오른쪽 칸 자리([pane]). 오른쪽으로 밀면 펴고 왼쪽으로 밀면 접는다
class SideDirectory extends StatefulWidget {
  const SideDirectory({
    super.key,
    required this.rows,
    required this.pane,
    required this.initialOpen,
    required this.onOpenChanged,
    this.directoryKey = const ValueKey('browse-dir'),
    this.handleKey = const ValueKey('dir-handle'),
    this.horizontal = false,
    this.rowHeight = 52,
  });

  /// 가로 줄 높이 (베이 블레이더 그림 + 이름은 더 높게)
  final double rowHeight;

  /// 목록을 위 가로 한 줄로 (칸 자리는 아래 전체 너비)
  final bool horizontal;

  final List<Widget> rows;
  final Widget Function(BuildContext context, SidePane pane) pane;

  /// 처음 펴짐 — 기기에 기억한 값
  final bool initialOpen;

  /// 손잡이 · 밀기로 바뀌었을 때 (기기에 기억)
  final ValueChanged<bool> onOpenChanged;

  /// 화면 테스트가 찾는 열쇠 (검색 · 도감이 따로)
  final Key directoryKey;
  final Key handleKey;

  @override
  State<SideDirectory> createState() => _SideDirectoryState();
}

class _SideDirectoryState extends State<SideDirectory> with SingleTickerProviderStateMixin {
  /// 묶음 목록이 펴진 정도 (0 = 접힘, 1 = 펴짐)
  late final AnimationController _dir = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: widget.initialOpen ? 1 : 0,
  );

  @override
  void dispose() {
    _dir.dispose();
    super.dispose();
  }

  void _set(bool open) {
    _dir.animateTo(open ? 1 : 0, curve: Curves.easeOutCubic);
    widget.onOpenChanged(open); // STATE: 묶음 목록 펴짐 (기기 저장)
  }

  /// 밀기를 놓을 때: 빠르게 밀었으면 그 방향, 아니면 반 넘게 펴졌는지로
  void _dragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    _set(v.abs() > 300 ? v > 0 : _dir.value >= 0.5);
  }

  @override
  Widget build(BuildContext context) =>
      _SideDirScope(horizontal: widget.horizontal, child: widget.horizontal ? _row(context) : _column(context));

  /// 가로: 위 한 줄(로고 탭 줄과 같은 모양 · 옆으로 밀기) + 아래 칸 자리 전체 너비
  Widget _row(BuildContext context) {
    final slots = SideRowSlots.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          key: widget.directoryKey,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Gp.line)),
          ),
          child: SizedBox(
            height: widget.rowHeight,
            child: Row(
              children: [
                if (slots?.leading case final l?) ...[
                  Padding(padding: const EdgeInsets.only(left: 6), child: l),
                  Container(width: 1, height: 22, color: Gp.line),
                ],
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [...widget.rows, ...?slots?.tail],
                    ),
                  ),
                ),
                if (slots != null) Padding(padding: const EdgeInsets.only(right: 8), child: slots.end),
              ],
            ),
          ),
        ),
        Expanded(
          key: const ValueKey('side-pane'),
          child: widget.pane(context, SidePane._(false, () {}, widget.handleKey, true)),
        ),
      ],
    );
  }

  Widget _column(BuildContext context) => GestureDetector(
    // 칸 격자는 세로로만 움직여 가로 밀기와 겹치지 않는다
    behavior: HitTestBehavior.translucent,
    onHorizontalDragUpdate: (d) => _dir.value += (d.primaryDelta ?? 0) / sideDirWidth,
    onHorizontalDragEnd: _dragEnd,
    child: AnimatedBuilder(
      animation: _dir,
      builder: (context, _) {
        final open = _dir.value >= 0.5;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_dir.value > 0)
              SizedBox(
                width: sideDirWidth * _dir.value,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.centerRight,
                    minWidth: sideDirWidth,
                    maxWidth: sideDirWidth,
                    child: DecoratedBox(
                      key: widget.directoryKey,
                      decoration: BoxDecoration(color: Gp.soft),
                      // 한 번에 다 만든다 (작품 60개 안팎) — 고른 줄이 아래에 있어도 처음에 보이게 [SideDirItem]
                      child: SingleChildScrollView(
                        padding: EdgeInsets.only(bottom: navClearance(context)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.rows),
                      ),
                    ),
                  ),
                ),
              ),
            // 목록이 사라져도 칸 자리 상태(받은 칸 · 스크롤)는 그대로
            Expanded(
              key: const ValueKey('side-pane'),
              child: widget.pane(context, SidePane._(open, () => _set(!open), widget.handleKey)),
            ),
          ],
        );
      },
    ),
  );
}

/// 가로 줄 앞 · 뒤에 함께 놓을 것 — 도감 탭이 위 큰 탭 줄을 숨기고 그 탭들 · 필터를 이 줄에 넣는다 (한 줄 덜 쓰기, 2026-12-28 주인)
class SideRowSlots extends InheritedWidget {
  const SideRowSlots({
    super.key,
    this.leading,
    this.tail = const [],
    this.trailing,
    this.buttons = const [],
    required super.child,
  });

  /// 줄 맨 앞에 고정 (밀리지 않는다) — 지금 채널 탭 (▾ 누르면 다른 도감 고르기)
  final Widget? leading;

  /// 로고들 뒤에 이어서 (같이 밀린다) — 포켓몬의 MEZASTAR · Frienda 탭
  final List<Widget> tail;

  /// 줄 오른쪽 끝에 고정 (필터)
  final Widget? trailing;

  /// 그 앞의 가로 · 세로 · 화면 전체 단추 — 도감마다 늘 같은 자리
  final List<Widget> buttons;

  Widget get end => Row(mainAxisSize: MainAxisSize.min, children: [...buttons, ?trailing]);

  static SideRowSlots? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SideRowSlots>();

  /// 불러오는 중 · 오류처럼 목록이 아직 없을 때도 합친 한 줄(맨 앞 탭 · 다른 큰 탭)은 남긴다 — 다른 도감으로 갈 길이 없어지지 않게
  static Widget keepRow(BuildContext context, Widget child) {
    final slots = of(context);
    if (slots?.leading == null) return child;
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: 6),
              slots!.leading!,
              Container(width: 1, height: 22, color: Gp.line),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: slots.tail),
                ),
              ),
              slots.end,
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  @override
  bool updateShouldNotify(SideRowSlots old) =>
      leading != old.leading || tail != old.tail || trailing != old.trailing || buttons != old.buttons;
}

/// 목록이 가로인지 (줄마다 넘기지 않게)
class _SideDirScope extends InheritedWidget {
  const _SideDirScope({required this.horizontal, required super.child});
  final bool horizontal;

  static _SideDirScope? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_SideDirScope>();

  @override
  bool updateShouldNotify(_SideDirScope old) => horizontal != old.horizontal;
}

/// 묶음 목록 한 줄 — 고르면 파란 글자 + 왼쪽 선. 처음 그릴 때 고른 줄이면 목록을 그 줄까지 내린다
class SideDirItem extends StatefulWidget {
  const SideDirItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.image = '',
    this.photo = false,
  });
  final String label;

  /// [image] 가 로고가 아니라 사진 (베이 블레이더 = 가장 새 상품) — 가로 줄: 둥근 네모 사진 + 아래 이름, 세로 목록: 이름만.
  /// 그림이 없는 칸(전체)은 가로 줄에서 격자 아이콘
  final bool photo;

  /// 공식 로고 (건담 도감의 작품) — 있으면 이름 대신 로고, 열리지 않으면 이름
  final String image;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<SideDirItem> createState() => _SideDirItemState();
}

class _SideDirItemState extends State<SideDirItem> {
  @override
  void initState() {
    super.initState();
    if (!widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 목록 하나만 움직인다 (Scrollable.ensureVisible 은 바깥 스크롤까지 움직인다)
      final ro = mounted ? context.findRenderObject() : null;
      if (ro != null && ro.attached) Scrollable.maybeOf(context)?.position.ensureVisible(ro, alignment: 0.3);
    });
  }

  // 낱말 안에서 줄이 바뀌지 않게 ('베이블레이 / 드 X')
  Widget _name(bool selected) => KeepWordsText(
    widget.label,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: Gp.t14,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
      color: selected ? Gp.stageInk : Gp.ink,
    ),
  );

  /// 가로 줄 사진 칸 — 둥근 네모 사진(고르면 파란 테두리) + 이름 (베이 도감 A, 2026-12-28)
  Widget _photoItem(bool selected) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(Gp.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: SizedBox(
          width: 56,
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(3),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Gp.panel,
                  borderRadius: BorderRadius.circular(Gp.radius),
                  border: Border.all(color: selected ? Gp.accent : Gp.line, width: selected ? 2 : 1),
                ),
                child: widget.image.isEmpty
                    ? Icon(Icons.apps, size: Gp.iM, color: Gp.muted)
                    : AppImage(widget.image, fit: BoxFit.contain),
              ),
              const SizedBox(height: 3),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: Gp.t11,
                  color: selected ? Gp.accent : Gp.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// 가로 줄 칸 — 로고 탭 줄(MainTabRow)과 같게: 고른 것 = 원색 + 아래 파란 선, 아닌 것 = 옅게
  Widget _rowItem(bool selected) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: widget.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: widget.image.isEmpty
                    ? Text(
                        widget.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: Gp.t14,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                          color: selected ? Gp.ink : Gp.muted,
                        ),
                      )
                    : Opacity(
                        opacity: selected ? 1 : 0.45,
                        child: Semantics(
                          label: widget.label,
                          excludeSemantics: true,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 110, maxHeight: 34),
                            child: AppImage(
                              widget.image,
                              fit: BoxFit.contain,
                              fallback: Center(child: _name(selected)),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: TabLine(on: selected, width: 24),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final scope = _SideDirScope.of(context);
    if (scope?.horizontal ?? false) {
      return widget.photo ? _photoItem(selected) : _rowItem(selected);
    }
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          decoration: BoxDecoration(
            // 고른 묶음 = 색 띠의 왼쪽 끝 색 — 오른쪽 머리 띠([SidePane.head])와 한 줄로 이어진다
            color: selected ? Gp.p.stageA : null,
          ),
          child: widget.image.isEmpty || widget.photo
              ? _name(selected)
              : Semantics(
                  label: widget.label,
                  excludeSemantics: true,
                  child: SizedBox(
                    height: 40,
                    child: AppImage(
                      widget.image,
                      fit: BoxFit.contain,
                      fallback: Align(alignment: Alignment.centerLeft, child: _name(selected)),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 묶음 목록 안 머리 (검색 '전체'의 채널 · 도감의 시대) — [onTap] 이 있으면 이름 뒤 ›
class SideDirHead extends StatelessWidget {
  const SideDirHead({super.key, required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (_SideDirScope.of(context)?.horizontal ?? false) {
      // 가로 줄에서는 묶음 사이 작은 회색 이름 (앞에 가는 세로 선)
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 6, right: 2),
          child: Row(
            children: [
              Container(width: 1, height: 22, color: Gp.line),
              const SizedBox(width: 8),
              Text(
                onTap == null ? label : '$label ›',
                style: TextStyle(fontSize: Gp.t11, fontWeight: FontWeight.w800, color: Gp.muted),
              ),
            ],
          ),
        ),
      );
    }
    return _column();
  }

  Widget _column() => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 4, 4),
      // › 는 이름 바로 뒤에 붙인다 — 오른쪽 끝에 따로 두면 그만큼 이름 칸이 좁아져 '베이블레이드' 도 한 줄에 못 들었다
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: keepWords(label)),
            // 아이콘(WidgetSpan)은 혼자 다음 줄로 떨어져서 글자 › 를 붙지 않는 빈칸(U+00A0)으로 잇는다
            if (onTap != null) const TextSpan(text: ' ›'),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w800, color: Gp.muted),
      ),
    ),
  );
}
