// 친구와 같이 쓰는 도감 (docs/supabase-v3-books.sql) — 먼저 메자스타 태그 구매함 · 좋아요.
// 요청 → 받은 사람 친구 화면에 빨간 점 → 설명 카드에서 수락(내 표시 합치기) · 거절 → 둘 다 같은 도감에 표시.
// 한 칸에 마지막으로 바꾼 사람 것이 남고, 누가 표시했는지(나 · 친구)도 같이 받는다.
// 그만 쓰기 = 서버 줄만 끝난다 — 각자 기기의 표시는 그대로 (지우지 않는다).
//
// 맞추는 법: UserStore.bookSynced = 서버와 마지막으로 맞춘 내용. 지금 표시가 그것과 다른 칸 = 내 변경 → book_save 로 보낸다.
// 서버에서 받은 칸은 내 변경이 없는 칸만 덮는다 (안 보낸 내 변경이 이긴다 — 보내면 서버에서도 늦은 쪽).
// 함수가 없으면(SQL 안 돌림) [unavailable] — 화면이 「같이 쓰기」를 숨긴다.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/user_store.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';
import '../logic/heart_style.dart' show HeartStyleSet;
import '../models.dart' show CollectStatus;
import 'friends_service.dart' show PublicProfile;
import 'rpc.dart';

/// 같이 쓰는 도감 종류 — 지금은 메자스타 하나 (태그 id 가 mz- 로 시작)
const bookKindMezastar = 'mezastar';

bool _inKind(String kind, String tagId) => kind == bookKindMezastar && tagId.startsWith('mz-');

/// 한 칸 — 상태 · 누가 (나 · 친구) · 언제
class BookItem {
  const BookItem({required this.status, required this.byMe, this.at = ''});
  final CollectStatus status;
  final bool byMe;
  final String at;
}

class SharedBook {
  const SharedBook({
    required this.id,
    required this.kind,
    required this.status,
    required this.mineRequest,
    required this.incoming,
    required this.notice,
    required this.endedByMe,
    required this.friend,
    required this.items,
    required this.revision,
    this.myHearts,
    this.friendHearts,
    this.myStyle,
    this.friendStyle,
  });

  final String id;
  final String kind;

  /// pending · active · declined · ended
  final String status;

  /// 내가 보낸 요청에서 시작했나
  final bool mineRequest;

  /// 나에게 온 요청 (아직 답 안 함)
  final bool incoming;

  /// 빨간 점 — 새 요청 · 수락 · 거절 · 상대가 그만둠
  final bool notice;
  final bool endedByMe;
  final PublicProfile friend;
  final Map<String, BookItem> items;
  final int revision;

  /// 서버에 올린 내 하트 · 상대 하트 (태그 id → 1 ~ 3). null = 서버에 하트 칸이 없다
  /// (docs/supabase-v3-book-hearts.sql 안 돌림) — 화면은 내 하트만 보인다. 2026-12-27
  final Map<String, int>? myHearts, friendHearts;

  /// 상대 하트를 받을 수 있나
  bool get heartsShared => friendHearts != null;

  /// 서버에 올린 내 하트 모양 · 상대 하트 모양 (전체 + 태그마다). null = 서버에 모양 칸이 없다 (book-hearts SQL 이 옛것) —
  /// 상대 하트는 기본 모양으로 흐리게. 2026-12-27
  final HeartStyleSet? myStyle, friendStyle;

  /// 내 하트 모양을 올릴 수 있나
  bool get stylesShared => friendStyle != null;

  bool get active => status == 'active';
  bool get pending => status == 'pending';

  /// 이 칸을 친구가 마지막으로 표시했나 (지운 칸 · 내가 한 칸은 false)
  bool byFriend(String tagId) {
    final i = items[tagId];
    return i != null && !i.byMe && i.status != CollectStatus.none;
  }

  /// 표시가 있는 칸 수 (none 빼고)
  int get marked => items.values.where((i) => i.status != CollectStatus.none).length;

  static Map<String, int>? _hearts(Object? raw) => raw is! Map
      ? null
      : {
          for (final e in raw.entries)
            if (jInt(e.value).clamp(0, maxTagHearts) case final n when n > 0 && e.key is String) e.key as String: n,
        };

