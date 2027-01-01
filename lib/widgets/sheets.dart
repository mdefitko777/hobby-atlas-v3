// 아래 시트 한 벌 — 여는 법(showGpSheet) · 고르는 시트 틀(GpPickSheet: 제목 · 초기화 · 내용 · "n개 보기")
// · 하나 고르기 · 네모 세그먼트 · 체크 칸 · 펼치는 줄
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'buttons.dart';
import 'sections.dart';

/// 필터 · 고르기 시트 높이 (화면의 62%)
const gpSheetHeight = 0.62;

/// 아래 시트 열기 — 흰 바탕 · 손잡이는 테마(lib/theme.dart bottomSheetTheme).
/// [heightFactor] = 화면의 그만큼 높이(필터 시트 [gpSheetHeight]), 없으면 내용 높이.
/// 아래쪽 내비게이션 줄(태블릿 작업 표시줄 포함) 높이만큼은 여기서 늘 띄운다 — 시트마다 SafeArea 를 넣을 필요 없음
/// (2026-12-12 주인: 계산 시트 아래 절반이 가려졌다). [tall] = 내용이 길어 화면 절반을 넘을 수 있다 · [keyboard] = 글자 칸이 있어 키보드만큼 올린다
Future<T?> showGpSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double? heightFactor,
  bool tall = false,
  bool keyboard = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: heightFactor != null || tall || keyboard,
  builder: (sheet) {
    Widget child = SafeArea(
      top: false,
      child: Builder(builder: builder), // 안쪽은 이미 띄운 화면 크기로 본다 (두 번 띄우지 않게)
    );
    if (heightFactor != null) child = FractionallySizedBox(heightFactor: heightFactor, child: child);
    if (keyboard) {
      child = Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: child,
      );
    }
    return child;
  },
);

/// 고르는 시트 틀 (상품 필터 · 도감 필터 · 태그 필터): 제목 + 초기화 · 스크롤 내용 · 아래 주 버튼 "n개 보기"
class GpPickSheet extends StatelessWidget {
  const GpPickSheet({
    super.key,
    required this.title,
    required this.children,
    required this.hits,
    required this.noHitLabel,
    required this.onApply,
    required this.onReset,
  });

  final String title;
  final List<Widget> children;

  /// 지금 조건에 맞는 개수 — 0 이면 버튼이 회색 [noHitLabel] (P01 고르는 동안 개수)
  final int hits;
  final String noHitLabel;
  final VoidCallback onApply;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 시트 머리는 모든 시트가 같은 SectionHeader (색 막대 + t16)
        SectionHeader(
          title,
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
          trailing: TextButton(
            onPressed: onReset,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Text(tr('초기화'), style: TextStyle(color: Gp.muted)),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), children: children),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: GradientButton(
            label: hits == 0 ? noHitLabel : trf('결과 {n}개', {'n': hits}), // 「n개 보기」 (2026-12-28 대개편 §5)
            onPressed: hits == 0 ? null : onApply,
          ),
        ),
      ],
    ),
  );
}

/// 고른 값 한 줄 요약 — 없으면 '전체', 하나면 그것, 여럿이면 "첫 것 외 n".
/// 고른 값은 한국어 자료 값이라 [label] 로 보이는 이름을 만든다 (기본 tr — 작품처럼 따로 이름이 있으면 넘긴다)
String pickSummary(Set<String> s, {String Function(String) label = tr}) => s.isEmpty
    ? tr('전체')
    : (s.length == 1 ? label(s.first) : trf('{first} 외 {n}', {'first': label(s.first), 'n': s.length - 1}));

