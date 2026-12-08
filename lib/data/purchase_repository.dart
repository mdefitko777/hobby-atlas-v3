// json-server 의 /purchases 읽기 · 쓰기 (GET · POST · PATCH · DELETE). 받기 · 보내기만 하고, 무엇을 보낼지는
// lib/logic/purchase_merge.dart, 언제 보낼지는 lib/sync/purchase_server_sync.dart 가 정한다.
// 서버 실행법은 server/README.md. 상품 이름 · 사진 · 정가는 보내지 않는다 — kitId 로 Gunpula 데이터에서 찾는다.
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 서버의 구매함 한 줄. 필드 이름은 json-server 쪽(camelCase), 앱 안 기록(UserStore)은 purchase_price 처럼 밑줄
class PurchaseRecord {
  const PurchaseRecord({
    this.id,
    required this.kitId,
    this.status = 'owned',
    this.quantity = 1,
    this.purchasePrice,
    this.storage,
    this.note,
    this.boughtAt,
    required this.updatedAt,
  });

  /// json-server 가 붙인 id (POST 전에는 null). 옛 json-server(0.17)는 숫자라 글자로 바꿔 둔다
  final String? id;
  final String kitId;
  final String status;
  final int quantity;
  final int? purchasePrice;
  final String? storage;
  final String? note;

  /// 산 날 `2026-12-20` (기기의 구매일 칸). 모르면 null
  final String? boughtAt;

  /// ISO 8601 (UTC). 두 쪽 기록 중 늦은 쪽이 이긴다
  final String updatedAt;

  static PurchaseRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kitId = raw['kitId'];
    if (kitId is! String || kitId.isEmpty) return null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return PurchaseRecord(
      id: raw['id'] == null ? null : '${raw['id']}',
      kitId: kitId,
      status: text(raw['status']) ?? 'owned',
      quantity: switch (raw['quantity']) {
        final num q => q.toInt().clamp(1, 99),
        _ => 1,
      },
      purchasePrice: switch (raw['purchasePrice']) {
        final num p => p.toInt(),
        _ => null,
      },
      storage: text(raw['storage']),
      note: text(raw['note']),
      boughtAt: text(raw['boughtAt']),
      updatedAt: text(raw['updatedAt']) ?? '',
    );
  }

  /// 보낼 몸통 — id 는 주소에 들어가므로 넣지 않는다. 지운 값은 null 로 보내 서버 쪽도 지운다 (PATCH)
  Map<String, Object?> toJson() => {
    'kitId': kitId,
    'status': status,
    'quantity': quantity,
    'purchasePrice': purchasePrice,
    'storage': storage,
    'note': note,
    'boughtAt': boughtAt,
    'updatedAt': updatedAt,
  };

  PurchaseRecord withId(String? id) => PurchaseRecord(
    id: id,
    kitId: kitId,
    status: status,
    quantity: quantity,
    purchasePrice: purchasePrice,
    storage: storage,
    note: note,
    boughtAt: boughtAt,
    updatedAt: updatedAt,
  );

  /// 사람이 적은 값이 같은가 (id · 시각은 보지 않는다)
  bool sameValues(PurchaseRecord o) =>
      status == o.status &&
      quantity == o.quantity &&
      purchasePrice == o.purchasePrice &&
      storage == o.storage &&
      note == o.note &&
      boughtAt == o.boughtAt;
}

/// 서버가 2xx 가 아닌 답을 줬다
class PurchaseServerException implements Exception {
  const PurchaseServerException(this.statusCode);
  final int statusCode;

  @override
  String toString() => 'PurchaseServerException($statusCode)';
}

class PurchaseRepository {
  PurchaseRepository(String baseUrl, {http.Client? client})
    : _base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl,
      _client = client ?? http.Client();

  final String _base;
  final http.Client _client;

  /// 노트북 서버라 금방 답한다. 오래 기다리면 설정 화면이 "맞추는 중"에 멈춰 보인다
  static const timeout = Duration(seconds: 6);

  static const _json = {'Content-Type': 'application/json'};

  Uri _uri([String? id]) => Uri.parse(id == null ? '$_base/purchases' : '$_base/purchases/${Uri.encodeComponent(id)}');

  void _check(http.Response r) {
    if (r.statusCode < 200 || r.statusCode >= 300) throw PurchaseServerException(r.statusCode);
  }

  /// GET /purchases — 서버의 구매함 전체
  Future<List<PurchaseRecord>> fetchAll() async {
    final r = await _client.get(_uri()).timeout(timeout);
    _check(r);
    final body = jsonDecode(utf8.decode(r.bodyBytes));
    if (body is! List) throw const FormatException('purchases 가 목록이 아니에요');
    return body.map(PurchaseRecord.fromJson).nonNulls.toList();
  }

  /// POST /purchases — 처음 보내는 상품. 서버가 붙인 id 가 든 기록을 돌려준다
  Future<PurchaseRecord> create(PurchaseRecord p) async {
    final r = await _client.post(_uri(), headers: _json, body: jsonEncode(p.toJson())).timeout(timeout);
    _check(r);
    return PurchaseRecord.fromJson(jsonDecode(utf8.decode(r.bodyBytes))) ?? p;
  }

  /// PATCH /purchases/:id — 수량 · 구매가 · 보관 장소 · 메모 고침
  Future<void> update(String id, PurchaseRecord p) async {
    final r = await _client.patch(_uri(id), headers: _json, body: jsonEncode(p.toJson())).timeout(timeout);
    _check(r);
  }

  /// DELETE /purchases/:id — 구매함에서 뺐다. 이미 없으면(404) 그대로 둔다
  Future<void> delete(String id) async {
    final r = await _client.delete(_uri(id)).timeout(timeout);
    if (r.statusCode == 404) return;
    _check(r);
  }

  void close() => _client.close();
}
