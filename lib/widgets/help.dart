// ? 도움말 — 화면의 안내([CoachTour])를 동그라미 · 화살표로 한 장씩 (P10, 2026-12-23 주인).
// 쌓아 연 화면은 AppBar 오른쪽 끝 ? (크기는 ToolIcon 한 칸). 네 탭 · 내 정보는 처음 열 때 저절로 한 번,
// 다시 보기는 서랍 › 사용법([HelpPage]).
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';
import 'buttons.dart';
import 'coach.dart';
import 'sections.dart';
import 'toolbar.dart';

/// ? 버튼 — 누르면 이 화면의 안내([CoachTour])를 ‹ › 로 넘겨 본다 (2026-12-23 주인: 몇 번이고 다시 볼 수 있게).
/// 처음 이 화면을 열면 앞 몇 장이 저절로 한 번 ([Coach.firstRun]). [raised] = 사진 위에 떠 있는 흰 원
class HelpButton extends StatefulWidget {
  const HelpButton({super.key, required this.tour, this.raised = false, this.color, this.auto = true});

  final CoachTour tour;
  final bool raised;

  /// 아이콘 색 (기본: 옅은 회색 — 상세 화면 위 줄처럼 다른 단추와 나란하면 진하게)
  final Color? color;

  /// 처음 열 때 저절로 띄우기
  final bool auto;

  static String get tip => tr('도움말');

  @override
  State<HelpButton> createState() => _HelpButtonState();
}

class _HelpButtonState extends State<HelpButton> {
  @override
  void initState() {
    super.initState();
    if (widget.auto) WidgetsBinding.instance.addPostFrameCallback((_) => Coach.firstRun(context, widget.tour));
  }

  void _open() => Coach.show(context, widget.tour);

  @override
  Widget build(BuildContext context) {
    if (widget.raised) {
      return RaisedCircleButton(
        tooltip: HelpButton.tip,
        onTap: _open,
        child: Icon(Icons.help_outline, size: Gp.iM, color: Gp.ink),
      );
    }
    return SizedBox(
      width: ToolIcon.width,
      height: 48,
      child: IconButton(
        key: const Key('help-button'),
        tooltip: HelpButton.tip,
        padding: EdgeInsets.zero,
        onPressed: _open,
        icon: Icon(Icons.help_outline, size: Gp.iM, color: widget.color ?? Gp.muted),
      ),
    );
  }
}

/// 사용법 — 화면 이름 한 줄씩, 누르면 그 화면의 안내를 ‹ › 로 (단추는 그 화면에 없으니 그림 카드로)
class HelpPage extends StatelessWidget {
  const HelpPage({super.key, required this.tours});
  final List<CoachTour> tours;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('사용법'))),
      body: ListView(
        padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          SectionPanel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final t in tours)
                  ListTile(
                    key: ValueKey('help-tour-${t.id}'),
                    title: Text(t.title),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${t.steps.length}', style: TextStyle(color: Gp.muted)),
                        Icon(Icons.chevron_right, color: Gp.faint),
                      ],
                    ),
                    onTap: () => Coach.show(context, t),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
