// 화면 R-TS: 태그스타 화면 — 홈 화면 위젯의 메자스타 기능(배틀 추천 · 카메라 · 순위 · 배틀 기록 · 통계)이 여는 전용 화면.
// 2026-12-26 주인: 기계 앞에서 QR 과 배틀 추천을 같이 쓴다. 위젯을 누르면 앱 전체가 아니라 태그스타 기능만,
// 앱 아래 탭 줄 없이. 뒤로 가면 바탕 화면으로 (앱 안에 열어 둔 화면은 닫지 않는다 — 전에는 위젯이 앱 화면을 다 닫았다).
// 넓은 화면(Fold 펼침, 700dp 이상)은 왼쪽 기능 · 오른쪽 QR 칸을 같이, 좁으면 아래 줄의 QR 이 위에 덮인다.
// 위젯의 QR 단추는 앱을 켜지 않고 바탕 화면 위에 뜬다 (android QrPopupActivity) — 내 트레이너 ID 가 아직 없을 때만 여기로.
//
// ┌──────── 디자인 가이드 대응표: R-TS 태그스타 화면 ─────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                    │ 비즈니스 명칭(한글)                            │ 원칙(P번호) │
// │ TS-1  │ IndexedStack (기능 화면)           │ 배틀 추천 · 순위 · 배틀 기록 · 통계 (바꿔도 하던 것 그대로)   │ P07         │
// │ TS-2  │ NavigationBar                    │ 아래 줄: 기능 넷 (+ 좁은 화면은 QR)                  │ P06         │
// │ TS-3  │ QrPane (오른쪽 칸 · 좁으면 덮기)    │ QR 칸: 내 트레이너 ID 크게, 아래 그림 줄로 서포트 티켓      │ P02 · P08   │
// │ TS-4  │ PopScope → HomeWidgets.toBack    │ 뒤로: 바탕 화면 (앱은 끄지 않는다)                    │ P01         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/material.dart';

import '../data/mezastar_qr.dart';
import '../data/tag_atlas.dart';
import '../home_widgets.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_screen.dart' show BattleScreen;
import 'r_heart_screen.dart' show HeartScreen;
import 'r_mezastar_tools.dart' show CroppedImage, MzData, loadMzData;
import 'r_play_log_screen.dart' show PlayLogScreen;
import 'r_play_stats_screen.dart' show PlayStatsScreen;
import 'r_qr_wallet.dart' show QrFullScreen, TicketFullScreen;
import 'r_rank_screen.dart' show RankScreen;

/// 태그스타 화면의 기능 (아래 줄 순서)
enum TagstarTool {
  battle(Icons.bolt_outlined, '배틀 추천'),
  rank(Icons.leaderboard_outlined, '순위'),
  log(Icons.edit_note_outlined, '배틀 기록'),
  stats(Icons.insights_outlined, '통계'),
  hearts(Icons.favorite_border, '하트');

  const TagstarTool(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// 위젯 기능 id (`hobbyatlas://open/<id>`) → 태그스타 화면에서 열 것. 메자스타 기능이 아니면 null
({TagstarTool tool, bool photo, bool qr})? tagstarTarget(String target) => switch (target) {
  'mz' || 'mz-battle' => (tool: TagstarTool.battle, photo: false, qr: false),
  'mz-camera' => (tool: TagstarTool.battle, photo: true, qr: false),
  'mz-rank' => (tool: TagstarTool.rank, photo: false, qr: false),
  'mz-log' => (tool: TagstarTool.log, photo: false, qr: false),
  'mz-stats' => (tool: TagstarTool.stats, photo: false, qr: false),
  'mz-qr' => (tool: TagstarTool.battle, photo: false, qr: true),
  _ => null,
};

class TagstarScreen extends StatefulWidget {
  const TagstarScreen({super.key, this.tool = TagstarTool.battle, this.photo = false, this.qr = false});
  final TagstarTool tool;

  /// 열리자마자 화면 찍어 상대 채우기 (위젯의 카메라)
  final bool photo;

  /// 좁은 화면에서 열리자마자 QR 덮기 (넓은 화면은 QR 칸이 늘 있다)
  final bool qr;

  static _TagstarScreenState? _open;

  /// 위젯에서 열기: 이미 떠 있으면 그 화면에서 기능만 바꾸고, 없으면 지금 화면 위에 쌓는다 (앱 화면은 닫지 않는다).
  /// 메자스타 기능이 아니면 false
  static bool show(BuildContext context, String target) {
    final t = tagstarTarget(target);
    if (t == null) return false;
    final open = _open;
    if (open != null && open.mounted) {
      open.go(t.tool, photo: t.photo, qr: t.qr);
    } else {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => TagstarScreen(tool: t.tool, photo: t.photo, qr: t.qr),
        ),
      );
    }
    return true;
  }

