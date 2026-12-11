import 'dart:io';
import 'dart:typed_data';

import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/photo_crop.dart';
import 'mezastar_qr.dart' show qrBoxFrom;

/// 사진을 임시 파일로 써서 기기의 바코드 읽기에 넘긴다 → 첫 QR 의 네 모서리로 틀. 못 찾거나 실패하면 null
Future<CropBox?> findQrBox(Uint8List photo) async {
  File? tmp;
  final scanner = MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);
  try {
    tmp = File('${(await getTemporaryDirectory()).path}/mz_qr_${DateTime.now().microsecondsSinceEpoch}.jpg');
    await tmp.writeAsBytes(photo, flush: true);
    final cap = await scanner.analyzeImage(tmp.path, formats: const [BarcodeFormat.qrCode]);
    final code = cap?.barcodes.where((b) => b.corners.length >= 4).firstOrNull;
    if (code == null) return null;
    final size = code.size.isEmpty ? cap!.size : code.size;
    if (size.isEmpty) return null;
    return qrBoxFrom([for (final c in code.corners) (c.dx, c.dy)], size.width, size.height);
  } on Object {
    return null;
  } finally {
    await scanner.dispose();
    try {
      if (tmp != null && tmp.existsSync()) await tmp.delete();
    } on Object {
      // 임시 파일 — 못 지워도 그만
    }
  }
}
