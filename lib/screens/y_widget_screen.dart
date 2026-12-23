// 화면 Y: 홈 화면 위젯 — 서랍 › 위젯 (놓인 위젯 고치기 · 새로 놓기), 위젯을 놓을 때 · 위젯 길게 누르기 › 설정 (WidgetConfigActivity).
// 2026-12-23 주인: 보일 기능은 사람마다 고른다. 누르면 고르고 다시 누르면 뺀다, 숫자 = 놓이는 순서, 위 미리 보기가 바로 바뀐다.
//
// ┌──────── 디자인 가이드 대응표: Y 위젯 ──────────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ Y-1  │ WidgetPreview (바탕 화면 위 유리 판)  │ 위젯 미리 보기 (4×1 · 1×1 · 2×1 · 2×2)   │ P07 · P08     │
// │ Y-2  │ _ToolTile (색 바탕 아이콘 + 순서 숫자) │ 기능 고르기 (묶음별)                     │ P07           │
// │ Y-3  │ WidgetsPage                        │ 홈 화면에 놓인 위젯 · 새로 놓기            │ P07 · P09     │
// │ Y-4  │ WidgetHowTo                        │ 손으로 놓는 법 (런처가 바로 놓기를 못 하면)  │ P09           │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../detail_pane.dart';
import '../home_widgets.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';

/// 바탕 화면 색 (미리 보기 뒤) — 위젯은 바탕 화면 위에 놓이므로 흰 바탕에 그리면 유리가 보이지 않는다
const _wallpaper = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFB9B4D4), Color(0xFF6F7BAE), Color(0xFF26305E)],
);

/// Y-1 위젯 한 개를 cellsW × cellsH 칸 크기로 (칸 = [cell] 픽셀)
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.group,
    required this.tools,
    this.cellsW = 4,
    this.cellsH = 1,
    this.cell = 64,
  });
  final WidgetGroup group;
  final List<String> tools;
  final int cellsW;
  final int cellsH;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final gap = cell * 0.38; // 칸 사이 (홈 화면처럼)
    final w = cellsW * cell + (cellsW - 1) * gap;
    final h = cellsH * cell + (cellsH - 1) * gap;
    final shown = [for (final id in tools) ?widgetToolById[id]];
    final single = cellsW == 1 && cellsH == 1;
    final icon = cell * 0.42;
    Widget body;
    if (single) {
      final only = shown.length == 1 ? shown.first : null;
      body = Center(
        child:
            only?.glyph(size: cell * 0.5, color: only.group.light) ??
            widgetGroupGlyph(group, size: cell * 0.5, color: group.light),
      );
    } else {
      final (rows, cols) = widgetGrid(shown.length, w - 12, h - 12);
      body = Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            for (var r = 0; r < rows; r++)
              Expanded(
                child: Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      Expanded(
                        child: Center(
                          child: switch (r * cols + c) {
                            final i when i < shown.length => FittedBox(
                              child: shown[i].glyph(size: icon, color: shown[i].group.light),
                            ),
                            _ => const SizedBox.shrink(),
                          },
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0x552C303C), // HomeWidgets.kt widget_glass 와 같다
        borderRadius: BorderRadius.circular(cell * 0.34),
        border: Border.all(color: const Color(0x46FFFFFF)),
      ),
      child: body,
    );
  }
}

/// 바탕 화면 판 위에 미리 보기들
class _Wallpaper extends StatelessWidget {
  const _Wallpaper({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(gradient: _wallpaper, borderRadius: BorderRadius.circular(Gp.radius + 6)),
    padding: const EdgeInsets.all(18),
    alignment: Alignment.center,
    child: child,
  );
}

/// 위젯 하나 고치기 — 보일 기능 고르기. [config] = 홈 화면에서 위젯을 놓을 때 · 설정으로 열렸다 (다 하면 그 창을 닫는다)
class WidgetEditScreen extends StatefulWidget {
  const WidgetEditScreen({super.key, required this.target, this.config = false});
  final PlacedWidget target;
  final bool config;

