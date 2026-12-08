// 구매함을 json-server 에도 (설정 › json-server). 처음에는 꺼져 있고, 켜도 기기 기록이 원본이다.
// 화면 → 이것(ChangeNotifier, Provider 로 내려 줌) → PurchaseRepository → json-server /purchases.
// 꺼져 있으면 서버에 한 번도 닿지 않는다 — 정식 앱을 쓰는 다른 폰에는 아무것도 달라지지 않는다.
//
// 한 번 돌 때 (syncNow): GET /purchases → 규칙(lib/logic/purchase_merge.dart)으로 할 일 → POST · PATCH · DELETE
// → 서버 쪽이 늦은 상품은 기기에 들인다. 언제: 켤 때 · 앱을 열 때(켜져 있으면) · 구매함을 바꾸고 1.5초 뒤 · 「지금 맞추기」.
// Supabase 계정 동기화와는 따로 돈다 (그쪽은 로그인했을 때만, 이쪽은 노트북 서버).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/blob_store.dart';
import '../data/purchase_repository.dart';
import '../data/user_store.dart';
import '../json_util.dart';
import '../logic/form_rules.dart';
import '../logic/purchase_merge.dart';

enum PurchaseServerPhase { idle, syncing, done, error }

class PurchaseServerSync extends ChangeNotifier {
  PurchaseServerSync({UserStore? store, http.Client Function()? client, this.persist = true})
    : _store = store ?? UserStore.instance,
      _client = client;

  static final instance = PurchaseServerSync();

  /// USB 로 꽂고 `adb reverse tcp:3000 tcp:3000` 하면 폰의 localhost:3000 = 노트북 json-server (server/README.md)
  static const defaultUrl = 'http://localhost:3000';
  static const _key = 'purchase_server.json';

  final UserStore _store;
  final http.Client Function()? _client;
  final bool persist;

  bool enabled = false;
  String url = defaultUrl;

  PurchaseServerPhase phase = PurchaseServerPhase.idle;

  /// 마지막으로 맞춘 결과 (보낸 수 = POST + PATCH + DELETE, 받은 수 = 기기에 들인 상품)
  int lastSent = 0;
  int lastReceived = 0;

  /// 실패 까닭 — 서버가 답한 상태 코드, 닿지 않았으면 null
  int? errorStatus;

  bool _started = false;
  int _seenRevision = -1;
  Timer? _debounce;
  Future<void>? _running;
  bool _again = false;

  /// 앱을 열 때 한 번 (main.dart). 저장된 설정을 읽고, 켜져 있으면 바로 맞춘다
  Future<void> start({Future<void>? storeLoaded}) async {
    if (_started) return;
    _started = true;
    if (persist) {
      try {
        final j = jMap(jsonDecode(await BlobStore.read(_key) ?? '{}'));
        enabled = j['enabled'] == true;
        if (serverUrlProblem(jStr(j['url'])) == null) url = jStr(j['url']);
      } on FormatException {
        // 깨진 설정 파일 — 꺼진 처음 값으로
      }
    }
    await storeLoaded;
    _seenRevision = _store.sharedRevision;
    _store.addListener(_onStore);
    notifyListeners();
    if (enabled) await syncNow();
  }

  Future<void> _save() async {
    if (persist) await BlobStore.write(_key, jsonEncode({'enabled': enabled, 'url': url}));
  }

  /// 지금 주소의 저장소 — 설정 › 서버에 있는 기록(K-6)이 GET 으로 읽는다
  PurchaseRepository repository() => PurchaseRepository(url, client: _client?.call());

  Future<void> setEnabled(bool on) async {
    if (enabled == on) return;
    enabled = on;
    phase = PurchaseServerPhase.idle;
    errorStatus = null;
    notifyListeners();
    await _save();
    if (on) await syncNow();
  }

  /// 검사(serverUrlProblem)를 통과한 주소만 들어온다 — 설정 화면의 Form 이 먼저 막는다
  Future<void> setUrl(String text) async {
    assert(serverUrlProblem(text) == null);
    final next = normalizeServerUrl(text);
    if (next == url) return;
    url = next;
    phase = PurchaseServerPhase.idle;
    errorStatus = null;
    notifyListeners();
    await _save();
    if (enabled) await syncNow();
  }

  /// 구매함 · 좋아요를 바꿨다 → 잠깐 모아서 한 번에 (수량을 + + + 눌러도 한 번만 보낸다)
  void _onStore() {
    if (!enabled || _store.sharedRevision == _seenRevision) return;
    _seenRevision = _store.sharedRevision;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1500), () => syncNow().ignore());
  }

  /// 지금 맞추기. 도는 중에 또 부르면 끝난 뒤 한 번 더 돈다
  Future<void> syncNow() {
    if (!enabled) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _once();
    } while (_again && enabled);
  }

  Future<void> _once() async {
    phase = PurchaseServerPhase.syncing;
    notifyListeners();
    final repo = PurchaseRepository(url, client: _client?.call());
    try {
      final plan = planPurchaseSync({
        // 구매일은 기록 줄 밖(boughtAt)에 있어서 보낼 때만 붙인다
        for (final MapEntry(:key, :value) in _store.items.entries)
          key: {...value, if (_store.boughtAt[key] case final String d) 'bought_at': d},
      }, await repo.fetchAll());
      for (final p in plan.create) {
        await repo.create(p);
      }
      for (final p in plan.update) {
        await repo.update(p.id!, p);
      }
      for (final id in plan.delete) {
        await repo.delete(id);
      }
      for (final r in plan.pull) {
        _store.applyServerPurchase(
          r.kitId,
          quantity: r.quantity,
          purchasePrice: r.purchasePrice,
          storage: r.storage,
          note: r.note,
          boughtAt: r.boughtAt,
          updatedAt: r.updatedAt,
        );
      }
      _seenRevision = _store.sharedRevision; // 받아 들인 것은 다시 보낼 일이 아니다
      lastSent = plan.sent;
      lastReceived = plan.pull.length;
      errorStatus = null;
      phase = PurchaseServerPhase.done;
    } on PurchaseServerException catch (e) {
      errorStatus = e.statusCode;
      phase = PurchaseServerPhase.error;
    } on Exception {
      // 닿지 않음 (주소 틀림 · 노트북 서버 꺼짐 · adb reverse 안 함 · 시간 넘김). 기기 기록은 그대로, 다음에 다시
      errorStatus = null;
      phase = PurchaseServerPhase.error;
    } finally {
      repo.close();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _store.removeListener(_onStore);
    super.dispose();
  }
}
