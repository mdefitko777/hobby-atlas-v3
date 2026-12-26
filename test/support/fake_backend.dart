// 가짜 Gunpula Supabase — 진짜 서버에는 절대 닿지 않는다.
// v2 공유 공간(get_state · save_state) · v3 내 행(get_me · save_state 40001) · 친구 함수를
// docs/supabase-setup-v2.sql · v3.sql 과 같은 규칙으로 메모리에서 흉내 낸다. JSON 으로 한 번 오가게 해서
// 앱과 서버가 같은 Map 을 나눠 쓰는 일이 없게 한다.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hobby_atlas/sync/photo_share.dart';
import 'package:hobby_atlas/sync/rpc.dart';

Object? roundTrip(Object? v) => v == null ? null : jsonDecode(jsonEncode(v));

class FakeAuth extends ChangeNotifier implements AuthService {
  FakeAuth({bool signedIn = false, this.email = 'me@example.com', this.code = '123456'}) : _signedIn = signedIn;

  bool _signedIn;
  @override
  String email;

  /// 맞는 코드
  final String code;
  final List<String> sentTo = [];

  @override
  bool get available => true;
  @override
  bool get ready => true;
  @override
  bool get signedIn => _signedIn;

  /// 메일 = 계정 하나 (가짜 id)
  @override
  String get userId => _signedIn && email.isNotEmpty ? 'uid:$email' : '';

  /// 관리자 표시 (서버의 app_metadata.role 대신)
  bool admin = false;
  @override
  bool get isAdmin => _signedIn && admin;

  set signedIn(bool v) {
    _signedIn = v;
    notifyListeners();
  }

  @override
  Future<void> sendCode(String email) async => sentTo.add(email);

