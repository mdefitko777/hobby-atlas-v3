// 친구와 같이 쓰는 도감 (lib/sync/books_service.dart · lib/screens/u_books.dart · docs/supabase-v3-books.sql 흉내)
// 요청 → 수락(합치기) → 둘 다 표시 · 누가 표시 → 그만 쓰기(표시는 그대로) · 빨간 점 · 함수 없음
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/detail_pane.dart';
import 'package:hobby_atlas/marks.dart';
import 'package:hobby_atlas/models.dart';
import 'package:hobby_atlas/screens/u_books.dart';
import 'package:hobby_atlas/sync/account.dart';
import 'package:hobby_atlas/sync/books_service.dart';
import 'package:hobby_atlas/theme.dart';

import 'support/fake_backend.dart';

const _a = 'mz-intl:1-1-001@KR', _b = 'mz-intl:1-1-002@KR', _c = 'mz-intl:1-1-003@KR';

void main() {
  late FakeServer server;
  late Account account;
  late UserStore store;
  BooksService books() => account.books;

  setUp(() {
    server = FakeServer(v2Payload: null, handle: 'bbang', displayName: '빵디');
    server.users['gomdol'] = (name: '곰돌', collection: const {});
    server.friends.add('gomdol');
    store = UserStore.memory();
    account = Account(
      auth: FakeAuth(signedIn: true),
      rpc: server,
      store: store,
      debounce: const Duration(milliseconds: 10),
    );
  });

  tearDown(() => account.dispose());

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 40));

  test('내가 요청 → 친구 수락(합치기) → 수락 알림 · 친구 표시가 내 기기에 · 내 변경은 서버로', () async {
    store
      ..setTagStatus(_a, CollectStatus.owned)
      ..setTagStatus(_b, CollectStatus.wanted)
      ..setTagStatus('frienda:1-1-001', CollectStatus.owned); // 다른 종류는 보내지 않는다
    await books().invite('gomdol');
    expect(books().books.single.pending, isTrue);
    expect(books().books.single.notice, isFalse);
    final id = books().books.single.id;
    expect((server.books.single['items']! as Map).keys, {_a, _b});

    server.bookFriendRespond(
      id,
      accept: true,
      items: {
        _b: {'s': 'owned'}, // 둘 다 → 구매함이 이긴다
        _c: {'s': 'liked'},
      },
    );
    await books().refresh();
    final b = books().activeOf(bookKindMezastar)!;
    expect(b.notice, isTrue, reason: '수락 = 빨간 점');
    expect(account.friendsBadge, 1);
    expect(bookStatusLine(b), '곰돌님이 수락했어요 · 같이 쓰는 중');
    expect(store.tagStatus(_b), CollectStatus.owned);
    expect(store.tagStatus(_c), CollectStatus.wanted);
    expect(b.byFriend(_c), isTrue);
    expect(b.byFriend(_a), isFalse);

    await books().seen(b);
    expect(account.friendsBadge, 0);

    // 내가 바꾸면 그 칸만 보낸다
    store.setTagStatus(_c, CollectStatus.owned);
    await wait();
    expect(server.paramsOf('gunpula_v3_book_save').last['p_changes'], {
      _c: {'s': 'owned'},
    });
    expect(books().activeOf(bookKindMezastar)!.byFriend(_c), isFalse);

    // 친구가 지우면 내 기기에서도 지워진다
    server.bookFriendSave(id, 'gomdol', {
      _a: {'s': 'none'},
    });
    await books().refresh();
    expect(store.tagStatus(_a), CollectStatus.none);
    await wait();
    expect(server.count('gunpula_v3_book_save'), 1, reason: '받은 것을 다시 보내지 않는다');
  });

  test('안 보낸 내 변경은 서버 내용에 덮이지 않는다', () async {
    final id = server.bookInviteFrom('gomdol', {
      _a: {'s': 'liked'},
    });
    await books().refresh();
    await books().respond(books().books.single, accept: true);
    expect(store.tagStatus(_a), CollectStatus.wanted);
    // 친구가 바꾼 것을 받기 전에 내가 먼저 바꿈 (아직 안 보냄)
    server.bookFriendSave(id, 'gomdol', {
      _a: {'s': 'none'},
    });
    store.setTagStatus(_a, CollectStatus.owned);
    await books().refresh();
    expect(store.tagStatus(_a), CollectStatus.owned, reason: '내 변경이 남고, 보내면 서버도 늦은 쪽');
    await wait();
    expect((server.books.single['items']! as Map)[_a], containsPair('s', 'owned'));
  });

  test('받은 요청: 빨간 점 → 거절 · 그만 쓰기는 표시를 그대로 · 상대가 그만두면 알림', () async {
    server.bookInviteFrom('gomdol', {
      _a: {'s': 'owned'},
    });
    await books().refresh();
    final b = books().books.single;
    expect(b.incoming, isTrue);
    expect(account.friendsBadge, 1);
    await books().seen(b);
    expect(account.friendsBadge, 1, reason: '받은 요청은 답해야 꺼진다');
    await books().respond(b, accept: false);
    expect(books().books, isEmpty);
    expect(account.friendsBadge, 0);

    // 다시 요청 → 수락 → 친구가 그만둠
    final id2 = server.bookInviteFrom('gomdol', {
      _a: {'s': 'owned'},
    });
    await books().refresh();
    await books().respond(books().books.single, accept: true);
    expect(store.tagStatus(_a), CollectStatus.owned);
    server.bookFriendEnd(id2, 'gomdol');
    await books().refresh();
    expect(books().books.single.status, 'ended');
    expect(bookStatusLine(books().books.single), '곰돌님이 그만 썼어요');
    expect(account.friendsBadge, 1);
    expect(store.tagStatus(_a), CollectStatus.owned, reason: '그만둬도 표시는 그대로');
    await books().seen(books().books.single);
    expect(books().books, isEmpty);
  });

  test('친구가 먼저 보낸 요청이 있으면 · 서버 함수가 없으면', () async {
    server.bookInviteFrom('gomdol', const {});
    await books().refresh();
    await expectLater(
      books().invite('gomdol'),
      throwsA(isA<BooksFailure>().having((e) => e.message, 'message', contains('친구 화면에서 수락'))),
    );
    server.missing.add('gunpula_v3_get_books');
    books().clear();
    await books().refresh();
    expect(books().unavailable, isTrue);
  });

  group('화면', () {
    Future<void> show(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
          home: home,
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('받은 요청 줄(빨간 점) → 설명 카드 → 수락', (tester) async {
      server.bookInviteFrom('gomdol', {
        _a: {'s': 'owned'},
      });
      await tester.runAsync(books().refresh);
      await show(tester, const Scaffold(body: BooksPanel()));
      expect(find.text('메자스타 도감 · 곰돌'), findsOneWidget);
      expect(find.text('같이 쓰자는 요청이 왔어요'), findsOneWidget);
      await tester.tap(find.text('메자스타 도감 · 곰돌'));
      await settle(tester);
      expect(find.byKey(const ValueKey('book-status')), findsOneWidget);
      expect(find.byKey(const ValueKey('book-decline')), findsOneWidget);
      expect(find.textContaining('그만둬도'), findsNothing); // 규칙 글은 사용법으로 (friendsHelp)
      await tester.tap(find.byKey(const ValueKey('book-accept')));
      await settle(tester);
      expect(server.books.single['status'], 'active');
      expect(store.tagStatus(_a), CollectStatus.owned);
      expect(find.text('곰돌님과 같이 쓰기 시작했어요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('친구 프로필 줄 → 요청 보내기', (tester) async {
      await tester.runAsync(books().refresh);
      await show(
        tester,
        const Scaffold(
          body: BookInviteRow(handle: 'gomdol', name: '곰돌'),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('profile-book')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('book-invite')));
      await settle(tester);
      expect(server.books.single['partner'], 'gomdol');
      expect(find.text('곰돌님에게 요청을 보냈어요'), findsOneWidget);
      expect(find.text('답을 기다리는 중'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