  @override
  State<TagstarScreen> createState() => _TagstarScreenState();
}

class _TagstarScreenState extends State<TagstarScreen> {
  late TagstarTool _tool = widget.tool;
  late final Set<TagstarTool> _built = {widget.tool};
  late bool _photo = widget.photo;

  /// 카메라로 다시 열 때 배틀 추천을 새로 (startWithPhoto 는 처음 한 번만 본다)
  int _battleGen = 0;
  bool _wide = false;

  @override
  void initState() {
    super.initState();
    TagstarScreen._open = this;
    if (widget.qr) WidgetsBinding.instance.addPostFrameCallback((_) => _qrIfNarrow());
  }

  @override
  void dispose() {
    if (TagstarScreen._open == this) TagstarScreen._open = null;
    super.dispose();
  }

  /// 위젯을 또 눌렀을 때: 위에 쌓인 화면(상세 등)을 걷고 그 기능으로
  void go(TagstarTool tool, {bool photo = false, bool qr = false}) {
    final route = ModalRoute.of(context);
    if (route != null) Navigator.of(context, rootNavigator: true).popUntil((r) => r == route);
    setState(() {
      _tool = tool; // STATE: 위젯에서 고른 기능
      _built.add(tool);
      if (photo) {
        _photo = true;
        _battleGen++;
      }
    });
    if (qr) _qrIfNarrow();
  }

  void _qrIfNarrow() {
    if (!mounted || _wide) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const QrPane(embedded: false)));
  }

  /// 뒤로: 이 화면을 닫고 앱은 끄지 않은 채 바탕 화면으로
  void _leave() {
    Navigator.of(context).pop();
    HomeWidgets.toBack().ignore();
  }

  Widget _page(TagstarTool t) => switch (t) {
    TagstarTool.battle => BattleScreen(key: ValueKey('ts-battle-$_battleGen'), startWithPhoto: _photo),
    TagstarTool.rank => const RankScreen(),
    TagstarTool.log => const PlayLogScreen(),
    TagstarTool.stats => const PlayStatsScreen(),
    TagstarTool.hearts => const HeartScreen(),
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      key: const ValueKey('tagstar-screen'),
      body: LayoutBuilder(
        builder: (context, c) {
          _wide = c.maxWidth >= twoPaneBreakpoint;
          const tools = TagstarTool.values;
          final left = Column(
            children: [
              Expanded(
                // Builder: 넓을 때 왼쪽 칸 너비로 고친 MediaQuery 를 읽는다 (바깥 context 는 화면 전체 너비)
                child: Builder(
                  builder: (context) => MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: IndexedStack(
                      index: tools.indexOf(_tool),
                      children: [for (final t in tools) _built.contains(t) ? _page(t) : const SizedBox.shrink()],
                    ),
                  ),
                ),
              ),
              NavigationBar(
                key: const ValueKey('tagstar-bar'),
                selectedIndex: tools.indexOf(_tool),
                onDestinationSelected: (i) {
                  if (i >= tools.length) return _qrIfNarrow();
                  setState(() {
                    _tool = tools[i]; // STATE: 아래 줄에서 고른 기능
                    _built.add(_tool);
                  });
                },
                destinations: [
                  for (final t in tools)
                    NavigationDestination(key: ValueKey('tagstar-${t.name}'), icon: Icon(t.icon), label: tr(t.label)),
                  if (!_wide)
                    NavigationDestination(
                      key: const ValueKey('tagstar-qr'),
                      icon: const Icon(Icons.qr_code_2_outlined),
                      label: tr('QR'),
                    ),
                ],
              ),
            ],
          );
          if (!_wide) return left;
          // Fold 를 펼치면 접힘선에서 나눈다 (왼쪽 화면 = 기능, 오른쪽 화면 = QR)
          final mq = MediaQuery.of(context);
          final fold = mq.displayFeatures
              .where((f) => f.type != DisplayFeatureType.cutout && f.bounds.height > c.maxHeight / 2)
              .firstOrNull;
          final leftW = fold != null && fold.bounds.left > 200
              ? fold.bounds.left
              : c.maxWidth - (c.maxWidth * 0.42).clamp(300.0, 460.0) - 1;
          final gap = fold != null ? fold.bounds.width : 1.0;
          // 각 칸 안의 화면이 자기 칸 너비를 화면 너비로 알게 — 배틀 추천이 왼쪽 칸 안에서 또 둘로 나뉘지 않게
          MediaQuery sized(double w, Widget child) => MediaQuery(
            data: mq.copyWith(size: Size(w, mq.size.height)),
            child: child,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftW, child: sized(leftW, left)),
              if (fold != null) SizedBox(width: gap) else VerticalDivider(width: 1, thickness: 1, color: Gp.line),
              Expanded(child: sized(c.maxWidth - leftW - gap, const QrPane())),
            ],
          );
        },
      ),
    ),
  );
}

