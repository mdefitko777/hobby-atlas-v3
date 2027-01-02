// 섹션 · 탭 · 진행 — 색 막대 제목 · 흰 띠 · 밑줄 탭 · 넘김 점 · 진행 막대 · 목록 맨 끝 합계
import 'package:flutter/material.dart';

import '../theme.dart';
import 'images.dart' show AppImage;

/// 섹션 제목: 굵은 제목 (+ 기간 같은 보조 글 · 오른쪽 버튼 · › 전체 보기)
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.subtitle = '',
    this.trailing,
    this.onMore,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 12, 12),
  });

  final String title;

  /// 회색 작은 글자 (예: 최근 추가 기간)
  final String subtitle;
  final Widget? trailing;

  /// 주면 오른쪽에 › 가 붙고 줄 전체를 누를 수 있다
  final VoidCallback? onMore;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: padding,
      child: Row(
        // 한 줄 제목은 오른쪽 아이콘과 가운데를 맞춘다 (보조 글이 있으면 위 맞춤)
        crossAxisAlignment: subtitle.isEmpty ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
                ),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle,
                      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
          if (onMore != null) Icon(Icons.chevron_right, color: Gp.muted),
        ],
      ),
    );
    return onMore == null ? row : InkWell(onTap: onMore, child: row);
  }
}

/// 글자 + 브랜드 색 밑줄 탭 (채널 바 · 좋아요/구매함 · 사진/바코드)
class UnderlineTab extends StatelessWidget {
  const UnderlineTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.fontSize = 15,
    this.padding = const EdgeInsets.symmetric(horizontal: 8),
    this.underline = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 있으면 글자 뒤에 개수 (선택되면 브랜드 색)
  final int? count;
  final double fontSize;
  final EdgeInsets padding;

  /// 밑줄을 그을까 — 한 화면에 밑줄은 맨 윗줄 한 군데만 (2026-11-21 주인: 둘 다 밑줄이면
  /// "전체" 로 시작하는 두 줄이 똑같아 보였다).
  /// 셸 탭(홈 · 검색 · 캘린더 · 컬렉션)은 위에 채널 바가 보이므로 그 아래 탭 줄은 false + 작게.
  /// 쌓아 연 화면(상세 · 알림 · 친구 컬렉션 · 베이 조합 …)은 채널 바가 가려져 제 탭 줄이 맨 윗줄이라 true 그대로.
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final stage = StageScope.of(context);
    final idle = stage ? Gp.stageMuted : Gp.faint;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: label),
                    if (count != null)
                      TextSpan(
                        text: ' $count',
                        style: TextStyle(color: selected ? Gp.accent : idle),
                      ),
                  ],
                ),
                style: TextStyle(
                  fontSize: fontSize,
                  letterSpacing: 0.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? (stage ? Gp.stageInk : Gp.ink) : idle,
                ),
              ),
              if (underline && !stage) ...[const SizedBox(height: 4), TabLine(on: selected, width: 20)],
            ],
          ),
        ),
      ),
    );
  }
}

/// 고른 탭 아래 짧은 줄 — 아바타 고리와 같은 파랑 → 민트
class TabLine extends StatelessWidget {
  const TabLine({super.key, required this.on, required this.width});
  final bool on;
  final double width;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    height: 2.5,
    width: on ? width : 0,
    decoration: BoxDecoration(gradient: Gp.accentGradient, borderRadius: BorderRadius.circular(2)),
  );
}

/// 이 아래는 색 띠 위다 — 탭 · 아이콘이 띠에 맞는 글자색을 쓴다
class StageScope extends InheritedWidget {
  const StageScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StageScope>() != null;

  @override
  bool updateShouldNotify(StageScope old) => false;
}

/// 색 띠 — 하늘 → 민트 바탕 + 띠 위 글자 · 아이콘색 (배틀 추천 · 순위 머리)
class StageBand extends StatelessWidget {
  const StageBand({super.key, required this.child, this.radius = 0});
  final Widget child;

  /// 넓은 화면의 왼쪽 칸에서는 둥근 판
  final double radius;

  @override
  Widget build(BuildContext context) => StageScope(
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: Gp.stageGradient, borderRadius: BorderRadius.circular(radius)),
      child: Material(
        type: MaterialType.transparency,
        textStyle: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(color: Gp.stageInk),
        child: IconTheme.merge(
          data: IconThemeData(color: Gp.stageInk),
          child: child,
        ),
      ),
    ),
  );
}