  @override
  State<WidgetEditScreen> createState() => _WidgetEditScreenState();
}

class _WidgetEditScreenState extends State<WidgetEditScreen> {
  late List<String> _picked = [...widget.target.tools];

  void _toggle(String id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  Future<void> _save() async {
    await HomeWidgets.save(widget.target.id, _picked);
    if (!mounted) return;
    if (widget.config) {
      await HomeWidgets.done();
    } else {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.target.group;
    return Scaffold(
      appBar: AppBar(
        leading: widget.config
            ? IconButton(tooltip: tr('닫기'), icon: const Icon(Icons.close), onPressed: HomeWidgets.done)
            : null,
        title: BarTitle(tr('위젯')),
        actions: [
          IconButton(
            key: const ValueKey('widget-reset'),
            tooltip: tr('처음대로'),
            icon: const Icon(Icons.restart_alt),
            onPressed: () => setState(() => _picked = widgetDefaults(g)),
          ),
          IconButton(
            key: const ValueKey('widget-save'),
            tooltip: tr('저장'),
            icon: const Icon(Icons.check),
            onPressed: _picked.isEmpty ? null : _save,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 24),
        children: [
          // Y-1 크기마다 — 작아도 고른 기능은 다 보인다
          _Wallpaper(
            child: LayoutBuilder(
              builder: (context, box) {
                final cell = ((box.maxWidth - 3 * 0.38 * 64) / 4).clamp(40.0, 64.0);
                return Column(
                  children: [
                    WidgetPreview(group: g, tools: _picked, cell: cell),
                    SizedBox(height: cell * 0.38),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        WidgetPreview(group: g, tools: _picked, cellsW: 1, cell: cell * 0.8),
                        SizedBox(width: cell * 0.3),
                        WidgetPreview(group: g, tools: _picked, cellsW: 2, cell: cell * 0.8),
                        SizedBox(width: cell * 0.3),
                        WidgetPreview(group: g, tools: _picked, cellsW: 2, cellsH: 2, cell: cell * 0.8),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          // Y-2 묶음마다 — 이 위젯의 묶음을 맨 위로
          for (final group in [g, ...WidgetGroup.values.where((x) => x != g)]) ...[
            _GroupHeader(group),
            Wrap(
              spacing: 6,
              runSpacing: 10,
              children: [
                for (final t in widgetTools)
                  if (t.group == group) _ToolTile(tool: t, order: _picked.indexOf(t.id), onTap: () => _toggle(t.id)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.group);
  final WidgetGroup group;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 12),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(color: group.strong, borderRadius: BorderRadius.circular(2)),
        ),
        Text(
          tr(group.label),
          style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

/// Y-2 기능 하나 — 고르면 묶음 색 바탕 · 테두리 · 순서 숫자, 아니면 회색
class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.tool, required this.order, required this.onTap});
  final WidgetTool tool;

  /// 0 부터, 안 골랐으면 -1
  final int order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = order >= 0;
    final c = tool.group.strong;
    return Semantics(
      selected: on,
      button: true,
      label: tr(tool.label),
      child: InkWell(
        key: ValueKey('widget-tool-${tool.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 74,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? c.withValues(alpha: Gp.p.dark ? 0.24 : 0.10) : Gp.line.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: on ? c : Colors.transparent, width: 2),
                    ),
                    child: tool.glyph(size: 28, color: on ? c : Gp.faint),
                  ),
                  if (on)
                    Positioned(
                      right: -6,
                      top: -6,
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                        child: Text(
                          '${order + 1}',
                          style: const TextStyle(color: Colors.white, fontSize: Gp.t11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  tr(tool.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: Gp.t12, color: on ? Gp.ink : Gp.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 서랍 › 위젯 열기
void openWidgets(BuildContext context) => openPage(context, const WidgetsPage(), id: 'widgets');

/// Y-3 홈 화면에 놓인 위젯 (누르면 고치기) · 새로 놓기 (묶음마다 ＋)
class WidgetsPage extends StatefulWidget {
  const WidgetsPage({super.key});

  @override
  State<WidgetsPage> createState() => _WidgetsPageState();
}

class _WidgetsPageState extends State<WidgetsPage> with WidgetsBindingObserver {
  List<PlacedWidget>? _placed;
  bool _canPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // 홈 화면에 놓고 돌아오면 목록을 다시 읽는다
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final placed = await HomeWidgets.placed();
    final canPin = await HomeWidgets.canPin();
    if (!mounted) return;
    setState(() {
      _placed = placed;
      _canPin = canPin;
    });
  }

  Future<void> _edit(PlacedWidget w) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => WidgetEditScreen(target: w)));
    if (saved == true) _load();
  }

  Future<void> _add(WidgetGroup g) async {
    final ok = _canPin && await HomeWidgets.pin(g);
    if (!ok && mounted) {
      showGpSheet<void>(
        context,
        builder: (_) => const SafeArea(
          child: Padding(padding: EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 16), child: WidgetHowTo()),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final placed = _placed;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(tr('위젯')),
        // 놓는 법은 ? 안에 (화면에는 위젯 그림만 — 2026-12-23 주인: 글자가 너무 많다)
        actions: [
          HelpButton.sheet(
            title: tr('위젯'),
            builder: (_) => const SafeArea(
              child: Padding(padding: EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 16), child: WidgetHowTo()),
            ),
          ),
        ],
      ),
      body: placed == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (placed.isNotEmpty) ...[
                  SectionHeader(tr('홈 화면')),
                  for (final w in placed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10),
                      child: InkWell(
                        key: ValueKey('placed-widget-${w.id}'),
                        onTap: () => _edit(w),
                        borderRadius: BorderRadius.circular(Gp.radius + 6),
                        child: _Wallpaper(
                          child: Row(
                            children: [
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: WidgetPreview(group: w.group, tools: w.tools, cell: 56),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Icon(Icons.edit_outlined, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                SectionHeader(tr('추가')),
                for (final g in WidgetGroup.values)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10),
                    child: InkWell(
                      key: ValueKey('add-widget-${g.id}'),
                      onTap: () => _add(g),
                      borderRadius: BorderRadius.circular(Gp.radius + 6),
                      child: _Wallpaper(
                        child: Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: WidgetPreview(group: g, tools: widgetDefaults(g), cell: 56),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(Icons.add_circle_outline, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// 한 단계 = 아이콘 동그라미 + 한 줄 (새 기능 화면과 같은 모양)
class HowToStep extends StatelessWidget {
  const HowToStep(this.icon, this.text, {super.key, this.color});
  final Widget icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: (color ?? Gp.accent).withValues(alpha: 0.12), shape: BoxShape.circle),
          child: IconTheme(
            data: IconThemeData(size: 20, color: color ?? Gp.accent),
            child: icon,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: Gp.t14, height: 1.35)),
        ),
      ],
    ),
  );
}

/// Y-4 위젯 놓는 법 · 고치는 법
class WidgetHowTo extends StatelessWidget {
  const WidgetHowTo({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HowToStep(const Icon(Icons.touch_app_outlined), tr('홈 화면 빈 곳 길게 누르기')),
      HowToStep(const Icon(Icons.widgets_outlined), tr('위젯 › Hobby Atlas')),
      HowToStep(const Icon(Icons.checklist), tr('보일 기능 고르기')),
      HowToStep(const Icon(Icons.open_in_full), tr('모서리를 끌어 크기 바꾸기')),
      HowToStep(const Icon(Icons.ads_click), tr('1×1 은 누르면 고르는 창')),
      HowToStep(const Icon(Icons.edit_outlined), tr('바꾸기: 위젯 길게 누르기 › 설정')),
    ],
  );
}
