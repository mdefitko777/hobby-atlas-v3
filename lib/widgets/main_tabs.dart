// 다섯 아래 탭 머리의 셋째 줄 — 큰 탭 (공식 로고, 없으면 아이콘 + 글자). 고른 것만 밑줄 (2026-12-28 대개편).
// 머리 줄 차례: 아바타 줄 → 채널 바 → 이 줄 → 작은 탭 + 도구 아이콘(ToolRow) — 다섯 탭이 같은 높이.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'images.dart';
import 'toolbar.dart' show ToolIcon;

/// 큰 탭 하나 — [image] 가 있으면 로고 그림만, 없으면 [icon] + [label]
class MainTab {
  const MainTab({required this.id, required this.label, this.image = '', this.icon});
  final String id;
  final String label;
  final String image;
  final IconData? icon;
}

/// 셋째 줄: 옆으로 밀어 보는 큰 탭 줄. 로고는 고른 것 = 원색, 아닌 것 = 옅게 (상자 · 테두리 없이)
class MainTabRow extends StatelessWidget {
  const MainTabRow({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
    this.trailing,
    this.keyPrefix = 'main-tab-',
  });

  /// 탭마다 붙는 Key 앞부분 (테스트가 글자 대신 찾는다 — 컬렉션은 옛 탭 줄과 같은 'tab-')
  final String keyPrefix;

  final List<MainTab> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  /// 줄 오른쪽 끝 (홈 새 소식의 필터처럼 그 줄에만 있는 아이콘)
  final Widget? trailing;

  static const height = 48.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _row(box.maxWidth));

  Widget _row(double width) {
    // 좁은 폰(320)에서 아이콘 + 글자 탭 넷이 넘치면 아이콘을 빼고 글자만 (컬렉션: My Page · 좋아요 · 예약 · 구매함)
    final compact = width < 400 && tabs.where((t) => t.icon != null && t.image.isEmpty).length >= 4;
    Widget one(MainTab t) => MainTabItem(
      tab: t,
      selected: t.id == selected,
      keyPrefix: keyPrefix,
      compact: compact,
      onTap: () => onSelect(t.id),
    );

    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(children: [for (final t in tabs) one(t)]),
            ),
          ),
          if (trailing case final w?) Padding(padding: const EdgeInsets.only(right: 8), child: w),
        ],
      ),
    );
  }
}

/// 큰 탭 줄의 탭 하나 — 줄 밖(도감 가로 로고 줄 맨 앞)에서도 같은 모양으로 쓴다
class MainTabItem extends StatelessWidget {
  const MainTabItem({
    super.key,
    required this.tab,
    required this.selected,
    required this.onTap,
    this.more = false,
    this.keyPrefix = 'main-tab-',
    this.compact = false,
    this.underline = true,
  });
  final MainTab tab;
  final bool selected;
  final VoidCallback onTap;

  /// 이름 뒤 ▾ — 누르면 다른 도감을 고르는 시트 (한 줄로 합쳤을 때)
  final bool more;
  final String keyPrefix;
  final bool compact;

  /// false = 고른 표시를 굵기로만 (같은 줄에 고른 로고가 따로 있을 때)
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final t = tab;
    final on = selected;
    final logo = t.image.isNotEmpty;
    final body = logo
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: on ? 1 : 0.38,
                child: SizedBox(width: 64, height: 26, child: AppImage(t.image, fit: BoxFit.contain)),
              ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (t.icon case final i?) ...[
                Icon(i, size: Gp.iS, color: on ? Gp.ink : Gp.faint),
                const SizedBox(width: 4),
              ],
              Text(
                t.label,
                style: TextStyle(
                  fontSize: Gp.t14,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                  color: on ? Gp.ink : Gp.faint,
                ),
              ),
            ],
          );
    return Semantics(
      button: true,
      selected: on,
      label: t.label,
      child: GestureDetector(
        key: ValueKey('$keyPrefix${t.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 28,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    body,
                    if (more) Icon(Icons.expand_more, size: Gp.iM, color: Gp.ink),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 2,
                width: on && underline ? (logo ? 40 : 24) : 0,
                color: Gp.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 가로 ↔ 세로 단추 — 아이콘 = 지금 모양. 도감 · 종류 줄 오른쪽 끝, 필터 앞
/// (2027-01-02 주인: 맨 앞 칸 두 번 누르기는 눈에 안 띄고 잘 안 눌렸다 → 늘 보이는 단추)
class DirFlipButton extends StatelessWidget {
  const DirFlipButton({super.key = const ValueKey('dir-flip'), required this.horizontal, required this.onTap});
  final bool horizontal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ToolIcon(
    icon: dirLayoutIcon(horizontal: horizontal),
    tip: tr('가로 · 세로'),
    onTap: onTap,
  );
}

/// 반반 화면에서 이 탭이 화면 전체를 쓰나 ([full] null = 단추 없음: 폰 · 도감과 종류가 아닌 탭). 앱 셸이 둔다
class PaneFullScope extends InheritedWidget {
  const PaneFullScope({super.key, required this.full, required this.onToggle, required super.child});
  final bool? full;
  final VoidCallback onToggle;

  @override
  bool updateShouldNotify(PaneFullScope old) => full != old.full;
}

/// 화면 전체 ↔ 반 단추 (폴드 펼침 · 넓은 화면의 도감 · 종류). 좁은 화면에서는 자리도 없다
class PaneFullButton extends StatelessWidget {
  const PaneFullButton({super.key = const ValueKey('pane-full')});

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PaneFullScope>();
    final full = scope?.full;
    if (full == null) return const SizedBox.shrink();
    return ToolIcon(
      icon: full ? Icons.vertical_split : Icons.view_sidebar_outlined,
      tip: full ? tr('반 화면') : tr('전체 화면'),
      color: full ? Gp.accent : null,
      onTap: scope!.onToggle,
    );
  }
}

/// 가로 ↔ 세로 아이콘 — 지금 모양을 보인다 (가로 = 위아래 나뉨, 세로 = 왼쪽 목록)
IconData dirLayoutIcon({required bool horizontal}) =>
    horizontal ? Icons.horizontal_split_outlined : Icons.vertical_split_outlined;

/// 넷째 줄 왼쪽: 작은 탭 (밑줄 없이 굵기 · 색으로만). [ToolRow.leading] 에 넣는다
class SubTabRow extends StatelessWidget {
  const SubTabRow({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.lead,
    this.tail = const [],
  });

  /// 탭들 뒤에 이어서 (도감 가로 한 줄: 같은 묶음의 다른 큰 탭)
  final List<Widget> tail;

  /// (값, 보이는 글자)
  final List<(String, String)> labels;
  final String selected;
  final ValueChanged<String> onSelect;

  /// 맨 왼쪽 (목차 열기 · 지역 KR ▾)
  final Widget? lead;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const ClampingScrollPhysics(),
    child: Row(
      children: [
        ?lead,
        for (final (i, (v, label)) in labels.indexed)
          Semantics(
            button: true,
            selected: v == selected,
            child: GestureDetector(
              key: ValueKey('sub-tab-$v'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(v),
              child: Padding(
                padding: EdgeInsets.fromLTRB(i == 0 && lead == null ? 0 : 8, 12, 8, 12),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: v == selected ? FontWeight.w700 : FontWeight.w400,
                    color: v == selected ? Gp.ink : Gp.faint,
                  ),
                ),
              ),
            ),
          ),
        ...tail,
      ],
    ),
  );
}