/// 색 띠가 이어지는 위 줄 — AppBar 의 바탕
PreferredSizeWidget stageAppBar({required Widget title, Widget? leading, List<Widget> actions = const []}) => AppBar(
  leading: leading,
  backgroundColor: Gp.p.stageA, // 상태 줄 글자색(어둡게 · 밝게)을 이 색으로 정한다
  foregroundColor: Gp.stageInk,
  flexibleSpace: Container(decoration: BoxDecoration(gradient: Gp.stageGradient)), // 빈 Container 는 칸을 다 채운다
  title: title,
  actions: actions,
);

/// 넘김 위치 점 — 지금 쪽은 브랜드 색 긴 막대
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.index, this.center = true});
  final int count;
  final int index;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            width: i == index ? 16 : 5,
            height: 4,
            decoration: BoxDecoration(color: i == index ? Gp.accent : Gp.line, borderRadius: BorderRadius.circular(2)),
          ),
      ],
    );
  }
}

/// 브랜드 색 진행 막대 (도감 수집 · 일치도)
class AccentBar extends StatelessWidget {
  AccentBar({super.key, required this.value, this.height = 4, Color? color}) : color = color ?? Gp.accent;
  final double value;
  final double height;

  /// 비교용 두 번째 막대는 Gp.faint
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: Gp.soft,
        color: color,
      ),
    );
  }
}

/// 흰 띠 섹션 — 위에 회백색 틈 10을 두어 섹션마다 층이 보이게 (홈 · 상세). 흰 바탕이라 틈 위에 머리카락 줄
class SectionPanel extends StatelessWidget {
  const SectionPanel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 18)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      // Material: 안의 ListTile · InkWell 누름 물결이 흰 바탕 위에 보이게
      child: Material(
        color: Gp.panel,
        shape: Border(top: Gp.bandLine),
        child: SizedBox(
          width: double.infinity,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// AppBar 두 줄 제목 — 이름(t16) + 아래 민트 "수집 n / m" (작품 도감 · 태그 도감). [count] 가 비면 한 줄
class BarTitle extends StatelessWidget {
  const BarTitle(this.title, {super.key, this.count = ''});
  final String title;
  final String count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w600),
      ),
      if (count.isNotEmpty)
        Text(
          count,
          style: TextStyle(fontSize: Gp.t12, color: Gp.own, fontWeight: FontWeight.w500),
        ),
    ],
  );
}

/// 위 줄 제목 = 공식 로고 (+ 뒤에 짧은 글자, 예: 지역 KR). 로고가 없으면 [BarTitle] 글자 (2026-12-28 대개편 §14)
class LogoBarTitle extends StatelessWidget {
  const LogoBarTitle({super.key, required this.image, required this.label, this.suffix = ''});
  final String image;
  final String label;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    if (image.isEmpty) return BarTitle(suffix.isEmpty ? label : '$label $suffix');
    return Semantics(
      label: suffix.isEmpty ? label : '$label $suffix',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120, maxHeight: 30),
            child: AppImage(image, fit: BoxFit.contain),
          ),
          if (suffix.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              suffix,
              style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// 목록 맨 끝의 조용한 합계 — 큰 숫자 + 작은 이름 짝들 (컬렉션 F-4 · 캘린더 H-9c). 판 · 테두리 없이 가는 줄 아래.
/// 탭 · 목록 머리에는 수를 쓰지 않고 여기에만 (2026-11-20 주인)
class ListSummary extends StatelessWidget {
  const ListSummary(this.items, {super.key});

  /// (숫자 글자, 이름) — 값이 없는 짝은 부르는 쪽이 뺀다
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
    padding: const EdgeInsets.only(top: 14),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Gp.line)),
    ),
    child: Wrap(
      spacing: 28,
      runSpacing: 12,
      children: [
        for (final (value, label) in items)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: const TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
            ],
          ),
      ],
    ),
  );
}

/// 아직 적은 것이 없는 줄 — 회색 둥근 칸 · 아이콘 + 이름 · 오른쪽 회색 + (앱 전체 「+ 칸」 모양, 2026-12-28 대개편)
class AddRow extends StatelessWidget {
  const AddRow({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.soft,
    borderRadius: BorderRadius.circular(Gp.radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: Gp.iM, color: Gp.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: Gp.t14)),
            ),
            Icon(Icons.add, size: Gp.iM, color: Gp.muted),
          ],
        ),
      ),
    ),
  );
}