  @override
  Future<void> verifyCode(String email, String code) async {
    if (code.trim() != this.code) throw const AuthFailure('코드가 틀렸거나 시간이 지났어요. 새 코드를 받아 주세요');
    this.email = email;
    signedIn = true;
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

/// 로그인한 계정에 따라 다른 가짜 서버 (진짜 앱은 RPC 하나가 지금 로그인한 계정으로 부른다)
class SwitchRpc implements RpcClient {
  SwitchRpc(this.target);
  RpcClient target;

  @override
  Future<Object?> call(String fn, [Map<String, Object?> params = const {}]) => target(fn, params);
}

class FakeServer implements RpcClient {
  FakeServer({
    Map<String, Object?>? v2Payload,
    this.selfName = '빵빵한빵디',
    List<Map<String, Object?>>? members,
    Map<String, Object?>? v3Payload,
    this.handle,
    this.displayName = '',
  }) : members = members ?? [],
       v2Payload = roundTrip(v2Payload) as Map<String, Object?>?,
       // v3 의 기본 행 (supabase-setup-v3.sql 의 default)
       v3Payload =
           roundTrip(
                 v3Payload ??
                     {
                       'schema_version': 1,
                       'collection': {'owned': [], 'wanted': [], 'items': {}, 'member_items': {}},
                       'overrides': {},
                       'series_label_overrides': {},
                     },
               )!
               as Map<String, Object?>;

  /// null = 공유 공간 없음 (get_state 가 null)
  Map<String, Object?>? v2Payload;
  int v2Revision = 3;
  String selfName;
  final List<Map<String, Object?>> members;
  bool canEdit = true;

  Map<String, Object?> v3Payload;
  int v3Revision = 7;
  String? handle;
  String displayName;

  /// 다른 기기가 v3 에 먼저 저장한 것처럼: v3 save_state 직전에 하나씩 꺼내 적용 (리비전 +1 → 40001)
  final List<void Function(Map<String, Object?> payload)> otherDeviceV3Writes = [];

  /// 이 이름들의 v3 함수는 "없음"(SQL 안 돌림)
  final Set<String> missing = {};
  bool offline = false;

  /// 세션이 죽어 anon 으로 부른 것처럼 (auth.uid() 가 null → 42501)
  bool authExpired = false;

  final List<({String fn, Map<String, Object?> params})> calls = [];

  /// v3 preferences (취향 태그 = tags)
  Map<String, Object?> preferences = {};

  /// 사진 벽 (docs/supabase-v3-photos.sql): 내가 등록한 사진 id → put_photo 인자
  final Map<String, Map<String, Object?>> myPhotos = {};

  /// get_my_photos 의 path 앞부분 (= FakeAuth 의 userId)
  String uid = 'uid:me@example.com';

  /// 기기 기록 (docs/supabase-v3-sync.sql gunpula_v3_device_state 한 줄)
  Map<String, Object?> deviceData = {};
  int deviceRevision = 0;

  /// 다른 기기가 기기 기록을 먼저 저장한 것처럼: save_device_state 직전에 하나씩 꺼내 적용 (revision +1 → 40001)
  final List<void Function(Map<String, Object?> data)> otherDeviceStateWrites = [];

  /// 친구 @아이디 → 그 친구가 보이기로 둔 사진 (id · path · kit_id …) · 태그
  final Map<String, List<Map<String, Object?>>> friendPhotos = {};
  final Map<String, List<String>> friendTags = {};

  /// 친구 @아이디 → 그 친구의 preferences (avatar · avatar_at · cover · cover_at, docs/supabase-v3-social.sql)
  final Map<String, Map<String, Object?>> friendPrefs = {};

  /// 공개 범위 (docs/supabase-v3-social.sql): 주인 @아이디 → (사진 공개, 못 보는 @아이디). 없으면 공개 · 숨김 없음
  final Map<String, ({bool public, Set<String> hidden})> privacyOf = {};

  /// 다른 사람들끼리의 친구 관계 (알 수도 있는 친구 = 친구의 친구): @아이디 → 그 사람의 친구 @아이디
  final Map<String, Set<String>> friendsOf = {};

  // 친구
  final Map<String, ({String name, Map<String, Object?> collection})> users = {};
  final Set<String> friends = {};
  final Set<String> incoming = {};
  final Set<String> outgoing = {};

  int count(String fn) => calls.where((c) => c.fn == fn).length;
  List<Map<String, Object?>> paramsOf(String fn) => [
    for (final c in calls)
      if (c.fn == fn) c.params,
  ];

  Map<String, Object?> _profile(String h) => {'handle': h, 'name': users[h]?.name ?? h, 'avatar': ''};

  Map<String, Object?> _me() => {
    'handle': handle,
    'display_name': displayName,
    'avatar': '',
    'preferences': preferences,
    'payload': v3Payload,
    'revision': v3Revision,
    'updated_at': '2026-11-01T00:00:00Z',
    'friends': [for (final h in friends) _profile(h)],
    'incoming_requests': [for (final h in incoming) _profile(h)],
    'outgoing_requests': [for (final h in outgoing) _profile(h)],
  };

  Map<String, Object?> _privacy(String owner) => {
    'public': privacyOf[owner]?.public ?? true,
    'hidden': [...?privacyOf[owner]?.hidden],
  };

  /// SQL gunpula_v3_photos_visible 과 같은 규칙: [viewer] 가 [owner] 의 사진 벽을 볼 수 있나 (친구인지는 부르는 쪽이 본다)
  bool photosVisible({required String owner, required String viewer}) {
    if (owner == viewer) return true;
    final pv = privacyOf[owner];
    return pv == null || (pv.public && !pv.hidden.contains(viewer));
  }

  /// SQL gunpula_v3_can_read_photo_object 와 같은 규칙 (친구 사이라고 보고): 프로필 사진은 늘, 나머지는 공개 범위대로
  bool canReadObject({required String owner, required String viewer, required String path}) =>
      path.split('/').elementAtOrNull(1) == 'profile' || photosVisible(owner: owner, viewer: viewer);

  /// 친구 [viewer] 가 get_friend_wall('나') 를 불렀을 때 받을 내 사진 id (서버 쪽 흉내)
  List<String> myWallAs(String viewer) => photosVisible(owner: handle ?? '', viewer: viewer) ? [...myPhotos.keys] : [];

  // ── 같이 쓰는 도감 (docs/supabase-v3-books.sql 흉내). 사람은 @아이디, 나 = [handle] ──
  final List<Map<String, Object?>> books = [];
  int _bookSeq = 0;

  /// docs/supabase-v3-book-hearts.sql 을 돌린 서버 — 사람마다 하트 · 하트 모양 (아이디 → 값)
  bool bookHearts = false;
  String get _meH => handle ?? 'me';

  Map<String, Object?> _bookClean(Object? raw, String by, {bool allowNone = false}) => {
    for (final e in (raw is Map ? raw : const {}).entries)
      if ('${e.key}'.startsWith('mz-') &&
          e.value is Map &&
          (['owned', 'liked'].contains((e.value as Map)['s']) || (allowNone && (e.value as Map)['s'] == 'none')))
        '${e.key}': {
          's': (e.value as Map)['s'],
          'by': by,
          'at': '2026-12-11T00:00:${(_bookSeq++).toString().padLeft(2, '0')}Z',
        },
  };

  static int _rank(Object? v) => switch ((v as Map?)?['s']) {
    'owned' => 2,
    'liked' => 1,
    _ => 0,
  };

  Map<String, Object?> _bookJson(Map<String, Object?> b, String me) {
    final owner = b['owner'] == me;
    final items = b['items']! as Map<String, Object?>;
    return {
      'id': b['id'],
      'kind': b['kind'],
      'status': b['status'],
      'role': owner ? 'owner' : 'partner',
      'incoming': b['status'] == 'pending' && b['partner'] == me,
      'notice': owner ? b['owner_seen'] != true : b['partner_seen'] != true,
      'ended_by_me': b['ended_by'] == me,
      'friend': _profile('${owner ? b['partner'] : b['owner']}'),
      'items': {
        for (final e in items.entries)
          e.key: {
            's': (e.value! as Map)['s'],
            'by': (e.value! as Map)['by'] == me ? 'me' : 'friend',
            'at': (e.value! as Map)['at'],
          },
      },
      'revision': b['revision'],
      if (bookHearts) ...{
        'my_hearts': (b['hearts'] as Map?)?[me] ?? const {},
        'friend_hearts': (b['hearts'] as Map?)?[owner ? b['partner'] : b['owner']] ?? const {},
        'my_heart_style': (b['styles'] as Map?)?[me] ?? const {'t': '', 'tags': {}},
        'friend_heart_style': (b['styles'] as Map?)?[owner ? b['partner'] : b['owner']] ?? const {'t': '', 'tags': {}},
      },
    };
  }

  /// 친구가 하트 모양을 바꾼 것처럼 (서버 검사는 앱 쪽 검사와 같은 규칙만 흉내)
  void bookFriendStyle(String id, String friend, Map<String, Object?> style) {
    final b = _book(id);
    b['styles'] = {...?(b['styles'] as Map<String, Object?>?), friend: style};
  }

  List<Object?> _booksOf(String me) => [
    for (final b in books.reversed)
      if ((b['owner'] == me || b['partner'] == me) &&
          (['pending', 'active'].contains(b['status']) ||
              (b['owner'] == me && b['owner_seen'] != true) ||
              (b['partner'] == me && b['partner_seen'] != true && b['status'] != 'declined')))
        _bookJson(b, me),
  ];

  Map<String, Object?> _book(Object? id) =>
      books.firstWhere((b) => b['id'] == id, orElse: () => throw const RpcException('22023', 'gunpula book not found'));

  /// 친구 [from] 이 나에게 요청을 보낸 것처럼 → 책 id
  String bookInviteFrom(String from, Map<String, Object?> items) {
    final id = 'book-${books.length + 1}';
    books.add({
      'id': id,
      'kind': 'mezastar',
      'owner': from,
      'partner': _meH,
      'status': 'pending',
      'items': _bookClean(items, from),
      'revision': 0,
      'owner_seen': true,
      'partner_seen': false,
    });
    return id;
  }

  /// 친구가 내 요청을 수락한 것처럼 (친구 표시를 합친다)
  void bookFriendRespond(String id, {required bool accept, Map<String, Object?> items = const {}}) {
    final b = _book(id);
    if (!accept) {
      b
        ..['status'] = 'declined'
        ..['owner_seen'] = false
        ..['partner_seen'] = true;
      return;
    }
    final mine = b['items']! as Map<String, Object?>;
    final theirs = _bookClean(items, '${b['partner']}');
    b['items'] = {
      ...mine,
      for (final e in theirs.entries)
        if (!mine.containsKey(e.key) || _rank(e.value) > _rank(mine[e.key])) e.key: e.value,
    };
    b
      ..['status'] = 'active'
      ..['revision'] = (b['revision']! as int) + 1
      ..['owner_seen'] = false
      ..['partner_seen'] = true;
  }

  /// 친구가 칸을 바꾼 것처럼
  void bookFriendSave(String id, String friend, Map<String, Object?> changes) {
    final b = _book(id);
    b['items'] = {...b['items']! as Map<String, Object?>, ..._bookClean(changes, friend, allowNone: true)};
    b['revision'] = (b['revision']! as int) + 1;
  }

  /// 친구가 그만둔 것처럼
  void bookFriendEnd(String id, String friend) {
    final b = _book(id);
    b
      ..['status'] = 'ended'
      ..['ended_by'] = friend;
    b['owner'] == friend ? b['partner_seen'] = false : b['owner_seen'] = false;
  }

  Map<String, Object?>? _state() => v2Payload == null
      ? null
      : {
          'workspace_id': 'ws-1',
          'workspace_name': '우리집 컬렉션',
          'invite_code': 'ABC123',
          'payload': v2Payload,
          'revision': v2Revision,
          'updated_by': selfName,
          'updated_at': '2026-11-01T00:00:00Z',
          'can_edit': canEdit,
          'role': 'owner',
          'members': [
            {'name': selfName, 'email': 'me@example.com', 'role': 'owner', 'is_self': true},
            ...members,
          ],
        };

  @override
  Future<Object?> call(String fn, [Map<String, Object?> params = const {}]) async {
    final p = roundTrip(params)! as Map<String, Object?>;
    calls.add((fn: fn, params: p));
    await Future<void>.delayed(Duration.zero);
    if (offline) throw const OfflineException('인터넷에 연결하지 못했어요');
    if (authExpired) throw const RpcException('42501', 'gunpula not signed in');
    if (missing.contains(fn)) throw RpcException('PGRST202', 'Could not find the function public.$fn');
    switch (fn) {
      case 'gunpula_v2_get_state':
        return roundTrip(_state());
      case 'gunpula_v2_save_state':
        if (v2Payload == null) throw const RpcException('42501', 'gunpula no workspace');
        if (!canEdit) throw const RpcException('42501', 'gunpula read-only workspace access');
        v2Payload = p['p_payload']! as Map<String, Object?>;
        v2Revision++;
        return roundTrip(_state());
      case 'gunpula_v3_get_me':
        return roundTrip(_me());
      case 'gunpula_v3_save_state':
        if (otherDeviceV3Writes.isNotEmpty) {
          otherDeviceV3Writes.removeAt(0)(v3Payload);
          v3Revision++;
        }
        if (p['p_base_revision'] != v3Revision) {
          throw RpcException('40001', 'gunpula revision conflict (server $v3Revision, sent ${p['p_base_revision']})');
        }
        v3Payload = p['p_payload']! as Map<String, Object?>;
        v3Revision++;
        return roundTrip(_me());
      case 'gunpula_v3_claim_handle':
        final h = '${p['p_handle']}';
        if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(h)) {
          throw const RpcException('22023', 'gunpula handle must be 3-20 chars of a-z 0-9 _');
        }
        if (users.containsKey(h)) throw const RpcException('23505', 'gunpula handle taken');
        handle = h;
        return roundTrip(_me());
      case 'gunpula_v3_update_profile':
        displayName = '${p['p_display_name'] ?? displayName}';
        if (p['p_preferences'] case final Map<String, Object?> prefs) preferences = prefs;
        return roundTrip(_me());
      case 'gunpula_v3_put_photo':
        myPhotos['${p['p_photo_id']}'] = p;
        return {'id': p['p_photo_id']};
      case 'gunpula_v3_delete_photo':
        myPhotos.remove('${p['p_photo_id']}');
        return {'id': p['p_photo_id']};
      case 'gunpula_v3_get_device_state':
        return roundTrip({'data': deviceData, 'revision': deviceRevision, 'updated_at': '2026-11-01T00:00:00Z'});
      case 'gunpula_v3_save_device_state':
        if (otherDeviceStateWrites.isNotEmpty) {
          otherDeviceStateWrites.removeAt(0)(deviceData);
          deviceRevision++;
        }
        final data = p['p_data'];
        if (data is! Map<String, Object?>) throw const RpcException('22023', 'gunpula bad device state');
        if (jsonEncode(data).length > 1048576) throw const RpcException('54000', 'gunpula device state too large');
        if ((p['p_base_revision'] ?? 0) != deviceRevision) {
          throw const RpcException('40001', 'gunpula device state changed');
        }
        deviceData = data;
        deviceRevision++;
        return {'revision': deviceRevision, 'updated_at': '2026-11-01T00:00:00Z'};
      case 'gunpula_v3_get_my_photos':
        final rows = [
          for (final e in myPhotos.entries)
            {
              'id': e.key,
              'path': '$uid/${e.key}.jpg',
              'kit_id': e.value['p_kit_id'] ?? '',
              'unit_id': e.value['p_unit_id'] ?? '',
              'watermark': e.value['p_watermark'] != false,
              'created_at': e.value['p_created_at'] ?? '2026-11-01T00:00:00Z',
            },
        ]..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
        return roundTrip(rows);
      case 'gunpula_v3_get_friend_wall':
        final h = '${p['p_handle']}';
        if (!users.containsKey(h)) throw const RpcException('22023', 'gunpula user not found');
        if (!friends.contains(h)) throw const RpcException('42501', 'gunpula not friends');
        final prefs = friendPrefs[h] ?? const {};
        return roundTrip({
          ..._profile(h),
          'photos': photosVisible(owner: h, viewer: handle ?? '') ? friendPhotos[h] ?? const [] : const [],
          'tags': friendTags[h] ?? const [],
          // social SQL 이 없으면(missing 에 'social' 이 있으면) 옛 get_friend_wall 처럼 경로를 주지 않는다
          if (!missing.contains('social')) ...{
            'avatar_path': prefs['avatar'] ?? '',
            'avatar_at': prefs['avatar_at'] ?? '',
            'cover_path': prefs['cover'] ?? '',
            'cover_at': prefs['cover_at'] ?? '',
          },
        });
      case 'gunpula_v3_get_photo_privacy':
        return roundTrip(_privacy(handle ?? ''));
      case 'gunpula_v3_set_photo_privacy':
        privacyOf[handle ?? ''] = (
          public: p['p_public'] != false,
          hidden: {for (final x in (p['p_hidden'] as List? ?? const [])) '$x'},
        );
        return roundTrip(_privacy(handle ?? ''));
      case 'gunpula_v3_suggest_friends':
        final me = handle ?? '';
        final mutual = <String, int>{};
        for (final f in friends) {
          for (final g in friendsOf[f] ?? const <String>{}) {
            if (g == me || friends.contains(g) || incoming.contains(g) || outgoing.contains(g)) continue;
            mutual[g] = (mutual[g] ?? 0) + 1;
          }
        }
        final order = mutual.keys.toList()..sort((a, b) => mutual[b]!.compareTo(mutual[a]!));
        return roundTrip([
          for (final h in order) {..._profile(h), 'mutual': mutual[h]},
        ]);
      case 'gunpula_v3_search_user':
        final h = '${p['p_handle']}';
        if (h == handle) return {..._profile(h), 'name': displayName.isEmpty ? h : displayName, 'relation': 'self'};
        if (!users.containsKey(h)) return null;
        final rel = friends.contains(h)
            ? 'friends'
            : outgoing.contains(h)
            ? 'outgoing'
            : incoming.contains(h)
            ? 'incoming'
            : 'none';
        return {..._profile(h), 'relation': rel};
      case 'gunpula_v3_request_friend':
        final h = '${p['p_handle']}';
        if (!users.containsKey(h)) throw const RpcException('22023', 'gunpula user not found');
        if (friends.contains(h)) throw const RpcException('23505', 'gunpula already friends');
        if (incoming.remove(h)) {
          friends.add(h);
        } else {
          outgoing.add(h);
        }
        return roundTrip(_me());
      case 'gunpula_v3_respond_friend':
        final h = '${p['p_handle']}';
        if (incoming.remove(h) && p['p_accept'] == true) friends.add(h);
        return roundTrip(_me());
      case 'gunpula_v3_remove_friend':
        final h = '${p['p_handle']}';
        friends.remove(h);
        outgoing.remove(h);
        incoming.remove(h);
        return roundTrip(_me());
      case 'gunpula_v3_get_friend_collection':
        final h = '${p['p_handle']}';
        final u = users[h];
        if (u == null) throw const RpcException('22023', 'gunpula user not found');
        if (!friends.contains(h)) throw const RpcException('42501', 'gunpula not friends');
        return roundTrip({..._profile(h), 'collection': u.collection, 'updated_at': '2026-10-31T09:00:00Z'});
      case 'gunpula_v3_get_books':
        return roundTrip(_booksOf(_meH));
      case 'gunpula_v3_book_invite':
        final to = '${p['p_handle']}';
        if (!users.containsKey(to)) throw const RpcException('22023', 'gunpula user not found');
        if (!friends.contains(to)) throw const RpcException('42501', 'gunpula not friends');
        final live = books.where(
          (b) =>
              ['pending', 'active'].contains(b['status']) &&
              ((b['owner'] == _meH && b['partner'] == to) || (b['owner'] == to && b['partner'] == _meH)),
        );
        if (live.isNotEmpty) {
          if (live.first['partner'] == _meH && live.first['status'] == 'pending') {
            throw const RpcException('23505', 'gunpula book request waiting for you');
          }
          throw const RpcException('23505', 'gunpula book exists');
        }
        books.add({
          'id': 'book-${books.length + 1}',
          'kind': p['p_kind'],
          'owner': _meH,
          'partner': to,
          'status': 'pending',
          'items': _bookClean(p['p_items'], _meH),
          'revision': 0,
          'owner_seen': true,
          'partner_seen': false,
        });
        return roundTrip(_booksOf(_meH));
      case 'gunpula_v3_book_respond':
        final b = _book(p['p_book']);
        if (b['partner'] != _meH || b['status'] != 'pending') {
          throw const RpcException('22023', 'gunpula book not found');
        }
        if (p['p_accept'] == true) {
          final theirs = b['items']! as Map<String, Object?>;
          final mine = _bookClean(p['p_items'], _meH);
          b['items'] = {
            ...theirs,
            for (final e in mine.entries)
              if (!theirs.containsKey(e.key) || _rank(e.value) > _rank(theirs[e.key])) e.key: e.value,
          };
          b
            ..['status'] = 'active'
            ..['revision'] = (b['revision']! as int) + 1;
        } else {
          b['status'] = 'declined';
        }
        b
          ..['owner_seen'] = false
          ..['partner_seen'] = true;
        return roundTrip(_booksOf(_meH));
      case 'gunpula_v3_book_save':
        final b = _book(p['p_book']);
        if (b['status'] != 'active') throw const RpcException('22023', 'gunpula book not active');
        b['items'] = {...b['items']! as Map<String, Object?>, ..._bookClean(p['p_changes'], _meH, allowNone: true)};
        b['revision'] = (b['revision']! as int) + 1;
        return roundTrip(_bookJson(b, _meH));
      case 'gunpula_v3_book_end':
        final b = _book(p['p_book']);
        final wasPending = b['status'] == 'pending';
        b
          ..['status'] = 'ended'
          ..['ended_by'] = _meH;
        b['owner_seen'] = b['owner'] == _meH;
        b['partner_seen'] = b['partner'] == _meH || wasPending;
        return roundTrip(_booksOf(_meH));
      case 'gunpula_v3_book_hearts' when bookHearts:
        final b = _book(p['p_book']);
        if (b['status'] != 'active') throw const RpcException('22023', 'gunpula book not active');
        b['hearts'] = {...?(b['hearts'] as Map<String, Object?>?), _meH: p['p_hearts']};
        return roundTrip(_bookJson(b, _meH));
      case 'gunpula_v3_book_heart_style' when bookHearts:
        final b = _book(p['p_book']);
        if (b['status'] != 'active') throw const RpcException('22023', 'gunpula book not active');
        final style = p['p_style'] as Map? ?? const {};
        final ok = RegExp(r'^[a-z0-9:-]{1,80}$');
        bool good(Object? v) => v is String && ok.hasMatch(v);
        b['styles'] = {
          ...?(b['styles'] as Map<String, Object?>?),
          _meH: {
            't': good(style['t']) ? style['t'] : '',
            'tags': {
              for (final e in (style['tags'] as Map? ?? const {}).entries)
                if ('${e.key}'.startsWith('mz-') && good(e.value)) '${e.key}': e.value,
            },
          },
        };
        return roundTrip(_bookJson(b, _meH));
      case 'gunpula_v3_book_seen':
        final b = _book(p['p_book']);
        if (b['owner'] == _meH) b['owner_seen'] = true;
        if (b['partner'] == _meH && b['status'] != 'pending') b['partner_seen'] = true;
        return roundTrip(_booksOf(_meH));
    }
    throw RpcException('PGRST202', 'Could not find the function public.$fn');
  }
}

/// 가짜 Storage (photos 버킷). [missingBucket] = 버킷 · 정책을 아직 안 만든 프로젝트
class FakePhotoStorage implements PhotoStorage {
  final Map<String, Uint8List> objects = {};
  bool missingBucket = false;
  bool offline = false;
  final List<String> uploads = [];

  Future<void> _check() async {
    await Future<void>.delayed(Duration.zero);
    if (offline) throw const OfflineException('인터넷에 연결하지 못했어요');
    if (missingBucket) throw const PhotoStorageException('Bucket not found', status: '404');
  }

  @override
  Future<void> upload(String path, Uint8List bytes) async {
    await _check();
    uploads.add(path);
    objects[path] = bytes;
  }

  @override
  Future<void> remove(List<String> paths) async {
    await _check();
    paths.forEach(objects.remove);
  }

  @override
  Future<Uint8List> download(String path) async {
    await _check();
    final b = objects[path];
    if (b == null) throw const PhotoStorageException('Object not found', status: '404');
    return b;
  }
}
