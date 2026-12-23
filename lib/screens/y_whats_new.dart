// 화면 Y2: 새 기능 — 서랍 › 새 기능. 이번에 생긴 것과 쓰는 법을 아이콘 + 짧은 한 줄씩 (2026-12-23 주인).
// 읽지 않았으면 서랍 줄 · 왼쪽 위 아바타에 파란 점 ([WhatsNew.unseen]). 열면 지운다.
// 새 판을 낼 때: [whatsNewId] 를 바꾸고 [_features] 를 새로 쓴다 (지난 것은 지운다 — 이 화면은 "이번에 생긴 것"만).
//
// ┌──────── 디자인 가이드 대응표: Y2 새 기능 ──────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ Y2-1 │ _FeatureCard (큰 아이콘 · 제목)       │ 생긴 기능 하나                          │ P07           │
// │ Y2-2 │ HowToStep (아이콘 동그라미 + 한 줄)    │ 쓰는 법 단계                            │ P09           │
// │ Y2-3 │ 카드 아래 단추                       │ 그 기능으로 바로 가기 (위젯)              │ P03           │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/blob_store.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'k_settings_screen.dart' show SettingsScreen;
import 'y_widget_screen.dart';

/// 이번 새 기능 판 — 바꾸면 모두에게 다시 파란 점이 뜬다
const whatsNewId = '2026-12-23';

/// 읽었는지 (기기 파일 하나 — 밤 모드 · 언어와 같은 방식)
abstract final class WhatsNew {
  static const storeKey = 'whats-new.json';

  /// 아직 안 읽었으면 true (불러오기 전에는 false — 점이 번쩍이지 않게)
  static final ValueNotifier<bool> unseen = ValueNotifier(false);

  static Future<void> load() async {
    try {
      final raw = await BlobStore.read(storeKey);
      final seen = raw == null ? null : (jsonDecode(raw) as Map)['seen'];
      unseen.value = seen != whatsNewId;
    } catch (_) {
      unseen.value = false;
    }
  }

  static Future<void> markSeen() async {
    unseen.value = false;
    try {
      await BlobStore.write(storeKey, jsonEncode({'seen': whatsNewId}));
    } catch (_) {}
  }
}

void openWhatsNew(BuildContext context) {
  WhatsNew.markSeen().ignore();
  openPage(context, const WhatsNewScreen(), id: 'whats-new');
}

class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: BarTitle(tr('새 기능'))),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 24),
      children: [for (final f in _features(context)) _FeatureCard(f)],
    ),
  );
}

class _Feature {
  const _Feature({required this.icon, required this.color, required this.title, required this.steps, this.action});
  final Widget icon;
  final Color color;
  final String title;
  final List<(Widget, String)> steps;

  /// (단추 이름, 누르면)
  final (String, VoidCallback)? action;
}

List<_Feature> _features(BuildContext context) {
  const mz = Color(0xFFE3350D);
  const bb = Color(0xFF6C3CC4);
  const cam = Color(0xFF1C86D9);
  return [
    _Feature(
      icon: const Icon(Icons.widgets_outlined),
      color: cam,
      title: tr('홈 화면에서 바로 열어요'),
      steps: [
        (const Icon(Icons.touch_app_outlined), tr('홈 화면 빈 곳을 길게 눌러요')),
        (const Icon(Icons.widgets_outlined), tr('「위젯」 › Hobby Atlas 에서 메자스타 · 베이블레이드 X · 카메라 중 하나를 골라요')),
        (const Icon(Icons.checklist), tr('보일 기능을 골라요 — 다른 묶음 기능도 같이 넣을 수 있어요')),
        (const Icon(Icons.open_in_full), tr('모서리를 끌면 크기가 바뀌어요 (1×1 · 2×1 · 4×1 · 2×2)')),
        (const Icon(Icons.ads_click), tr('1×1 은 누르면 고른 기능들이 바로 떠요')),
      ],
      action: (tr('위젯'), () => openWidgets(context)),
    ),
    _Feature(
      icon: BeyGlyph(),
      color: bb,
      title: tr('베이블레이드 X 도 조합 · 배틀 기록 · 통계'),
      steps: [
        (const Icon(Icons.swipe_left_outlined), tr('화면 끝 손잡이를 당겨요')),
        (BeyGlyph(size: 20, color: bb), tr('조합 · 저장 · 덱 · 배틀 기록 · 통계 · 카메라가 한 줄에 있어요')),
        (const Icon(Icons.edit_note_outlined), tr('배틀 기록: 이김 · 짐 줄에서 끝난 방식을 한 번 누르면 적혀요')),
        (const Icon(Icons.insights_outlined), tr('통계: 조합마다 이긴 비율과 평균 점수를 봐요')),
      ],
    ),
    _Feature(
      icon: const Icon(Icons.photo_camera_outlined),
      color: mz,
      title: tr('블레이드를 찍으면 조합이 이어져요'),
      steps: [
        (const Icon(Icons.photo_camera_outlined), tr('베이블레이드 X 줄 › 카메라로 블레이드를 찍어요')),
        (const Icon(Icons.grid_view), tr('비슷한 블레이드 중에서 맞는 것을 골라요')),
        (const Icon(Icons.arrow_forward), tr('래칫 · 비트 고르는 칸이 차례로 열려요')),
      ],
    ),
    _Feature(
      icon: const Icon(Icons.view_sidebar_outlined),
      color: Gp.accent,
      title: tr('펼친 화면에서 탭을 왼쪽 · 오른쪽에'),
      steps: [
        (const Icon(Icons.settings_outlined), tr('서랍 › 설정 › 탭 자리')),
        (const Icon(Icons.pan_tool_outlined), tr('쓰는 손 쪽을 골라요 — 왼쪽 · 아래 · 오른쪽')),
      ],
      action: (tr('설정'), () => openPage(context, const SettingsScreen())),
    ),
  ];
}

/// Y2-1 기능 하나 — 큰 아이콘 · 제목 · 단계 · (단추)
class _FeatureCard extends StatelessWidget {
  const _FeatureCard(this.f);
  final _Feature f;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    decoration: BoxDecoration(
      color: Gp.panel,
      borderRadius: BorderRadius.circular(Gp.radius + 4),
      border: Border.all(color: Gp.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: f.color, borderRadius: BorderRadius.circular(14)),
              child: IconTheme(
                data: const IconThemeData(size: 26, color: Colors.white),
                child: f.icon is BeyGlyph ? BeyGlyph(size: 26, color: Colors.white) : f.icon,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                f.title,
                style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, height: 1.3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final (icon, text) in f.steps) HowToStep(icon, text, color: f.color),
        if (f.action case (final label, final onTap))
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onTap,
              icon: const Icon(Icons.chevron_right),
              iconAlignment: IconAlignment.end,
              label: Text(label),
            ),
          ),
      ],
    ),
  );
}
