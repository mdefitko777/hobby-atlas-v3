// 친구 소식 · 새 버전 알림 — 위 줄 띠(s_top_notice) · 아바타 빨간 점 · 휴대폰 알림에 쓸 목록(friend_alerts) · 앱이 꺼졌을 때 받기
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/blob_store.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/notifications/friend_alerts.dart';
import 'package:hobby_atlas/notifications/local_notifier.dart';
import 'package:hobby_atlas/notifications/notify_store.dart';
import 'package:hobby_atlas/screens/s_app_shell.dart';
import 'package:hobby_atlas/screens/s_top_notice.dart';
import 'package:hobby_atlas/sync/account.dart';
import 'package:hobby_atlas/sync/friend_notices.dart';
import 'package:hobby_atlas/sync/friends_service.dart';
import 'package:hobby_atlas/sync/supabase_backend.dart';
import 'package:hobby_atlas/theme.dart';
import 'package:hobby_atlas/update/app_update.dart';
import 'package:hobby_atlas/update/update_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'layout_test.dart' show fakeLoaders;
import 'support/fake_backend.dart';

const _a = 'mz-intl:1-1-001@KR';
const _version = '{"schema":1,"build":42,"version":"1.2.1","built_at":"2026-12-12","major":true,"size":60000000}';