  static SharedBook? parse(Object? raw) {
    final m = jMap(raw);
    final id = jStr(m['id']);
    final friend = PublicProfile.parse(m['friend']);
    if (id.isEmpty || friend == null) return null;
    return SharedBook(
      id: id,
      kind: jStr(m['kind']),
      status: jStr(m['status']),
      mineRequest: m['role'] == 'owner',
      incoming: m['incoming'] == true,
      notice: m['notice'] == true,
      endedByMe: m['ended_by_me'] == true,
      friend: friend,
      items: {
        for (final e in jMap(m['items']).entries)
          e.key: BookItem(
            status: switch (jStr(jMap(e.value)['s'])) {
              'owned' => CollectStatus.owned,
              'liked' => CollectStatus.wanted,
              _ => CollectStatus.none,
            },
            byMe: jMap(e.value)['by'] == 'me',
            at: jStr(jMap(e.value)['at']),
          ),
      },
      revision: jInt(m['revision']),
      myHearts: _hearts(m['my_hearts']),
      friendHearts: _hearts(m['friend_hearts']),
      myStyle: HeartStyleSet.parse(m['my_heart_style']),
      friendStyle: HeartStyleSet.parse(m['friend_heart_style']),
    );
  }
}

class BooksFailure implements Exception {
  const BooksFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class BooksService extends ChangeNotifier {
  BooksService({required this.rpc, required this.store, this.debounce = const Duration(milliseconds: 900)}) {
    store.addListener(_onStore);
  }

  final RpcClient Function() rpc;
  final UserStore store;
  final Duration debounce;

  List<SharedBook> books = const [];

  /// 서버에 함수가 없다 (docs/supabase-v3-books.sql 안 돌림) — 화면은 「같이 쓰기」를 숨긴다
  bool unavailable = false;

  /// 이번 로그인에서 목록을 한 번이라도 받았나 (빈 목록 ≠ 아직 안 받음)
  bool loaded = false;

  Timer? _pushTimer, _heartTimer, _styleTimer;
  bool _applying = false;
  bool _pushing = false;

  /// 빨간 점 수 (친구 줄 · 친구 화면)
  int get noticeCount => books.where((b) => b.notice).length;

  /// 지금 같이 쓰는 그 종류 도감 (한 종류에 하나)
  SharedBook? activeOf(String kind) => books.where((b) => b.active && b.kind == kind).firstOrNull;

  /// 그 친구와의 요청 중 · 같이 쓰는 줄
  SharedBook? liveWith(String handle, String kind) =>
      books.where((b) => (b.active || b.pending) && b.kind == kind && b.friend.handle == handle).firstOrNull;

  /// 내 지금 표시 (그 종류만) — 요청 · 수락 때 처음 내용으로 보낸다
  Map<String, Object?> _myMarks(String kind) => {
    for (final id in store.tagOwned)
      if (_inKind(kind, id)) id: {'s': 'owned'},
    for (final id in store.tagLiked)
      if (_inKind(kind, id) && !store.tagOwned.contains(id)) id: {'s': 'liked'},
  };

  static String _code(CollectStatus s) => switch (s) {
    CollectStatus.owned => 'owned',
    CollectStatus.wanted => 'liked',
    _ => 'none',
  };

  Future<Object?> _call(String fn, [Map<String, Object?> params = const {}]) async {
    try {
      return await rpc()(fn, params);
    } on RpcException catch (e) {
      if (e.isMissingFunction) {
        unavailable = true;
        notifyListeners();
      }
      throw BooksFailure(_friendly(e));
    } on OfflineException catch (e) {
      throw BooksFailure(e.message);
    }
  }

  static String _friendly(RpcException e) {
    final m = e.message.toLowerCase();
    if (e.isMissingFunction) return tr('서버 설정이 아직 없어 같이 쓰기를 할 수 없어요');
    if (m.contains('waiting for you')) return tr('친구가 보낸 요청이 이미 와 있어요 — 친구 화면에서 수락해 주세요');
    if (m.contains('book exists')) return tr('이 친구와 이미 같이 쓰고 있거나 요청을 보냈어요');
    if (m.contains('not friends')) return tr('친구가 아니라서 같이 쓸 수 없어요');
    if (m.contains('book not')) return tr('이미 끝났거나 없는 요청이에요');
    return e.message;
  }

  /// 목록 다시 받기 (친구 get_me 를 받을 때마다 · 친구 화면을 열 때)
  Future<void> refresh() async {
    if (unavailable) return;
    try {
      _applyList(await _call('gunpula_v3_get_books'));
    } on BooksFailure {
      // 조용히 (오프라인 · 함수 없음) — 다음에 다시
    }
  }

  Future<void> invite(String handle, {String kind = bookKindMezastar}) async => _applyList(
    await _call('gunpula_v3_book_invite', {'p_handle': handle, 'p_kind': kind, 'p_items': _myMarks(kind)}),
  );

  Future<void> respond(SharedBook book, {required bool accept}) async => _applyList(
    await _call('gunpula_v3_book_respond', {
      'p_book': book.id,
      'p_accept': accept,
      'p_items': accept ? _myMarks(book.kind) : const <String, Object?>{},
    }),
  );

  /// 그만 쓰기 · 보낸 요청 취소 — 내 표시는 그대로
  Future<void> end(SharedBook book) async {
    await _pushNow(); // 안 보낸 내 변경부터
    _applyList(await _call('gunpula_v3_book_end', {'p_book': book.id}));
  }

  /// 알림 봤음 (수락됨 · 거절됨 · 상대가 그만둠)
  Future<void> seen(SharedBook book) async => _applyList(await _call('gunpula_v3_book_seen', {'p_book': book.id}));

  void clear() {
    _pushTimer?.cancel();
    _heartTimer?.cancel();
    _styleTimer?.cancel();
    books = const [];
    loaded = false;
    unavailable = false;
    notifyListeners();
  }

  void _applyList(Object? raw) {
    books = [for (final b in jList(raw)) ?SharedBook.parse(b)];
    loaded = true;
    unavailable = false;
    final active = activeOf(bookKindMezastar);
    if (active != null) _pull(active);
    _checkHearts();
    _checkStyle();
    notifyListeners();
  }

  /// 내 하트 (메자스타만)
  Map<String, int> get _myHearts => {
    for (final e in store.tagHearts.entries)
      if (e.key.startsWith('mz-')) e.key: e.value,
  };

  /// 서버의 내 하트가 지금과 다르면 (조금 기다렸다) 보낸다
  void _checkHearts() {
    final book = activeOf(bookKindMezastar);
    if (book == null || !book.heartsShared) return;
    if (mapEquals(book.myHearts, _myHearts)) return;
    _heartTimer?.cancel();
    _heartTimer = Timer(debounce, () => _pushHearts().ignore());
  }

  /// 내 하트 전체를 보낸다 — 실패하면 조용히 (다음 변경 · 목록 때 다시)
  Future<void> _pushHearts() async {
    final book = activeOf(bookKindMezastar);
    if (book == null || !book.heartsShared) return;
    try {
      final next = SharedBook.parse(await rpc()('gunpula_v3_book_hearts', {'p_book': book.id, 'p_hearts': _myHearts}));
      if (next == null) return;
      books = [for (final b in books) b.id == next.id ? next : b];
      notifyListeners();
    } on Object {
      // 오프라인 · 함수 없음 · 끝난 책
    }
  }

  /// 내 하트 모양 (메자스타 태그만)
  HeartStyleSet get _myStyle => HeartStyleSet(
    theme: store.heartStyle ?? '',
    tags: {
      for (final e in store.heartStyleTags.entries)
        if (e.key.startsWith('mz-')) e.key: e.value,
    },
  );

  /// 서버의 내 하트 모양이 지금과 다르면 (조금 기다렸다) 보낸다 — 하트와 같은 길
  void _checkStyle() {
    final book = activeOf(bookKindMezastar);
    if (book == null || !book.stylesShared || book.myStyle == _myStyle) return;
    _styleTimer?.cancel();
    _styleTimer = Timer(debounce, () => _pushStyle().ignore());
  }

  /// 내 하트 모양을 보낸다 — 실패하면 조용히 (다음 변경 · 목록 때 다시)
  Future<void> _pushStyle() async {
    final book = activeOf(bookKindMezastar);
    if (book == null || !book.stylesShared) return;
    try {
      final next = SharedBook.parse(
        await rpc()('gunpula_v3_book_heart_style', {'p_book': book.id, 'p_style': _myStyle.toJson()}),
      );
      if (next == null) return;
      books = [for (final b in books) b.id == next.id ? next : b];
      notifyListeners();
    } on Object {
      // 오프라인 · 함수 없음 · 끝난 책
    }
  }

  /// 지금 표시 중 맞춘 내용과 다른 칸 (그 종류만) → 새 상태
  Map<String, CollectStatus> _localChanges(String kind) {
    final synced = store.bookSynced;
    final out = <String, CollectStatus>{};
    final keys = {
      ...synced.keys,
      ...store.tagOwned.where((id) => _inKind(kind, id)),
      ...store.tagLiked.where((id) => _inKind(kind, id)),
    };
    for (final id in keys) {
      final now = store.tagStatus(id);
      final was = switch (synced[id]) {
        'owned' => CollectStatus.owned,
        'liked' => CollectStatus.wanted,
        _ => CollectStatus.none,
      };
      if (now != was) out[id] = now;
    }
    return out;
  }

  /// 서버 내용을 기기에 — 안 보낸 내 변경이 있는 칸은 건드리지 않는다
  void _pull(SharedBook book) {
    // 다른 책과 맞춘 기록이면(그만두고 새로 시작) 처음부터: 내 표시를 전부 "내 변경"으로 보지 않고, 서버 쪽을 먼저 받는다
    final fresh = store.bookSyncedId != book.id;
    final pending = fresh ? const <String, CollectStatus>{} : _localChanges(book.kind);
    _applying = true;
    try {
      for (final e in book.items.entries) {
        if (pending.containsKey(e.key) || !_inKind(book.kind, e.key)) continue;
        // 새로 시작한 책: 서버에 지운 칸(none)으로 남은 것이 내 기기의 표시를 지우지 않게 — 합치기는 서버가 이미 했다
        if (fresh && e.value.status == CollectStatus.none) continue;
        if (store.tagStatus(e.key) != e.value.status) store.setTagStatus(e.key, e.value.status);
      }
      store.setBookSynced(book.id, {
        for (final e in book.items.entries)
          if (e.value.status != CollectStatus.none) e.key: _code(e.value.status),
      });
    } finally {
      _applying = false;
    }
    if (_localChanges(book.kind).isNotEmpty) _schedulePush();
  }

  void _onStore() {
    _checkHearts();
    _checkStyle();
    if (_applying || activeOf(bookKindMezastar) == null) return;
    if (store.bookSyncedId.isEmpty) return;
    if (_localChanges(bookKindMezastar).isEmpty) return;
    _schedulePush();
  }

  void _schedulePush() {
    _pushTimer?.cancel();
    _pushTimer = Timer(debounce, () => _pushNow().ignore());
  }

  /// 바뀐 칸만 보낸다 → 서버가 합친 한 줄로 다시 맞춘다
  Future<void> _pushNow() async {
    _pushTimer?.cancel();
    final book = activeOf(bookKindMezastar);
    if (book == null || _pushing || store.bookSyncedId != book.id) return;
    final changes = _localChanges(book.kind);
    if (changes.isEmpty) return;
    _pushing = true;
    try {
      final raw = await _call('gunpula_v3_book_save', {
        'p_book': book.id,
        'p_changes': {
          for (final e in changes.entries) e.key: {'s': _code(e.value)},
        },
      });
      final next = SharedBook.parse(raw);
      if (next == null) return;
      books = [for (final b in books) b.id == next.id ? next : b];
      if (next.active) _pull(next);
      notifyListeners();
    } on BooksFailure {
      // 친구를 끊었거나 끝난 책 → 목록을 다시 받아 알림으로
      await refresh();
    } finally {
      _pushing = false;
    }
  }

  @override
  void dispose() {
    _pushTimer?.cancel();
    _heartTimer?.cancel();
    _styleTimer?.cancel();
    store.removeListener(_onStore);
    super.dispose();
  }
}
