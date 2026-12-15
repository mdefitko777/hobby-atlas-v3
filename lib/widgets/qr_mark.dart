// QR 그림 — 공유 카드 아래 (상품 링크). 인코더는 lib/vendor/qr (package:qr 4.0.1 소스, BSD-3-Clause)
import 'package:flutter/material.dart';

import '../vendor/qr/qr.dart';

/// [data] 의 QR — 늘 흰 바탕에 검은 칸 (밤 모드에서도: 카메라가 읽을 수 있게). 너무 길면 빈 칸
class QrMark extends StatelessWidget {
  const QrMark(this.data, {super.key, this.size = 72});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final QrImage img;
    try {
      img = QrImage(QrCode(payload: QrPayload.fromString(data)));
    } on Object {
      return SizedBox.square(dimension: size);
    }
    return Semantics(
      image: true,
      label: 'QR',
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        padding: EdgeInsets.all(size * 0.1), // 둘레 빈 칸 — 밤 모드 카드에서도 카메라가 QR 테두리를 찾게
        child: CustomPaint(painter: _QrPainter(img)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.img);
  final QrImage img;

  @override
  void paint(Canvas canvas, Size size) {
    final n = img.moduleCount;
    final cell = size.width / n;
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        // 칸 사이 머리카락 틈이 안 보이게 조금 겹친다
        if (img.isDark(r, c)) canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.img != img;
}
