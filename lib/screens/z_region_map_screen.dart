// 화면 Z: 포켓몬 지도 — 지역 3D 지도(관동부터). 지도는 웹 페이지(three.js)라 웹뷰로 열고, 위 띠 · 뒤로 · 소리는 지도 페이지가 그린다.
// 지도 묶음은 처음 열 때 기기에 받아 두고 다음부터는 바뀐 파일만 받는다 (lib/data/region_map.dart).
//
// ┌──────── 디자인 가이드 대응표: Z 포켓몬 지도 ───────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ Z-1  │ _Fetching (지도 아이콘 + 진행 막대)   │ 지도 받는 중 (처음 · 바뀐 파일만)        │ P09           │
// │ Z-2  │ WebViewWidget (전체 화면)            │ 3D 지도 (장소 · 포켓몬 · 안쪽 장소)      │ P02 · P10     │
// │ Z-3  │ ErrorView                          │ 지도를 받지 못했을 때 (다시 시도)        │ P09           │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 서랍 › 포켓몬 지도에서 쌓기(push). 휴대폰 뒤로 = 안쪽 장소면 지도로, 지도면 닫기. 지도 위 ← 도 닫기 (JavaScriptChannel HA).
import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart' show EagerGestureRecognizer, OneSequenceGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart' show AndroidWebViewController;

import '../data/region_map.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'j_announcement_screen.dart' show articleViewSupported;

/// [version] 지도 게임(red · yellow · gold · firered · heartgold · lets-go-pikachu), [mon] 도감 번호 → 그 포켓몬이 나오는 곳 표시
void openRegionMap(BuildContext context, {String region = 'kanto', String? version, int? mon}) => openPage(
  context,
  RegionMapScreen(region: region, version: version, mon: mon),
  id: 'region-map-$region-${version ?? ''}-${mon ?? ''}',
);

class RegionMapScreen extends StatefulWidget {
  const RegionMapScreen({super.key, required this.region, this.version, this.mon});
  final String region;
  final String? version;
  final int? mon;

  @override
  State<RegionMapScreen> createState() => _RegionMapScreenState();
}

class _RegionMapScreenState extends State<RegionMapScreen> {
  WebViewController? _web;
  MapProgress? _progress;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false; // STATE: 다시 시도 → 받는 중
      _progress = null;
    });
    try {
      final uri = await prepareRegionMap(
        widget.region,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p); // STATE: 받는 양 → Z-1 막대
        },
      );
      if (!mounted) return;
      final web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted) // 지도는 three.js 로 그린다
        ..setBackgroundColor(const Color(0xFFB9E2FA)) // 지도 하늘색 — 읽는 동안 흰 번쩍임 없이
        ..addJavaScriptChannel(
          'HA',
          onMessageReceived: (m) {
            if (m.message == 'close' && mounted) Navigator.of(context).maybePop();
          },
        );
      // 포켓몬을 누르면 울음소리 — 누를 때마다 손가락 없이 소리가 나야 해서
      if (web.platform case final AndroidWebViewController android) android.setMediaPlaybackRequiresUserGesture(false);
      await web.loadRequest(
        uri.replace(
          queryParameters: {...uri.queryParameters, 'v': ?widget.version, if (widget.mon case final m?) 'mon': '$m'},
        ),
      );
      setState(() => _web = web); // STATE: 다 받음 → Z-2
    } on Object {
      if (mounted) setState(() => _failed = true); // STATE: 실패 → Z-3
    }
  }

  /// 휴대폰 뒤로: 안쪽 장소면 지도로 나오고, 지도면 닫는다
  Future<void> _back() async {
    final web = _web;
    if (web != null) {
      try {
        final r = await web.runJavaScriptReturningResult('window.__back ? window.__back() : "out"');
        if ('$r'.contains('in')) return;
      } on Object {
        // 페이지가 아직 없으면 그냥 닫는다
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final web = _web;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFB9E2FA),
        body: web != null
            ? SafeArea(
                bottom: false,
                child: WebViewWidget(
                  // Z-2 손가락은 전부 지도가 받는다 (돌리기 · 두 손가락 확대가 끊기지 않게)
                  controller: web,
                  gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
                ),
              )
            : _failed || !articleViewSupported
            ? SafeArea(
                child: ErrorView(
                  // Z-3 P09
                  title: tr('지도를 받지 못했어요'),
                  message: tr('인터넷에 연결된 뒤 다시 시도해 주세요.'),
                  onRetry: _load,
                ),
              )
            : _Fetching(progress: _progress),
      ),
    );
  }
}

/// Z-1 지도 아이콘 + 진행 막대 (+ 받은 양 / 전체 MB — 처음엔 100 MB 남짓이라 보이게 둔다)
class _Fetching extends StatelessWidget {
  const _Fetching({required this.progress});
  final MapProgress? progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    String mb(int b) => (b / 1e6).toStringAsFixed(0);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.map_outlined, size: Gp.iXL, color: Gp.accent),
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: p == null || p.totalBytes == 0 ? null : p.fraction, minHeight: 6),
            ),
          ),
          if (p != null && p.totalBytes > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${mb(p.bytes)} / ${mb(p.totalBytes)} MB',
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ],
        ],
      ),
    );
  }
}
