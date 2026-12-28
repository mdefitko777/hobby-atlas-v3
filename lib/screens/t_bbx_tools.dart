// 베이블레이드 X 도구 줄 · 입구 칸 — 메자스타 도구 줄(R-13)과 같은 모양 (2026-12-23 주인: 「mezastar 同款」).
// 조합 · 저장 · 덱 · 배틀 기록 · 통계 · 카메라. 손잡이 판(r_tag_edge.dart) · 홈 화면 위젯 시트(s_app_shell.dart)가 쓴다.
import 'package:flutter/material.dart';

import '../api.dart';
import '../channels.dart';
import '../l10n/l10n.dart';
import '../detail_pane.dart' show openPage;
import '../models.dart' show CoverStyle;
import '../theme.dart';
import '../widgets.dart';
import 'guide/bbx_guide.dart';
import 'guide/guide_parts.dart' show GuideFind;
import 'r_mezastar_tools.dart' show EdgeToolRow;
import 't_bbx_battle_screen.dart';
import 't_bbx_builder_screen.dart';
import 't_bbx_camera.dart';

class BbxToolRow extends StatelessWidget {
  const BbxToolRow({
    super.key,
    this.loaders = const Loaders(),
    this.onPicked,
    this.onReturned,
    this.padding = const EdgeInsets.symmetric(horizontal: Gp.gutter),
    this.perRow = 0,
  });
  final Loaders loaders;
  final VoidCallback? onPicked;
  final VoidCallback? onReturned;
  final EdgeInsets padding;

  /// 한 줄 칸 수 (0 = 전부 한 줄, 3 = 손잡이 판 A)
  final int perRow;

  @override
  Widget build(BuildContext context) => EdgeToolRow(
    padding: padding,
    perRow: perRow,
    onPicked: onPicked,
    onReturned: onReturned,
    items: [
      (
        const Key('bbx-tool-combo'),
        BeyGlyph(size: Gp.iL, color: Gp.accent),
        '조합',
        (_) => BbxBuilderScreen(loaders: loaders),
      ),
      (
        const Key('bbx-tool-saved'),
        Icons.bookmark_border,
        '저장',
        (_) => BbxBuilderScreen(loaders: loaders, initialTab: 1),
      ),
      (
        const Key('bbx-tool-deck'),
        Icons.view_week_outlined,
        '덱',
        (_) => BbxBuilderScreen(loaders: loaders, initialTab: 2),
      ),
      (const Key('bbx-tool-log'), Icons.edit_note_outlined, '배틀 기록', (_) => BbxBattleScreen(loaders: loaders)),
      (const Key('bbx-tool-stats'), Icons.insights_outlined, '통계', (_) => BbxStatsScreen(loaders: loaders)),
      (
        const Key('bbx-tool-camera'),
        Icons.photo_camera_outlined,
        '카메라',
        (BuildContext c) => openBbxCamera(c, loaders: loaders),
      ),
    ],
  );
}

/// 손잡이 판의 베이블레이드 X 입구 칸 — 누르면 베이 도감 (메자스타 · 프렌다 칸과 한 격자)
Widget bbxEdgeTile(BuildContext context, {Loaders loaders = const Loaders(), VoidCallback? onPicked}) {
  final c = channelOf('beyblade');
  return CategoryTile(
    key: const Key('edge-bbx'),
    image: c.image,
    style: c.cover ?? const CoverStyle(logo: false),
    color: Gp.channelColor('beyblade'),
    icon: Icons.auto_awesome_mosaic_outlined,
    name: tr(c.label),
    onTap: () {
      onPicked?.call();
      openPage(
        context,
        Scaffold(
          appBar: AppBar(
            title: LogoBarTitle(image: c.image, label: tr(c.label)),
          ), // 공식 로고 (공통화면2_f.png)
          body: BbxGuide(loaders: loaders, find: GuideFind('', GuideFilterController())),
        ),
      );
    },
  );
}
