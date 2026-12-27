// 지도 묶음 받기 + 기기 안 서버. 서버는 127.0.0.1 에만 열고(밖에서 못 들어옴) 받아 둔 폴더 밖 경로는 주지 않는다.
// 웹뷰가 http://127.0.0.1 을 읽도록 android res/xml/network_security_config.xml 이 그 주소만 평문을 허락한다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'region_map.dart' show MapProgress;

HttpServer? _server;
Directory? _root;

Future<String> _bucketBase(String region) async {
  // Supabase 주소는 앱의 공개용 설정(config/supabase.json)에서 — 키는 필요 없다 (공개 버킷 읽기)
  final j = jsonDecode(await rootBundle.loadString('config/supabase.json')) as Map;
  final url = '${j['url'] ?? ''}'.replaceAll(RegExp(r'/+$'), '');
  return '$url/storage/v1/object/public/maps/$region';
}

Map<String, List<dynamic>> _files(Object? manifest) {
  final f = manifest is Map ? manifest['files'] : null;
  return f is Map ? {for (final e in f.entries) '${e.key}': e.value is List ? e.value as List : const []} : {};
}

Future<Uri> prepareRegionMap(String region, void Function(MapProgress)? onProgress) async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/maps/$region');
  await dir.create(recursive: true);
  final localFile = File('${dir.path}/manifest.json');
  Map<String, List<dynamic>> local = {};
  try {
    if (localFile.existsSync()) local = _files(jsonDecode(await localFile.readAsString()));
  } on Object {
    local = {};
  }
  final base = await _bucketBase(region);
  final client = http.Client();
  try {
    String body;
    try {
      // 바로 앞 버전이 CDN 에 남지 않게 매번 다른 주소로
      final res = await client
          .get(Uri.parse('$base/manifest.json?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) throw HttpException('manifest ${res.statusCode}');
      body = utf8.decode(res.bodyBytes);
    } on Object {
      if (local.isNotEmpty) return await _serve(dir); // 인터넷이 없으면 받아 둔 지도
      rethrow;
    }
    final remote = _files(jsonDecode(body));
    final todo = [
      for (final e in remote.entries)
        if (!_same(local[e.key], e.value) || !File('${dir.path}/${e.key}').existsSync()) e.key,
    ];
    final total = todo.fold<int>(0, (s, p) => s + ((remote[p]!.isNotEmpty ? remote[p]![0] : 0) as num).toInt());
    var got = 0;
    onProgress?.call(MapProgress(0, total));
    final queue = [...todo];
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final p = queue.removeLast();
        final res = await client.get(Uri.parse('$base/${Uri.encodeFull(p)}')).timeout(const Duration(minutes: 2));
        if (res.statusCode != 200) throw HttpException('$p ${res.statusCode}');
        final want = remote[p]!.length > 1 ? '${remote[p]![1]}' : '';
        if (want.isNotEmpty && sha1.convert(res.bodyBytes).toString() != want) throw HttpException('$p sha1');
        final f = File('${dir.path}/$p');
        await f.parent.create(recursive: true);
        final tmp = File('${f.path}.part');
        await tmp.writeAsBytes(res.bodyBytes, flush: true);
        await tmp.rename(f.path);
        got += res.bodyBytes.length;
        onProgress?.call(MapProgress(got, total));
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) worker()]);
    // 새 묶음에 없는 옛 파일은 지운다
    for (final p in local.keys) {
      if (!remote.containsKey(p)) {
        final f = File('${dir.path}/$p');
        if (f.existsSync()) await f.delete();
      }
    }
    await localFile.writeAsString(body, flush: true); // 다 받은 뒤에만 — 중간에 끊기면 다음에 이어 받는다
    return await _serve(dir);
  } finally {
    client.close();
  }
}

bool _same(List<dynamic>? a, List<dynamic> b) => a != null && a.length == b.length && a.join('|') == b.join('|');

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'json': 'application/json',
  'glb': 'model/gltf-binary',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'webp': 'image/webp',
  'ogg': 'audio/ogg',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'svg': 'image/svg+xml',
};

Future<Uri> _serve(Directory dir) async {
  _root = dir.parent; // maps/ — 지역마다 /<지역>/ 아래
  final region = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
  if (_server == null) {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    s.listen(_handle);
    _server = s;
  }
  return Uri.parse('http://127.0.0.1:${_server!.port}/$region/index.html');
}

Future<void> _handle(HttpRequest req) async {
  final res = req.response;
  try {
    final root = _root;
    final rel = Uri.decodeComponent(req.uri.path);
    if (root == null || req.method != 'GET' || rel.contains('..')) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    final f = File('${root.path}$rel');
    if (!f.existsSync()) {
      res.statusCode = HttpStatus.notFound;
      return;
    }
    res.headers.set('Content-Type', _types[rel.split('.').last.toLowerCase()] ?? 'application/octet-stream');
    res.headers.set('Cache-Control', 'no-cache');
    await res.addStream(f.openRead());
  } on Object {
    res.statusCode = HttpStatus.internalServerError;
  } finally {
    await res.close();
  }
}
