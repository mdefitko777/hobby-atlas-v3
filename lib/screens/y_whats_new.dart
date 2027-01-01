// 화면 Y2: 새 기능 — 서랍 › 새 기능. 이번에 생긴 것과 쓰는 법을 아이콘 + 짧은 한 줄씩 (2026-12-23 주인, 2026-12-28 포켓몬 판).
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
import 'k_notify_settings.dart' show openNotifySettings;
import 'y_widget_screen.dart';

/// 이번 새 기능 판 — 바꾸면 모두에게 다시 파란 점이 뜬다
const whatsNewId = '2027-01-02';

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
      icon: const Icon(Icons.push_pin_outlined),
      color: Gp.accent,
      title: tr('이번 판에 꼭 쓸 하트 태그를 골라요'),
      steps: [
        (const Icon(Icons.favorite_border), tr('배틀 추천 › 「하트」에서 하트 태그가 한 줄로 나와요.')),
        (const Icon(Icons.push_pin_outlined), tr('태그를 누르면 이번 판 추천에 꼭 들어가고 직접 공격해요.')),
        (const Icon(Icons.add), tr('내 3장의 빈 칸을 누르면 하트 수대로 태그를 골라요.')),
      ],
    ),
    _Feature(
      icon: const Icon(Icons.catching_pokemon),
      color: mz,
      title: tr('포켓몬 1025마리를 도감에서 봐요'),
      steps: [
        (const Icon(Icons.menu_book_outlined), tr('아래 「도감」 › 「포켓몬 도감」을 눌러요.')),
        (const Icon(Icons.sports_esports_outlined), tr('게임 로고를 누르면 그 게임의 설명과 사는 곳이 나와요.')),
        (const Icon(Icons.flip), tr('뒷모습 단추를 누르면 뒤에서 본 그림이 나와요.')),
        (const Icon(Icons.volume_up_outlined), tr('스피커 단추를 누르면 울음소리가 나와요.')),
        (const Icon(Icons.handyman_outlined), tr('배틀 › 도구에서 개체값과 포획률을 계산해요.')),
      ],
    ),
    _Feature(
      icon: const Icon(Icons.style_outlined),
      color: cam,
      title: tr('한국 · 일본 · 대만 · 미국 포켓몬 카드'),
      steps: [
        (const Icon(Icons.flag_outlined), tr('아래 「도감」 › 「포켓몬 카드」에서 위쪽 국기를 눌러 나라를 골라요.')),
        (const Icon(Icons.bookmark_add_outlined), tr('카드 왼쪽 위 리본을 누르면 가진 카드로 적혀요.')),
        (const Icon(Icons.favorite_border), tr('♡ 를 누르면 좋아요에 모여요.')),
      ],
    ),
    _Feature(
      icon: const Icon(Icons.notifications_active_outlined),
      color: Gp.accent,
      title: tr('기다리던 메자스타 태그가 한국에 나오면 알려 줘요'),
      steps: [
        (const Icon(Icons.catching_pokemon), tr('포켓몬 도감 › 수집에서 대만 · 홍콩에만 있는 태그를 봐요.')),
        (const Icon(Icons.notifications_none), tr('종 단추를 누르면 그 포켓몬을 기다려요.')),
        (const Icon(Icons.phone_android), tr('한국에 나오면 앱을 열 때 알림이 와요.')),
      ],
      action: (tr('알림'), () => openNotifySettings(context)),
    ),
    _Feature(
      icon: const Icon(Icons.view_agenda_outlined),
      color: bb,
      title: tr('도감 목록을 가로 · 세로로 바꿔요'),
      steps: [
        (const Icon(Icons.vertical_split_outlined), tr('도감 · 종류 줄 오른쪽 끝의 단추를 누르면 가로 줄과 세로 줄이 바뀌어요.')),
        (const Icon(Icons.view_sidebar_outlined), tr('펼친 화면에서는 그 옆 단추로 화면 전체를 써요.')),
      ],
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
