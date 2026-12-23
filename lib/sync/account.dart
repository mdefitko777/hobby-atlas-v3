// 계정 한 벌 — 로그인 · 동기화 · 친구를 앱 전체가 같이 본다 (MarksHost 와 같은 방식: 위쪽 InheritedNotifier).
// 화면은 AccountScope.of(context) 로 읽는다. 위에 AccountScope 가 없으면(테스트) 로그아웃 상태의 Account.instance.
library;

import 'package:flutter/widgets.dart';

import '../data/photo_files.dart';
import '../data/user_store.dart';
import '../l10n/l10n.dart';
import 'books_service.dart';
import 'device_state_sync.dart';
import 'friends_service.dart';
import 'photo_restore.dart';
import 'photo_share.dart';
import 'profile_images.dart';
import 'rpc.dart';
import 'sync_service.dart';

class Account extends ChangeNotifier {
  Account({
    required this.auth,
    required RpcClient rpc,
    PhotoStorage storage = const NoPhotoStorage(),
    UserStore? store,
    Duration debounce = const Duration(milliseconds: 700),
    Duration pollEvery = const Duration(seconds: 15),
    DateTime Function()? clock,
  }) : _rpc = rpc,
       store = store ?? UserStore.instance {
    friends = FriendsService(() => _rpc);
    books = BooksService(rpc: () => _rpc, store: this.store, debounce: debounce);
    sync = SyncService(
      auth: auth,
      rpc: () => _rpc,
      store: this.store,
      friends: friends,
      debounce: debounce,
      pollEvery: pollEvery,
      clock: clock,
    );
    photos = PhotoShareService(rpc: () => _rpc, storage: storage, auth: auth, store: this.store);
    deviceState = DeviceStateSync(
      auth: auth,
      rpc: () => _rpc,
      store: this.store,
      clock: clock,
      before: () => sync.idle,
      accountSwitched: () => sync.accountSwitched,
    );
    photoRestore = PhotoRestoreService(rpc: () => _rpc, storage: storage, auth: auth, store: this.store);
    PhotoFiles.fetchMissing = photoRestore.fetch; // 되찾은 사진 파일은 처음 볼 때 받는다
    sync.onResume = _onResume;
    profileImages = ProfileImageService(
      storage: storage,
      auth: auth,
      store: this.store,
      friends: friends,
      photos: photos,
      clock: clock,
    );
    auth.addListener(notifyListeners);
    friends.addListener(notifyListeners);
    sync.addListener(notifyListeners);
    deviceState.addListener(notifyListeners);
    photos.addListener(notifyListeners);
    profileImages.addListener(notifyListeners);
    auth.addListener(_photosOnSignIn);
    friends.addListener(_onMe);
    books.addListener(notifyListeners);
    friends.addListener(_booksTick);
  }

  DateTime? _booksAt;

  /// 친구 목록(get_me)을 받을 때마다 같이 쓰는 도감도 (10초에 한 번까지) · 로그아웃하면 비운다
  void _booksTick() {
    if (friends.me == null) {
      if (books.books.isNotEmpty) books.clear();
      _booksAt = null;
      return;
    }
    final now = DateTime.now();
    if (_booksAt != null && now.difference(_booksAt!) < const Duration(seconds: 10)) return;
    _booksAt = now;
    books.refresh().ignore();
  }

  /// 로그인하면 못 올린 사진을 올린다 (로그아웃 동안 친구에게 보이기로 둔 것) · 못 보낸 공개 범위도 ·
  /// 다시 설치한 기기면 서버의 내 사진을 되찾는다
  void _photosOnSignIn() {
    if (!auth.signedIn) {
      _restoredFor = '';
      return;
    }
    photos.sync().ignore();
    photos.pushPrivacy().ignore();
    if (_restoredFor == auth.userId) return; // 토큰을 새로 받을 때마다가 아니라 로그인마다 한 번
    _restoredFor = auth.userId;
    photoRestore.restore().ignore();
  }

  String _restoredFor = '';

  /// 앱으로 돌아왔다 → 기기 기록 · 사진 목록도 맞춘다
  void _onResume() {
    deviceState.onResume();
    photoRestore.restore().ignore();
  }

  MeState? _lastMe;

  /// 내 프로필(get_me)을 새로 받을 때마다 아바타 · 배경을 맞춘다 (할 일이 없으면 서버를 부르지 않는다)
  void _onMe() {
    final me = friends.me;
    if (me == null || identical(me, _lastMe)) return;
    _lastMe = me;
    profileImages.sync().ignore();
    _pushLocalName(me);
  }

  bool _namePushed = false;

  /// 이 기기에서만 보이던 이름 — 서버 이름이 비어 있을 때 [displayName] 이 대신 보여 주는 것 (아이디 · 메일 앞부분은 빼고)
  String get localName {
    for (final n in [sync.workspace?.selfName ?? '', store.member == 'member' ? '' : store.member]) {
      if (n.trim().isNotEmpty) return n.trim();
    }
    return '';
  }

