// 친구가 보낸 것(친구 요청 · 같이 쓰는 도감)을 휴대폰 알림으로. 푸시 서버가 없어 3시간마다 도는 뒤 확인
// (background/catalog_check_worker.dart)에 얹었다 — 그래서 늦을 수 있다. 앱을 보고 있을 때는 위 줄 띠(s_top_notice)가 보인다.
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../data/blob_store.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';
import '../sync/account.dart';
import '../sync/books_service.dart' show SharedBook;
import '../sync/friend_notices.dart';
import '../sync/friends_service.dart';
import '../sync/supabase_backend.dart';
import 'feed_rules.dart' show SystemAlert;
import 'local_notifier.dart';
import 'main_link.dart';
import 'notify_models.dart';

/// 알림을 누르면 → 홈 위 줄의 띠 (s_app_shell)
const friendsPayload = 'friends';

const friendSeenKey = 'friend_notices_seen.json';

SystemAlert friendAlertOf(FriendNotice n) => SystemAlert(
  id: stableId('friend:${n.id}'),
  channel: 'friends',
  title: n.friend.name,
  body: switch (n.kind) {
    FriendNoticeKind.friendRequest => tr('친구 요청'),
    FriendNoticeKind.bookRequest => tr('메자스타 도감 같이 쓰기'),
    FriendNoticeKind.bookAccepted => tr('메자스타 도감 · 같이 쓰는 중'),
    FriendNoticeKind.bookDeclined => tr('메자스타 도감 · 거절했어요'),
    FriendNoticeKind.bookEnded => tr('메자스타 도감 · 그만 썼어요'),
  },
  payload: friendsPayload,
);

Future<Set<String>> _readSeen() async {
  try {
    return jList(jsonDecode(await BlobStore.read(friendSeenKey) ?? '[]')).whereType<String>().toSet();
  } on FormatException {
    return {};
  }
}

/// 지금 있는 소식 중 처음 보는 것만 돌려주고 "봤음"을 지금 목록으로 바꾼다
/// (답한 요청은 빠지므로, 그 친구가 다시 보내면 또 알린다)
Future<List<FriendNotice>> takeFreshFriendNotices(List<FriendNotice> now) => BlobStore.locked(friendSeenKey, () async {
  final seen = await _readSeen();
  final ids = {for (final n in now) n.id};
  if (seen.length != ids.length || !seen.containsAll(ids)) {
    await BlobStore.write(friendSeenKey, jsonEncode(ids.toList()));
  }
  return [
    for (final n in now)
      if (!seen.contains(n.id)) n,
  ];
});

Future<bool> _enabled() async {
  final raw = await BlobStore.read(notifyConfigKey);
  try {
    return NotifyConfig.fromJson(raw == null ? null : jsonDecode(raw)).enabled;
  } on FormatException {
    return false;
  }
}

/// 앱 화면 쪽 (main.dart 가 한 번): 보고 있을 때 온 소식은 본 것으로, 뒤 확인이 부르면 새로 받아 알린다
void attachFriendAlerts(Account account) {
  bool resumed() => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  var last = '';
  account.addListener(() {
    if (!resumed() || !account.signedIn || account.friends.me == null || !account.books.loaded) return;
    final now = friendNotices(account.friends.incoming, account.books.books);
    final key = now.map((n) => n.id).join('|');
    if (key == last) return;
    last = key;
    takeFreshFriendNotices(now).ignore(); // 위 줄 띠로 보이는 중
  });
  listenForBackground(() async {
    if (resumed() || !account.signedIn) return;
    try {
      await account.friends.refresh();
      await account.books.refresh();
    } on FriendsFailure {
      return; // 오프라인 — 다음 확인에서
    }
    if (!account.signedIn || resumed()) return;
    final fresh = await takeFreshFriendNotices(friendNotices(account.friends.incoming, account.books.books));
    if (await _enabled()) await LocalNotifier.post([for (final n in fresh) friendAlertOf(n)]);
  });
}

/// 뒤 확인 쪽 — 앱이 살아 있으면 앱에게 맡기고, 꺼져 있으면 저장된 로그인으로 직접 받아 온다
Future<int> checkFriendsInBackground() async {
  if (!await _enabled()) return 0;
  if (await askMainIsolate()) return 0;
  final raw = await fetchFriendsHeadless();
  if (raw == null) return 0;
  final me = MeState.parse(raw.me);
  if (me == null) return 0;
  final fresh = await takeFreshFriendNotices(
    friendNotices(me.incoming, [for (final b in jList(raw.books)) ?SharedBook.parse(b)]),
  );
  await LocalNotifier.post([for (final n in fresh) friendAlertOf(n)], foreground: false);
  return fresh.length;
}
