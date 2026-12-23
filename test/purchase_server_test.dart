// json-server 구매함 맞추기 — 가짜 json-server(MockClient, 메모리 목록)로 진짜 서버 없이.
// 규칙(lib/logic/purchase_merge.dart) · 주고받기(lib/data/purchase_repository.dart) · 맞추기(lib/sync/purchase_server_sync.dart)
// · 설정 화면(Provider 로 받은 상태)
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/dev_mode.dart';
import 'package:hobby_atlas/data/purchase_repository.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/logic/purchase_merge.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/notifications/notify_store.dart';
import 'package:hobby_atlas/screens/k_settings_screen.dart';
import 'package:hobby_atlas/sync/purchase_server_sync.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

/// json-server 흉내: /purchases 목록 하나 + 받은 요청 기록
class FakeJsonServer {
  final rows = <Map<String, Object?>>[];
  final calls = <String>[];
  var _next = 1;
  bool down = false;

  http.Client client() => MockClient((req) async {
    if (down) throw http.ClientException('connection refused');
    final seg = req.url.pathSegments;
    calls.add('${req.method} /${seg.join('/')}');
    if (seg.isEmpty || seg.first != 'purchases') return http.Response('', 404);
    final id = seg.length > 1 ? seg[1] : null;
    Map<String, Object?>? row() => rows.where((r) => r['id'] == id).firstOrNull;
    switch (req.method) {
      case 'GET':
        return http.Response(jsonEncode(rows), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      case 'POST':
        final body = {...jsonDecode(req.body) as Map<String, Object?>, 'id': '${_next++}'};
        rows.add(body);
        return http.Response(jsonEncode(body), 201);
      case 'PATCH':
        final r = row();
        if (r == null) return http.Response('', 404);
        r.addAll(jsonDecode(req.body) as Map<String, Object?>);
        return http.Response(jsonEncode(r), 200);
      case 'DELETE':
        final r = row();
        if (r == null) return http.Response('', 404);
        rows.remove(r);
        return http.Response(jsonEncode(r), 200);
    }
    return http.Response('', 405);
  });
}

Map<String, Object?> _owned(String at, {int q = 1, int? price}) => {
  'status': 'owned',
  'quantity': q,
  'updated_at': at,
  'purchase_price': ?price,
};

PurchaseRecord _rec(String id, String kit, String at, {int q = 1, int? price}) =>
    PurchaseRecord(id: id, kitId: kit, quantity: q, purchasePrice: price, updatedAt: at);

const _t1 = '2026-12-01T00:00:00.000Z';
const _t2 = '2026-12-02T00:00:00.000Z';

void main() {
  group('맞추기 규칙', () {
    test('서버에 없는 구매함 → POST, 좋아요는 보내지 않는다', () {
      final plan = planPurchaseSync({
        'a': _owned(_t1, price: 22000),
        'b': {'status': 'wanted', 'updated_at': _t1},
      }, []);
      expect(plan.create.map((r) => r.kitId), ['a']);
      expect(plan.create.single.purchasePrice, 22000);
      expect(plan.update, isEmpty);
      expect(plan.delete, isEmpty);
    });

    test('기기 쪽이 늦게 바뀜 → PATCH, 서버 쪽이 늦게 바뀜 → 기기에 들임', () {
      final plan = planPurchaseSync(
        {'a': _owned(_t2, q: 3), 'b': _owned(_t1, q: 1)},
        [_rec('1', 'a', _t1, q: 1), _rec('2', 'b', _t2, q: 5)],
      );
      expect(plan.update.single.id, '1');
      expect(plan.update.single.quantity, 3);
      expect(plan.pull.single.kitId, 'b');
      expect(plan.pull.single.quantity, 5);
    });

    test('구매함에서 뺐다(deleted · 좋아요로 옮김) → DELETE', () {
      final plan = planPurchaseSync(
        {
          'a': {'status': 'deleted', 'updated_at': _t2},
          'b': {'status': 'wanted', 'updated_at': _t2},
        },
        [_rec('1', 'a', _t1), _rec('2', 'b', _t1)],
      );
      expect(plan.delete, unorderedEquals(['1', '2']));
      expect(plan.pull, isEmpty);
    });

    test('기기에 없는 서버 상품은 들이고, 같은 값이면 아무것도 안 한다', () {
      final plan = planPurchaseSync({'a': _owned(_t1, q: 2)}, [_rec('1', 'a', _t1, q: 2), _rec('2', 'z', _t1)]);
      expect(plan.pull.map((r) => r.kitId), ['z']);
      expect(plan.sent, 0);
    });

    test('같은 상품 두 줄 → 늦은 줄만 남기고 나머지는 DELETE', () {
      final plan = planPurchaseSync({}, [_rec('1', 'a', _t1), _rec('2', 'a', _t2, q: 4)]);
      expect(plan.delete, ['1']);
      expect(plan.pull.single.id, '2');
    });
  });

  group('PurchaseServerSync', () {
    late FakeJsonServer server;
    late UserStore store;
    late PurchaseServerSync sync;

    setUp(() {
      server = FakeJsonServer();
      store = UserStore.memory();
      sync = PurchaseServerSync(store: store, client: server.client, persist: false);
    });

    test('꺼져 있으면 서버에 한 번도 닿지 않는다', () async {
      await sync.start();
      store.setStatus('gu01', CollectStatus.owned);
      await sync.syncNow();
      await Future<void>.delayed(const Duration(milliseconds: 1700));
      expect(server.calls, isEmpty);
      expect(sync.phase, PurchaseServerPhase.idle);
    });

    test('켜면 GET → POST, 구매가를 고치면 PATCH, 빼면 DELETE', () async {
      await sync.start();
      store.setStatus('gu01', CollectStatus.owned);
      await sync.setEnabled(true);
      expect(server.calls, ['GET /purchases', 'POST /purchases']);
      expect(server.rows.single['kitId'], 'gu01');
      expect(sync.phase, PurchaseServerPhase.done);
      expect(sync.lastSent, 1);

      server.calls.clear();
      await Future<void>.delayed(const Duration(milliseconds: 5)); // updated_at 이 앞 기록보다 늦게
      store.setPurchasePrice('gu01', 38000);
      await sync.syncNow();
      expect(server.calls, ['GET /purchases', 'PATCH /purchases/1']);
      expect(server.rows.single['purchasePrice'], 38000);

      server.calls.clear();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      store.setStatus('gu01', CollectStatus.none);
      await sync.syncNow();
      expect(server.calls, ['GET /purchases', 'DELETE /purchases/1']);
      expect(server.rows, isEmpty);
    });

    test('서버에만 있는 상품은 기기 구매함에 들어오고, 시각은 서버 것 그대로', () async {
      server.rows.add({'id': '7', 'kitId': 'gu02', 'status': 'owned', 'quantity': 2, 'note': '선물', 'updatedAt': _t1});
      await sync.start();
      await sync.setEnabled(true);
      expect(store.statusOf('gu02'), CollectStatus.owned);
      expect(store.quantityOf('gu02'), 2);
      expect(store.entry('gu02')?['note'], '선물');
      expect(store.entry('gu02')?['updated_at'], _t1);
      expect(sync.lastReceived, 1);

      server.calls.clear();
      await sync.syncNow(); // 받은 것을 다시 보내지 않는다
      expect(server.calls, ['GET /purchases']);
    });

    test('서버가 꺼져 있으면 오류 상태, 기기 기록은 그대로', () async {
      server.down = true;
      await sync.start();
      store.setStatus('gu01', CollectStatus.owned);
      await sync.setEnabled(true);
      expect(sync.phase, PurchaseServerPhase.error);
      expect(sync.errorStatus, isNull);
      expect(store.statusOf('gu01'), CollectStatus.owned);
    });
  });

  testWidgets('설정 › json-server: Provider 로 받은 상태를 그리고, 틀린 주소는 Form 이 막는다', (tester) async {
    DevMode.debugSet(true); // json-server 줄은 설정 › 개발자 안에 (시연판은 처음부터 열림)
    addTearDown(() => DevMode.debugSet(false));
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeJsonServer();
    final store = UserStore.memory();
    final sync = PurchaseServerSync(store: store, client: server.client, persist: false);
    await tester.runAsync(sync.start);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGpTheme(),
        builder: (context, child) => MarksHost(
          store: store,
          child: ChangeNotifierProvider<PurchaseServerSync>.value(
            value: sync,
            child: PaneHost(child: child!),
          ),
        ),
        home: SettingsScreen(notify: NotifyStore.memory()),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('settings-json-server-url')), findsNothing, reason: '꺼져 있으면 주소 줄이 없다');

    await tester.runAsync(() => sync.setEnabled(true));
    await tester.pump();
    expect(find.byKey(const Key('settings-json-server-url')), findsOneWidget);
    expect(find.text('보냄 0 · 받음 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-json-server-url')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200)); // 시트가 다 올라올 때까지
    }
    await tester.enterText(find.byKey(const Key('server-url-field')), 'localhost:3000');
    await tester.tap(find.byKey(const Key('server-url-save')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('http:// 로 시작해야 해요'), findsOneWidget);
    expect(sync.url, PurchaseServerSync.defaultUrl);

    await tester.enterText(find.byKey(const Key('server-url-field')), 'http://10.0.2.2:3000/');
    await tester.tap(find.byKey(const Key('server-url-save')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(sync.url, 'http://10.0.2.2:3000');
    expect(find.text('http://10.0.2.2:3000'), findsOneWidget);
  });
}
