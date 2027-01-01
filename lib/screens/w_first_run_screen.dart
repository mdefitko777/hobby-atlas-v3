// 화면 V: 처음 데이터 받기 — 처음 설치해 기기에 상품 데이터가 없을 때만 (main.dart 의 FirstRunGate).
// 두 번째부터는 기기 캐시로 바로 열고 뒤에서 새 데이터를 받는다 (lib/data/catalog.dart).
//
// ┌──────── 디자인 가이드 대응표: V 처음 데이터 받기 ──────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                  │ 비즈니스 명칭(한글)                      │ 원칙(P번호)   │
// │ W-0  │ ChannelPickScreen               │ 처음 채널 고르기 (건담 · 베이 · 포켓몬 체크) │ P04 · P06     │
// │ W-1  │ Image.asset(app_icon)           │ 앱 아이콘                                │ P04           │
// │ W-2  │ Text + AccentBar                │ 데이터 받는 중 · 받은 파일 n/m · MB       │ P01           │
// │ W-3  │ ErrorView                       │ 받지 못함 · 다시 시도                     │ P09 · P10     │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 다 받으면 앱 셸로 바뀐다 (쌓지 않음 — 뒤로 가기로 돌아오지 않는다)
import 'package:flutter/material.dart';

import '../channels.dart';
import '../data/catalog.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'c_channel_screen.dart' show ChannelPickGrid;

/// 처음 받는 동안은 [FirstRunScreen], 아니면 [builder] (앱 셸).
/// [onChannels] 가 있으면 처음 설치 때 먼저 채널 고르기([ChannelPickScreen], 받기는 뒤에서 계속) — 2026-12-23 주인
class FirstRunGate extends StatefulWidget {
  const FirstRunGate({
    super.key,
    required this.catalog,
    required this.builder,
    this.onChannels,
    this.initialChannels = defaultMyChannels,
  });
  final Catalog catalog;
  final WidgetBuilder builder;

  /// 「시작」을 누르면 고른 채널 (채널 목록 순서) — 내 채널로 저장한다. null = 고르기 화면 없이
  final ValueChanged<List<String>>? onChannels;

  /// 처음에 체크된 채널 (건담 · 베이블레이드 X · 포켓몬)
  final List<String> initialChannels;

  @override
  State<FirstRunGate> createState() => _FirstRunGateState();
}

class _FirstRunGateState extends State<FirstRunGate> {
  /// 처음 받기가 시작되면 한 번만 켜진다 → 「시작」을 누르면 꺼진다
  bool _asked = false;
  bool _picking = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.catalog,
    builder: (context, _) {
      final c = widget.catalog;
      if (c.firstDownload && !_asked && widget.onChannels != null) {
        _asked = true;
        _picking = true; // STATE: 처음 설치 → 채널 고르기
      }
      if (_picking) {
        return ChannelPickScreen(
          catalog: c,
          initial: widget.initialChannels,
          onStart: (ids) {
            widget.onChannels!(ids);
            setState(() => _picking = false); // STATE: 시작 → 아직 받는 중이면 받기 화면, 다 받았으면 셸
          },
        );
      }
      return c.firstDownload ? FirstRunScreen(catalog: c) : widget.builder(context);
    },
  );
}

/// W-0 처음 채널 고르기 — 채널 관리와 같은 칸 격자, 위에 받기 진행 막대, 아래 「시작」
class ChannelPickScreen extends StatefulWidget {
  const ChannelPickScreen({super.key, required this.catalog, required this.initial, required this.onStart});
  final Catalog catalog;
  final List<String> initial;
  final ValueChanged<List<String>> onStart;

  @override
  State<ChannelPickScreen> createState() => _ChannelPickScreenState();
}

class _ChannelPickScreenState extends State<ChannelPickScreen> {
  late final Set<String> _picked = {...widget.initial};

  @override
  void initState() {
    super.initState();
    // 닌텐도 · 이펙트는 앱 안 그림이 없어 공식 그림이 오기 전엔 첫 글자만 보였다 → 그림 파일부터 받고 다시 그린다
    widget.catalog.loadChannelCovers().then((_) {
      if (mounted) setState(() {});
    }, onError: (Object _) {});
  }

  void _toggle(String id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  @override
  Widget build(BuildContext context) {
    final c = widget.catalog;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: BarTitle(tr('채널')),
        // 고르는 동안에도 상품 데이터는 뒤에서 받는다
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => AccentBar(
              key: const Key('first-run-progress'),
              value: c.filesTotal == 0 ? 0 : c.filesDone / c.filesTotal,
              height: 3,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [ChannelPickGrid(picked: _picked, onToggle: _toggle)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  key: const Key('first-run-start'),
                  onPressed: () => widget.onStart([
                    for (final ch in allChannels)
                      if (_picked.contains(ch.id)) ch.id,
                  ]),
                  child: Text(tr('시작')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FirstRunScreen extends StatelessWidget {
  const FirstRunScreen({super.key, required this.catalog});
  final Catalog catalog;

  /// 앱 아이콘 크기 (상세 빈 칸 그림과 같은 72)
  static const iconSize = 72.0;

  @override
  Widget build(BuildContext context) {
    final c = catalog;
    final failed = c.phase == CatalogPhase.error;
    final mb = (c.bytesReceived / (1024 * 1024)).toStringAsFixed(1);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter * 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // W-1
                ClipRRect(
                  borderRadius: BorderRadius.circular(Gp.rLarge),
                  child: Image.asset('assets/app_icon.png', width: iconSize, height: iconSize),
                ),
                const SizedBox(height: 20),
                if (failed)
                  // W-3
                  ErrorView(title: tr('데이터를 받지 못했어요'), message: c.error, onRetry: c.retry)
                else ...[
                  // V-2
                  Text(
                    tr('데이터 다운로드 중'),
                    style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 220,
                    child: AccentBar(value: c.filesTotal == 0 ? 0 : c.filesDone / c.filesTotal, height: 6),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${c.filesDone} / ${c.filesTotal} · $mb MB',
                    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                  ),
                  if (c.progress.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      c.progress,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: Gp.t12, color: Gp.faint),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