void main() {
  late FakeServer server;
  late Account account;
  late TopNoticeState top;

  setUp(() {
    BlobStore.debugDirectory = Directory.systemTemp.createTempSync('ha_notice');
    server = FakeServer(v2Payload: null, handle: 'bbang', displayName: '빵디');
    server.users['gomdol'] = (name: '곰돌', collection: const {});
    account = Account(auth: FakeAuth(signedIn: true), rpc: server, store: UserStore.memory());
    top = TopNoticeState();
    AppUpdate.instance.debugReset();
  });

  tearDown(() {
    AppUpdate.instance.debugReset();
    account.dispose();
  });

  group('위 줄', () {
    Future<void> show(WidgetTester tester, {double width = 390}) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await account.friends.refresh();
        await account.books.refresh();
        await top.load();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: buildGpTheme(),
          builder: (context, child) => AccountScope(
            account: account,
            child: MarksHost(
              store: account.store,
              child: PaneHost(child: child!),
            ),
          ),
          home: Scaffold(
            body: Column(
              children: [
                Row(children: [PendingFriendAvatar(state: top)]),
                TopNoticeStrips(state: top),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('친구 요청: 띠에서 바로 ✓ → 친구 · 띠 사라짐', (tester) async {
      server.incoming.add('gomdol');
      await show(tester);
      expect(find.text('곰돌'), findsOneWidget);
      expect(find.byKey(const Key('top-pending')), findsNothing);
      await tester.tap(find.byKey(const Key('top-accept')));
      await settle(tester);
      expect(server.friends, contains('gomdol'));
      expect(find.byKey(const Key('top-accept')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('같이 쓰기 요청: 치우면 아바타 + 빨간 점 → 누르면 카드에서 답한다 · 작은 폰에서도 넘치지 않는다', (tester) async {
      server.friends.add('gomdol');
      server.bookInviteFrom('gomdol', {
        _a: {'s': 'owned'},
      });
      await show(tester, width: 320);
      expect(find.byKey(const Key('top-decline')), findsOneWidget);
      top.putAway([for (final n in friendNotices(account.friends.incoming, account.books.books)) n.id]);
      await tester.pump();
      expect(find.byKey(const Key('top-decline')), findsNothing);
      await tester.tap(find.byKey(const Key('top-pending')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('book-accept')));
      await settle(tester);
      expect(server.books.single['status'], 'active');
      expect(find.byKey(const Key('top-pending')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('상대가 거절 → 띠에 한 마디 · ✕ 로 닫으면 본 것', (tester) async {
      server.friends.add('gomdol');
      await tester.runAsync(() => account.books.invite('gomdol'));
      server.bookFriendRespond(account.books.books.single.id, accept: false, items: const {});
      await show(tester);
      expect(find.text('거절했어요'), findsOneWidget);
      await tester.tap(find.byKey(const Key('top-close')));
      await settle(tester);
      expect(find.text('거절했어요'), findsNothing);
      expect(account.friendsBadge, 0);
    });

    testWidgets('새 버전: 띠 → 시트 · ✕ 면 닫히고 더 새 버전에서 다시 뜬다', (tester) async {
      await tester.runAsync(() => AppUpdate.instance.check(fetch: (_) async => _version));
      await show(tester, width: 320);
      expect(find.text('새 버전 1.2.1'), findsOneWidget);
      await tester.tap(find.byKey(const Key('top-update')));
      await settle(tester);
      expect(find.text('새 버전이 있어요'), findsOneWidget);
      await tester.tap(find.text('나중에'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('top-update-close')));
      await tester.pump();
      expect(find.text('새 버전 1.2.1'), findsNothing);
      expect(top.showUpdate(AppUpdate.instance.available!), isFalse);
      await tester.runAsync(
        () => AppUpdate.instance.check(force: true, fetch: (_) async => _version.replaceAll('42', '43')),
      );
      await tester.pump();
      expect(find.byKey(const Key('top-update')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // 폰 · 가로 폰 · 태블릿 — 진짜 앱 틀에 띠가 붙어 있나
  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 800)]) {
    testWidgets('앱 틀 ${size.width.toInt()}×${size.height.toInt()}: 띠 → 나갔다 오면 아바타 → 휴대폰 알림을 누르면 다시 띠', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      server.incoming.add('gomdol');
      await tester.runAsync(() async {
        await account.friends.refresh();
        await account.books.refresh();
        await AppUpdate.instance.check(fetch: (_) async => _version);
      });
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: buildGpTheme(),
          builder: (context, child) => AccountScope(
            account: account,
            child: MarksHost(
              store: account.store,
              child: PaneHost(child: child!),
            ),
          ),
          home: AppShell(loaders: fakeLoaders, notify: NotifyStore.memory()),
        ),
      );
      await settle();
      expect(find.byKey(const Key('top-accept')), findsWidgets);
      expect(find.byKey(const Key('top-update')), findsWidgets);
      expect(
        find.descendant(of: find.byType(UpdateButton), matching: find.byType(IconButton)),
        findsNothing,
        reason: '띠가 대신한다',
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle();
      expect(find.byKey(const Key('top-accept')), findsNothing);
      expect(find.byKey(const Key('top-pending')), findsWidgets);

      LocalNotifier.taps.value = friendsPayload;
      await settle();
      expect(find.byKey(const Key('top-accept')), findsWidgets);
      expect(tester.takeException(), isNull);
      LocalNotifier.taps.value = null;
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('치운 띠는 기기에 남고, 답한 뒤 다시 온 요청은 또 띠로', () async {
    await top.load();
    const n = FriendNotice(
      id: 'req-gomdol',
      kind: FriendNoticeKind.friendRequest,
      friend: PublicProfile(handle: 'gomdol', name: '곰돌'),
    );
    expect(top.isFresh(n), isTrue);
    top.putAway(['req-gomdol']);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final again = TopNoticeState();
    await again.load();
    expect(again.isFresh(n), isFalse);
    again.keepOnly({});
    expect(again.isFresh(n), isTrue);
  });

  test('휴대폰 알림: 처음 보는 것만 한 번 · 사라졌다 다시 오면 또', () async {
    const n = FriendNotice(
      id: 'req-gomdol',
      kind: FriendNoticeKind.friendRequest,
      friend: PublicProfile(handle: 'gomdol', name: '곰돌'),
    );
    expect(await takeFreshFriendNotices([n]), [n]);
    expect(await takeFreshFriendNotices([n]), isEmpty);
    expect(await takeFreshFriendNotices([]), isEmpty);
    expect(await takeFreshFriendNotices([n]), [n]);
    final a = friendAlertOf(n);
    expect((a.title, a.body, a.channel, a.payload), ('곰돌', '친구 요청', 'friends', friendsPayload));
  });

  group('앱이 꺼져 있을 때 받기', () {
    const config = BackendConfig('https://x.supabase.co', 'anon');
    String jwt(int exp) {
      String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
      return '${part({'alg': 'HS256'})}.${part({'exp': exp, 'sub': 'u1'})}.c2ln';
    }

    Map<String, Object?> session(int exp, String refresh) => {
      'access_token': jwt(exp),
      'expires_in': 3600,
      'expires_at': exp,
      'refresh_token': refresh,
      'token_type': 'bearer',
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    };
    final now = DateTime.utc(2026, 12, 12);
    final t = now.millisecondsSinceEpoch ~/ 1000;

    http.Response ok(Object? body) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), 200, headers: {'content-type': 'application/json'});

    test('토큰이 살아 있으면 그대로 · 지났으면 새로 받아 먼저 저장하고 쓴다', () async {
      final calls = <String>[];
      var saved = jsonEncode(session(t + 3000, 'r1'));
      final client = MockClient((r) async {
        calls.add(r.url.path);
        if (r.url.path.endsWith('/token')) {
          expect(jsonDecode(r.body), {'refresh_token': 'r1'});
          return ok(session(t + 3600, 'r2'));
        }
        // 저장한 뒤에 부른다
        expect(r.headers['Authorization'], 'Bearer ${(jsonDecode(saved) as Map)['access_token']}');
        return ok(r.url.path.endsWith('get_me') ? {'handle': 'bbang'} : <Object?>[]);
      });
      Future<Object?> run(DateTime at) => fetchFriendsHeadless(
        config: config,
        client: client,
        read: () async => saved,
        write: (v) async => saved = v,
        now: at,
      );
      expect(await run(now), isNotNull);
      expect(calls, ['/rest/v1/rpc/gunpula_v3_get_me', '/rest/v1/rpc/gunpula_v3_get_books']);
      calls.clear();
      expect(await run(now.add(const Duration(hours: 2))), isNotNull);
      expect(calls.first, '/auth/v1/token');
      expect((jsonDecode(saved) as Map)['refresh_token'], 'r2');
    });

    test('새로 받기 실패 · 그 사이 로그아웃 → 저장된 로그인을 건드리지 않는다', () async {
      String? saved = jsonEncode(session(t - 10, 'r1'));
      var writes = 0;
      Future<Object?> run(http.Client c) => fetchFriendsHeadless(
        config: config,
        client: c,
        read: () async => saved,
        write: (_) async => writes++,
        now: now,
      );
      expect(await run(MockClient((_) async => http.Response('{}', 400))), isNull);
      expect(
        await run(
          MockClient((_) async {
            saved = null; // 앱에서 로그아웃
            return ok(session(t + 3600, 'r2'));
          }),
        ),
        isNull,
      );
      expect(writes, 0);
    });
  });
}
