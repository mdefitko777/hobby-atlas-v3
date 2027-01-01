// 친구 목록 이름 — 서버 이름이 비었는데 이 기기엔 이름이 있으면 한 번 올린다 (아이디 · 메일 앞부분은 올리지 않는다)
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/user_store.dart';
import 'package:hobby_atlas/sync/account.dart';

import 'support/fake_backend.dart';

void main() {
  Future<(FakeServer, Account)> make({String serverName = '', String member = 'member'}) async {
    final server = FakeServer(handle: 'bbang', displayName: serverName, selfName: '');
    final store = UserStore.memory()..member = member;
    final account = Account(auth: FakeAuth(signedIn: true), rpc: server, store: store);
    addTearDown(account.dispose);
    await account.friends.refresh();
    await Future<void>.delayed(Duration.zero);
    return (server, account);
  }

  test('서버 이름이 비고 기기 이름이 있으면 올린다 — 친구에게도 그 이름', () async {
    final (server, account) = await make(member: '빵디');
    expect(server.count('gunpula_v3_update_profile'), 1);
    expect(server.displayName, '빵디');
    expect(account.friends.me?.displayName, '빵디');
    await account.friends.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(server.count('gunpula_v3_update_profile'), 1, reason: '1회 제한');
  });

  test('서버 이름이 이미 있으면 · 기기 이름이 없으면 올리지 않는다', () async {
    final (a, _) = await make(serverName: '곰돌', member: '빵디');
    expect(a.count('gunpula_v3_update_profile'), 0);
    expect(a.displayName, '곰돌');
    final (b, _) = await make();
    expect(b.count('gunpula_v3_update_profile'), 0);
  });
}
