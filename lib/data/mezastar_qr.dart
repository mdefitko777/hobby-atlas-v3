// 메자스타 QR 지갑 — 내 트레이너 ID QR · 서포트 포켓몬 티켓 QR 을 사진으로 넣어 두고 기계 앞에서 크게 보여 준다.
// 이 기기에만 (계정에 맞추지 않음 — 트레이너 ID 는 내 계정을 여는 열쇠). 사진은 줄인 JPEG 그대로 + 고른 틀(CropBox).
// 저장: BlobStore 'mezastar_qr.json' {키: {img: base64, box: [l, t, r, b]}} — 키 = 'account' · 서포트 티켓 id.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../json_util.dart';
import '../logic/photo_crop.dart';
import 'blob_store.dart';

/// 내 트레이너 ID 칸의 키
const mzAccountQr = 'account';

class MzQrEntry {
  const MzQrEntry(this.bytes, this.box);
  final Uint8List bytes;
  final CropBox box;
}

class MzQrStore extends ChangeNotifier {
  MzQrStore._();
  static final instance = MzQrStore._();

  static const _file = 'mezastar_qr.json';
  final Map<String, MzQrEntry> _items = {};
  bool _loaded = false;
  Future<void>? _loading;

  bool get loaded => _loaded;
  MzQrEntry? operator [](String key) => _items[key];
  bool has(String key) => _items.containsKey(key);

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await BlobStore.read(_file);
    if (raw != null) {
      try {
        for (final e in jMap(jsonDecode(raw)).entries) {
          final m = jMap(e.value);
          final b = [for (final v in jList(m['box'])) v is num ? v.toDouble() : 0.0];
          final img = jStr(m['img']);
          if (img.isEmpty) continue;
          _items[e.key] = MzQrEntry(
            base64Decode(img),
            b.length == 4 ? usableBox((left: b[0], top: b[1], right: b[2], bottom: b[3])) : fullCrop,
          );
        }
      } on FormatException {
        // 깨진 파일 — 비운 채로
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> put(String key, Uint8List bytes, CropBox box) async {
    _items[key] = MzQrEntry(bytes, usableBox(box));
    notifyListeners();
    await _save();
  }

  Future<void> remove(String key) async {
    if (_items.remove(key) == null) return;
    notifyListeners();
    await _save();
  }

  Future<void> _save() => BlobStore.write(
    _file,
    jsonEncode({
      for (final e in _items.entries)
        e.key: {
          'img': base64Encode(e.value.bytes),
          'box': [e.value.box.left, e.value.box.top, e.value.box.right, e.value.box.bottom],
        },
    }),
  );

  /// 테스트: 비우기
  @visibleForTesting
  void debugReset() {
    _items.clear();
    _loaded = false;
    _loading = null;
  }
}

/// QR 이 든 사진에서 QR 둘레 틀 찾기 (못 찾으면 null) — 진짜는 기기의 바코드 읽기, 테스트는 바꿔 끼운다
typedef QrFinder = Future<CropBox?> Function(Uint8List photo);

/// QR 네 모서리(사진 픽셀) → 둘레에 여백을 둔 틀 (사진 밖으로 나가지 않음)
CropBox qrBoxFrom(List<(double, double)> corners, double width, double height, {double margin = 0.12}) {
  if (corners.isEmpty || width <= 0 || height <= 0) return fullCrop;
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final (x, y) in corners) {
    if (x < l) l = x;
    if (x > r) r = x;
    if (y < t) t = y;
    if (y > b) b = y;
  }
  final side = (r - l) > (b - t) ? (r - l) : (b - t);
  final pad = side * margin;
  return usableBox((
    left: ((l - pad) / width).clamp(0.0, 1.0),
    top: ((t - pad) / height).clamp(0.0, 1.0),
    right: ((r + pad) / width).clamp(0.0, 1.0),
    bottom: ((b + pad) / height).clamp(0.0, 1.0),
  ));
}

/// 너무 작거나 뒤집힌 틀(옛 버전이 저장한 0 크기 틀 포함)은 사진 전체로 — 빈 칸이 보이지 않게
CropBox usableBox(CropBox b) => (b.right - b.left) < 0.02 || (b.bottom - b.top) < 0.02 ? fullCrop : b;
