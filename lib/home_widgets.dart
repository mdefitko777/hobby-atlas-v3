// 홈 화면 위젯 — Flutter 쪽 (안드로이드 쪽은 android/.../HomeWidgets.kt · WidgetMenuActivity.kt · WidgetChannel.kt).
// 기능 목록 · 순서 · 색은 HomeWidgets.kt 의 WidgetTools 와 같아야 한다. 칸 나누기([widgetGrid])도 WidgetGrid 와 같은 셈.
// 2026-12-23 주인: 묶음마다 위젯 하나, 아무 크기로 끌어 쓰고, 보일 기능은 사람마다 고른다 (다른 묶음 기능도 섞어서).
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Uint8List, compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/mezastar_qr.dart';
import 'data/tag_atlas.dart' show TagCard;
import 'l10n/l10n.dart';
import 'logic/photo_crop.dart';
import 'widgets/icons.dart' show BeyGlyph;

/// 위젯 묶음 — 메자스타 · 베이블레이드 X · 카메라
enum WidgetGroup {
  mz('mz', '메자스타', Color(0xFFE3350D), Color(0xFFFF9A80)),
  bb('bb', '베이블레이드 X', Color(0xFF6C3CC4), Color(0xFFC6B0FF)),
  cam('cam', '카메라', Color(0xFF1C86D9), Color(0xFF8CCCFF));

  const WidgetGroup(this.id, this.label, this.strong, this.light);
  final String id;

  /// 번역 전 이름 (tr 로 보인다)
  final String label;

  /// 흰 바탕 위 색 (앱 · 선택 창)
  final Color strong;

  /// 어두운 유리 위 색 (위젯)
  final Color light;

  static WidgetGroup of(String? id) => values.firstWhere((g) => g.id == id, orElse: () => mz);
}

/// 위젯에 놓을 수 있는 기능 하나 — [id] 는 앱 셸 `_openTarget` 의 곳 이름
class WidgetTool {
  const WidgetTool(this.id, this.group, this.label, this.icon);
  final String id;
  final WidgetGroup group;

  /// 번역 전 이름 (tr 로 보인다)
  final String label;

  /// IconData, 또는 null = 베이 아이콘(BeyGlyph)
  final IconData? icon;

  Widget glyph({double size = 24, Color? color}) {
    final c = color ?? group.strong;
    return icon == null ? BeyGlyph(size: size, color: c) : Icon(icon, size: size, color: c);
  }
}

const widgetTools = <WidgetTool>[
  WidgetTool('mz-battle', WidgetGroup.mz, '배틀 추천', Icons.bolt_outlined),
  WidgetTool('mz-camera', WidgetGroup.mz, '카메라', Icons.photo_camera_outlined),
  WidgetTool('mz-rank', WidgetGroup.mz, '순위', Icons.leaderboard_outlined),
  WidgetTool('mz-log', WidgetGroup.mz, '배틀 기록', Icons.edit_note_outlined),
  WidgetTool('mz-stats', WidgetGroup.mz, '통계', Icons.insights_outlined),
  WidgetTool('mz-qr', WidgetGroup.mz, 'QR', Icons.qr_code_2_outlined),
  WidgetTool('bb-combo', WidgetGroup.bb, '조합', null),
  WidgetTool('bb-saved', WidgetGroup.bb, '저장', Icons.bookmark_border),
  WidgetTool('bb-deck', WidgetGroup.bb, '덱', Icons.view_week_outlined),
  WidgetTool('bb-log', WidgetGroup.bb, '배틀 기록', Icons.edit_note_outlined),
  WidgetTool('bb-stats', WidgetGroup.bb, '통계', Icons.insights_outlined),
  WidgetTool('bb-camera', WidgetGroup.bb, '카메라', Icons.photo_camera_outlined),
  WidgetTool('cam-camera', WidgetGroup.cam, '카메라', Icons.photo_camera_outlined),
  WidgetTool('cam-barcode', WidgetGroup.cam, '바코드', Icons.qr_code_scanner),
  WidgetTool('cam-album', WidgetGroup.cam, '앨범', Icons.photo_library_outlined),
  WidgetTool('search', WidgetGroup.cam, '검색', Icons.search),
];

final Map<String, WidgetTool> widgetToolById = {for (final t in widgetTools) t.id: t};

/// 묶음의 기본 = 그 묶음 전부 (도구 줄과 같은 순서)
List<String> widgetDefaults(WidgetGroup g) => [
  for (final t in widgetTools)
    if (t.group == g) t.id,
];

/// 1×1 아이콘 (선택 창을 여는 것)
Widget widgetGroupGlyph(WidgetGroup g, {double size = 24, Color? color}) {
  final c = color ?? g.strong;
  return switch (g) {
    WidgetGroup.mz => Icon(Icons.style_outlined, size: size, color: c),
    WidgetGroup.bb => BeyGlyph(size: size, color: c),
    WidgetGroup.cam => Icon(Icons.photo_camera_outlined, size: size, color: c),
  };
}

