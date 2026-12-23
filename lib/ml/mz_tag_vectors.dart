// 배틀 추천 「화면 찍어 상대 채우기」 — 기계 화면 사진의 포켓몬을 메자스타 태그 그림과 견준다 (기기 안, 사진은 밖으로 안 나감).
// 생김새로 찾기(E-18)와 같은 모델을 쓰고, 태그 그림 벡터는 처음 쓸 때 기기에서 만들어 모델 폴더에 남긴다
// (mz_tag_vectors.bin: 모델 이름 · 태그 id 마다 벡터). 모델이 바뀌면 다시 만든다.
// 포켓몬은 맞혀도 등급(★)은 그림만으로 못 가른다 → 화면이 같은 포켓몬의 등급을 고르게 한다.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../logic/photo_crop.dart';
import 'visual_search.dart';

const _file = 'mz_tag_vectors.bin';

/// 사진 한 장 → 칸 [n] 개 (기계 화면에 상대가 옆으로 나란히): 가로로 n 등분한 틀
List<CropBox> screenSlots(int n) => [
  for (var i = 0; i < n; i++) (left: i / n, top: 0.0, right: (i + 1) / n, bottom: 1.0),
];

/// 벡터 하나 ↔ 여러 개 — 비슷한 순서 (내적 = 코사인, 둘 다 길이 1)
List<(String id, double score)> rankByVector(Float32List q, Map<String, Float32List> table) {
  final out = <(String, double)>[];
  for (final e in table.entries) {
    final v = e.value;
    var s = 0.0;
    for (var i = 0; i < math.min(q.length, v.length); i++) {
      s += q[i] * v[i];
    }
    out.add((e.key, s));
  }
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

/// 파일 ↔ 표: 첫 줄 JSON {model, dim, ids} + float32 (리틀 엔디언)
Uint8List encodeVectors(String model, Map<String, Float32List> table) {
  final ids = table.keys.toList();
  final dim = table.isEmpty ? 0 : table.values.first.length;
  final head = utf8.encode('${jsonEncode({'model': model, 'dim': dim, 'ids': ids})}\n');
  final body = ByteData(ids.length * dim * 4);
  var o = 0;
  for (final id in ids) {
    for (final x in table[id]!) {
      body.setFloat32(o, x, Endian.little);
      o += 4;
    }
  }
  return Uint8List.fromList([...head, ...body.buffer.asUint8List()]);
}

({String model, Map<String, Float32List> table})? decodeVectors(Uint8List bytes) {
  final nl = bytes.indexOf(10);
  if (nl < 0) return null;
  try {
    final head = jsonDecode(utf8.decode(bytes.sublist(0, nl))) as Map<String, Object?>;
    final dim = head['dim'] as int;
    final ids = [for (final x in head['ids'] as List) '$x'];
    final data = ByteData.sublistView(bytes, nl + 1);
    if (data.lengthInBytes < ids.length * dim * 4) return null;
    final table = <String, Float32List>{};
    for (final (k, id) in ids.indexed) {
      table[id] = Float32List.fromList([
        for (var i = 0; i < dim; i++) data.getFloat32((k * dim + i) * 4, Endian.little),
      ]);
    }
    return (model: '${head['model']}', table: table);
  } on Object {
    return null;
  }
}

/// 태그 그림 벡터 — [images] (태그 id → 그림 주소) 중 없는 것만 만들어 남긴다. [bytesOf] = 그림 바이트 (캐시).
/// [file] = 남길 파일 이름 (베이 블레이드 카메라는 bbx_blade_vectors.bin — lib/screens/t_bbx_camera.dart)
Future<Map<String, Float32List>> ensureTagVectors(
  Map<String, String> images,
  Future<Uint8List?> Function(String url) bytesOf, {
  void Function(int done, int total)? onProgress,
  String file = _file,
}) async {
  final vs = VisualSearch.instance;
  final model = vs.modelId ?? 'debug';
  final old = switch (await vs.readExtra(file)) {
    final b? => decodeVectors(b),
    null => null,
  };
  final table = old != null && old.model == model ? old.table : <String, Float32List>{};
  final todo = [
    for (final e in images.entries)
      if (!table.containsKey(e.key)) e,
  ];
  var done = 0;
  for (final e in todo) {
    onProgress?.call(done, todo.length);
    final bytes = await bytesOf(e.value);
    if (bytes != null) {
      final v = await vs.embed(bytes, crop: fullCrop);
      if (v != null) table[e.key] = v;
    }
    done++;
    if (done % 20 == 0) await vs.writeExtra(file, encodeVectors(model, table));
  }
  if (todo.isNotEmpty) await vs.writeExtra(file, encodeVectors(model, table));
  onProgress?.call(todo.length, todo.length);
  return {for (final id in images.keys) id: ?table[id]};
}