  /// 서버 이름이 비어 있는데 이 기기엔 이름이 있으면 한 번 올린다.
  /// 2026-12-11: 내 화면엔 이름이 보여(공유 공간 · 기기 이름) 정한 줄 알았는데, 친구 목록에는 서버 이름이 비어 @아이디만 보였다
  void _pushLocalName(MeState me) {
    if (_namePushed || me.displayName.trim().isNotEmpty || me.handle.isEmpty) return;
    final name = localName;
    if (name.isEmpty) return;
    _namePushed = true;
    friends.setDisplayName(name).catchError((Object _) => _namePushed = false); // 다음 get_me 때 다시
  }

  /// 백엔드 없음 (테스트 · 설정 파일 없음) — 늘 로그아웃
  factory Account.offline() => Account(auth: NoAuth(), rpc: const NoBackendRpc());

  /// 앱 전체 하나 — main.dart 가 진짜 백엔드로 바꿔 끼운다
  static Account instance = Account.offline();

  final AuthService auth;
  final RpcClient _rpc;
  final UserStore store;
  late final FriendsService friends;

  /// 친구와 같이 쓰는 도감 (docs/supabase-v3-books.sql)
  late final BooksService books;
  late final SyncService sync;

  /// 사진 공유 (친구에게 보이기 → Storage) · 친구 사진 벽 · 공개 범위
  late final PhotoShareService photos;

  /// 아바타 · 배경 사진 (내 것 · 친구 것 기기 캐시)
  late final ProfileImageService profileImages;

  /// 기기에만 있던 기록(베이 · 도감 손으로 켜기 · 태그 · 채널 …)을 계정에 (docs/supabase-v3-sync.sql)
  late final DeviceStateSync deviceState;

  /// 다시 설치 · 다른 기기 → 서버의 내 사진을 목록에 되찾기
  late final PhotoRestoreService photoRestore;

  /// 로그인 · 기록 변경을 듣기 시작 (한 번)
  void start() {
    sync.start();
    deviceState.start();
  }

  bool get available => auth.available;
  bool get ready => auth.ready;
  bool get signedIn => auth.signedIn;
  String get email => auth.email;

  /// 관리자 계정 (설정 › 개발자 메뉴를 열 수 있다)
  bool get isAdmin => auth.isAdmin;

  /// 친구가 찾는 아이디 (아직 없으면 '')
  String get handle => friends.me?.handle ?? '';

  /// 화면에 보일 내 이름: v3 이름 → 공유 공간 이름 → 아이디 → 메일 앞부분 → '나'
  String get displayName {
    final me = friends.me;
    for (final n in [
      me?.displayName ?? '',
      sync.workspace?.selfName ?? '',
      store.member == 'member' ? '' : store.member,
      me?.handle ?? '',
      email.contains('@') ? email.substring(0, email.indexOf('@')) : '',
    ]) {
      if (n.trim().isNotEmpty) return n.trim();
    }
    return tr('나');
  }

  /// 아바타 한 글자
  String get initial {
    final n = displayName;
    return n.isEmpty ? tr('나') : String.fromCharCode(n.runes.first).toUpperCase();
  }

  /// 받은 친구 요청 수 (🔔 배지)
  int get incomingCount => signedIn ? friends.incoming.length : 0;

  /// 친구 쪽 빨간 숫자 = 받은 친구 요청 + 같이 쓰는 도감 새 소식(요청 · 수락 · 거절 · 그만둠)
  int get friendsBadge => incomingCount + (signedIn ? books.noticeCount : 0);

  Future<void> sendCode(String email) => auth.sendCode(email);
  Future<void> verifyCode(String email, String code) => auth.verifyCode(email, code);

  /// 로그아웃 — 기기의 기록은 그대로 둔다 (옛 앱과 같음)
  Future<void> signOut() async {
    await auth.signOut();
    friends.clear();
    photos.clear();
  }

  @override
  void dispose() {
    auth.removeListener(notifyListeners);
    auth.removeListener(_photosOnSignIn);
    friends.removeListener(notifyListeners);
    sync.removeListener(notifyListeners);
    deviceState.removeListener(notifyListeners);
    photos.removeListener(notifyListeners);
    friends.removeListener(_onMe);
    profileImages.removeListener(notifyListeners);
    profileImages.dispose();
    photos.dispose();
    deviceState.dispose();
    if (PhotoFiles.fetchMissing == photoRestore.fetch) PhotoFiles.fetchMissing = null;
    sync.onResume = null;
    sync.dispose();
    books.dispose();
    friends.dispose();
    super.dispose();
  }
}

/// 앱 맨 위 (main.dart 의 MaterialApp.builder)
class AccountScope extends InheritedNotifier<Account> {
  const AccountScope({super.key, required Account account, required super.child}) : super(notifier: account);

  /// 그리는 중에 — 바뀌면 다시 그려진다. 위에 없으면 Account.instance (다시 그려지지 않음)
  static Account of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier ?? Account.instance;

  /// 누를 때(콜백)에
  static Account read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AccountScope>()?.notifier ?? Account.instance;
}