/// n 개를 w × h 판에 놓을 (줄, 칸) — 아이콘이 가장 커지는 쪽, 같으면 줄이 적은 쪽 (HomeWidgets.kt WidgetGrid 와 같다)
(int, int) widgetGrid(int n, double w, double h) {
  if (n <= 1) return (1, 1);
  var best = (1, n);
  var bestSize = -1.0;
  for (var rows = 1; rows <= n; rows++) {
    final cols = (n + rows - 1) ~/ rows;
    if ((rows - 1) * cols >= n) continue; // 빈 줄이 생기는 나눔
    final size = math.min(w / cols, h / rows);
    if (size > bestSize + 0.5) {
      bestSize = size;
      best = (rows, cols);
    }
  }
  return best;
}

/// 홈 화면에 놓인 위젯 하나
class PlacedWidget {
  const PlacedWidget(this.id, this.group, this.tools);
  final int id;
  final WidgetGroup group;
  final List<String> tools;

  static PlacedWidget? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! int) return null;
    final tools = [
      for (final t in (raw['tools'] as List?) ?? const [])
        if (widgetToolById.containsKey(t)) t as String,
    ];
    final group = WidgetGroup.of(raw['group'] as String?);
    return PlacedWidget(id, group, tools.isEmpty ? widgetDefaults(group) : tools);
  }
}

/// "hobbyatlas/widgets" 통로 (WidgetChannel.kt). 안드로이드가 아니거나 테스트면 조용히 빈 값
abstract final class HomeWidgets {
  static const _ch = MethodChannel('hobbyatlas/widgets');

  static Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// 위젯 설정 화면으로 켜졌으면 그 위젯
  static Future<PlacedWidget?> configTarget() async => PlacedWidget.fromMap(await _call<Object>('configId'));

  static Future<List<PlacedWidget>> placed() async => [
    for (final raw in (await _call<List<Object?>>('list')) ?? const <Object?>[]) ?PlacedWidget.fromMap(raw),
  ];

  static Future<bool> save(int id, List<String> tools) async =>
      await _call<bool>('set', {'id': id, 'tools': tools}) ?? false;

  static Future<bool> canPin() async => await _call<bool>('canPin') ?? false;

  /// 홈 화면에 바로 놓기 — 런처가 "홈 화면에 추가" 창을 띄운다
  static Future<bool> pin(WidgetGroup g) async => await _call<bool>('pin', {'group': g.id}) ?? false;

  static Future<void> done() => _call<void>('done');

  /// 선택 창 · 읽어 주기 이름을 앱 언어로 (앱을 켤 때 · 언어를 바꿀 때)
  static Future<void> pushLabels() => _call<void>('labels', {for (final t in widgetTools) t.id: tr(t.label)});

  /// 앱을 끄지 않고 뒤로 (태그스타 화면에서 뒤로 → 바탕 화면, 앱 안의 화면은 그대로)
  static Future<void> toBack() => _call<void>('toBack');

  static MzQrEntry? _sentQr;
  static bool _sentOnce = false;

  /// 위젯의 QR 창(QrPopupActivity — 앱을 켜지 않고 뜬다)에 보일 내 트레이너 ID QR 을 PNG 로 (없으면 지운다).
  /// 앱을 켤 때 · QR 지갑에서 넣기 · 바꾸기 · 지우기 때마다 (같은 것이면 다시 보내지 않는다)
  static Future<void> pushQr() async {
    final store = MzQrStore.instance;
    await store.load();
    final e = store[mzAccountQr];
    if (_sentOnce && identical(e, _sentQr)) return;
    _sentOnce = true;
    _sentQr = e;
    final png = e == null ? null : await compute(_qrPng, (e.bytes, e.box));
    await _call<void>('qrImage', png);
  }

  static Uint8List? _qrPng((Uint8List, CropBox) job) => cropToPng(job.$1, job.$2);

  static String? _ticketsSent;

  /// 위젯 QR 창에 지금 서포트 티켓들: 티켓마다 QR 만 자른 PNG (창에서 이름 옆 ▾ 로 고른다).
  /// 내가 찍어 넣은 티켓 사진이 있으면 그것, 아니면 공식 그림에서 QR 을 찾아 (못 찾으면 그림 전체).
  /// 앱을 켤 때 · QR 지갑에서 바꿀 때 (티켓 · 사진이 같으면 다시 보내지 않는다)
  static Future<void> pushTickets(
    List<TagCard> supports, {
    required Future<Uint8List?> Function(String url) bytesOf,
    required Future<CropBox?> Function(Uint8List photo) findQr,
  }) async {
    final store = MzQrStore.instance;
    await store.load();
    final sig = [for (final s in supports) '${s.id}:${identityHashCode(store[s.id])}'].join('|');
    if (sig == _ticketsSent) return;
    final out = <Map<String, Object?>>[];
    for (final s in supports) {
      final own = store[s.id];
      Uint8List? qr;
      if (own != null) {
        qr = await compute(_qrPng, (own.bytes, own.box));
      } else if (await bytesOf(s.image) case final official?) {
        final box = await findQr(official) ?? fullCrop;
        qr = await compute(_qrPng, (official, box));
      }
      if (qr == null) continue;
      out.add({'id': s.id, 'name': s.name, 'qr': qr});
    }
    await _call<void>('qrTickets', {'account': tr('내 트레이너 ID'), 'tickets': out});
    if (out.length == supports.length) _ticketsSent = sig; // 그림을 못 받은 티켓이 있으면 다음에 다시
  }
}