/// TS-3 QR 칸 — 내 트레이너 ID 를 크게 (기본), 아래 그림 줄에서 서포트 티켓으로 바꾼다.
/// [embedded] = 태그스타 화면 오른쪽 칸 (뒤로 단추 없음). false = 좁은 화면에서 위에 덮은 것 (✕ 로 닫기)
class QrPane extends StatefulWidget {
  const QrPane({super.key, this.embedded = true});
  final bool embedded;

  @override
  State<QrPane> createState() => _QrPaneState();
}

class _QrPaneState extends State<QrPane> {
  late final Future<MzData> _data = loadMzData();
  String _pick = mzAccountQr;

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MzQrStore.instance,
    builder: (context, _) => FutureBuilder<MzData>(
      future: _data,
      builder: (context, snap) {
        final supports = snap.data?.supports ?? const <TagCard>[];
        final ticket = supports.where((s) => s.id == _pick).firstOrNull;
        final qr = MzQrStore.instance;
        final Widget big;
        if (ticket == null) {
          big = QrFullScreen(qrKey: mzAccountQr, label: tr('내 트레이너 ID'), embedded: widget.embedded);
        } else if (qr.has(ticket.id)) {
          big = QrFullScreen(qrKey: ticket.id, label: ticket.name, embedded: widget.embedded);
        } else {
          big = TicketFullScreen(card: ticket, embedded: widget.embedded);
        }
        // 덮을 때는 위에 Scaffold 가 없어서 Material 로 (아래 그림 줄의 눌림 물결)
        return Material(
          color: Colors.white,
          child: Column(
            children: [
              Expanded(
                child: KeyedSubtree(key: ValueKey('qr-pane-$_pick'), child: big),
              ),
              if (supports.isNotEmpty)
                SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 76,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      children: [
                        _Choice(
                          key: const ValueKey('qr-pick-account'),
                          picked: ticket == null,
                          label: tr('내 트레이너 ID'),
                          onTap: () => setState(() => _pick = mzAccountQr), // STATE: 트레이너 ID
                          child: switch (qr[mzAccountQr]) {
                            final e? => CroppedImage(e.bytes, e.box),
                            null => const Icon(Icons.qr_code_2, color: Colors.black54),
                          },
                        ),
                        for (final s in supports)
                          _Choice(
                            key: ValueKey('qr-pick-${s.id}'),
                            picked: ticket?.id == s.id,
                            label: s.name,
                            onTap: () => setState(() => _pick = s.id), // STATE: 서포트 티켓
                            child: AppImage(s.image, fit: BoxFit.contain),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

/// QR 칸 아래 그림 줄의 칸 하나 (글자 없이 그림, 고른 칸은 테두리)
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.picked, required this.label, required this.onTap, required this.child});
  final bool picked;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      label: label,
      selected: picked,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: onTap,
        child: Container(
          width: 62,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Gp.radius),
            border: Border.all(color: picked ? Gp.accent : Colors.black12, width: picked ? 2 : 1),
          ),
          child: child,
        ),
      ),
    ),
  );
}