/// 하나 고르기 바텀 시트 — 제목 + 줄마다 이름, 고른 줄은 브랜드 색 글자 + ✓ (정렬 · 언어 공통)
Future<T?> showPickSheet<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required T current,
  required String Function(T) label,
}) {
  return showGpSheet<T>(
    context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title, padding: const EdgeInsets.fromLTRB(20, 0, 20, 6)),
          for (final v in values)
            InkWell(
              onTap: () => Navigator.pop(sheet, v),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label(v),
                        style: TextStyle(
                          fontSize: Gp.t14,
                          color: v == current ? Gp.accent : Gp.ink,
                          fontWeight: v == current ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (v == current) Icon(Icons.check, size: Gp.iM, color: Gp.accent),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// 네모 세그먼트 (캡슐 대신) — 한 줄에 하나만 고름. 필터 · 홈 · 캘린더가 같이 쓴다
class SquareSegments<T> extends StatelessWidget {
  const SquareSegments({
    super.key,
    required this.values,
    required this.current,
    required this.child,
    required this.onPick,
    this.height = 34,
  });
  final List<T> values;
  final T current;
  final Widget Function(T) child;
  final ValueChanged<T> onPick;

  /// 필터 · 탭 줄 34, 상세의 기록 줄(수량 · 구매가와 같은 줄) 44
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: Gp.line),
        borderRadius: BorderRadius.circular(Gp.rSmall),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (final (i, v) in values.indexed) ...[
            if (i > 0) VerticalDivider(width: 1, color: Gp.line),
            Expanded(
              child: Material(
                color: v == current ? Gp.accent.withValues(alpha: 0.12) : Gp.panel,
                child: InkWell(
                  onTap: () => onPick(v),
                  child: Center(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: Gp.t12,
                        fontWeight: v == current ? FontWeight.w700 : FontWeight.w400,
                        color: v == current ? Gp.accent : Gp.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: child(v),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 체크 칸 2열 (네모 체크 · 이름, 맞는 상품이 없는 칸은 옅게).
/// 이름을 누르면 고르고, 오른쪽 × 를 누르면 뺀다 ([excluded] · [onExclude] 를 줄 때만) — 칸 하나에 아무것도 아님 · 고름 · 뺌
class CheckGrid extends StatelessWidget {
  const CheckGrid({
    super.key,
    required this.values,
    required this.selected,
    required this.countOf,
    required this.onToggle,
    this.excluded,
    this.onExclude,
    this.columns = 2,
    this.label = tr,
  });

  /// 한국어 자료 값 (고른 것 · 개수 셈에 그대로 쓴다)
  final List<String> values;
  final Set<String> selected;
  final int Function(String) countOf;
  final ValueChanged<String> onToggle;

  /// 뺀 값 · 빼기 바꾸기 — 둘을 같이 넘기면 칸마다 × 가 붙는다 (상품 필터).
  /// 없으면 고르기만 하는 칸 (도감 · 태그 필터)
  final Set<String>? excluded;
  final ValueChanged<String>? onExclude;
  final int columns;

  /// 값 → 보이는 이름 (기본 tr — 작품처럼 따로 이름이 있으면 넘긴다)
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final out = excluded ?? const <String>{};
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        children: [
          // 칸마다 개수는 쓰지 않는다 (둘러보는 화면에 숫자를 늘어놓지 않기, 2026-11-14). 맞는 상품이 없는 칸은 옅게 두지 않고
          // 숨긴다 (2026-11-20 주인: 회색 칸 싫음 — liveValues 와 같은 규칙). 고른 · 뺀 칸은 0 이어도 보여야 풀 수 있다
          for (final v in values)
            if (selected.contains(v) || out.contains(v) || countOf(v) > 0)
              SizedBox(
                width: box.maxWidth / columns,
                child: _cell(v, on: selected.contains(v), off: out.contains(v)),
              ),
        ],
      ),
    );
  }

  Widget _cell(String v, {required bool on, required bool off}) {
    final pick = InkWell(
      onTap: () => onToggle(v),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: on ? Gp.accent : Gp.panel,
                borderRadius: BorderRadius.circular(Gp.rSmall),
                border: Border.all(color: on ? Gp.accent : (off ? Gp.ghost : Gp.line)),
              ),
              child: on ? Icon(Icons.check, size: Gp.iS, color: Gp.bg) : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label(v),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: Gp.t14,
                  color: off ? Gp.faint : Gp.ink,
                  decoration: off ? TextDecoration.lineThrough : null,
                  decorationColor: off ? Gp.faint : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
    final exclude = onExclude;
    if (exclude == null) return pick;
    return Row(
      children: [
        Expanded(child: pick),
        Semantics(
          button: true,
          toggled: off,
          label: tr('제외'),
          excludeSemantics: true,
          child: Tooltip(
            message: tr('제외'),
            child: InkWell(
              onTap: () => exclude(v),
              borderRadius: BorderRadius.circular(Gp.rSmall),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 7, 2, 7),
                child: Icon(off ? Icons.cancel : Icons.cancel_outlined, size: Gp.iS, color: off ? Gp.danger : Gp.ghost),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 한 줄 눌러 펼치기 (작품 · 라인 · 기간 · 가격)
class ExpandRow extends StatelessWidget {
  const ExpandRow({super.key, required this.title, required this.summary, required this.open, required this.onTap});
  final String title;
  final String summary;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text(
              summary,
              style: TextStyle(fontSize: Gp.t12, color: summary == '전체' || summary == tr('전체') ? Gp.faint : Gp.accent),
            ),
            const SizedBox(width: 4),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: const Duration(milliseconds: 150),
              child: Icon(Icons.expand_more, size: Gp.iM, color: Gp.muted),
            ),
          ],
        ),
      ),
    );
  }
}
