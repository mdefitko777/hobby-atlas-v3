// 친구 쪽 새 소식 한 벌 — 받은 친구 요청 · 같이 쓰는 도감(요청 · 수락 · 거절 · 그만둠).
// 위 줄 띠(s_top_notice)와 휴대폰 알림(notifications/friend_alerts)이 같은 목록 · 같은 id 를 쓴다.
library;

import 'books_service.dart';
import 'friends_service.dart';

enum FriendNoticeKind { friendRequest, bookRequest, bookAccepted, bookDeclined, bookEnded }

class FriendNotice {
  const FriendNotice({required this.id, required this.kind, required this.friend, this.book});

  /// 같은 소식이면 늘 같은 글자 (상태가 바뀌면 다른 소식)
  final String id;
  final FriendNoticeKind kind;
  final PublicProfile friend;
  final SharedBook? book;

  /// 그 자리에서 수락 · 거절할 것인가 (나머지는 보고 닫는다)
  bool get answerable => kind == FriendNoticeKind.friendRequest || kind == FriendNoticeKind.bookRequest;
}

List<FriendNotice> friendNotices(Iterable<PublicProfile> incoming, Iterable<SharedBook> books) => [
  for (final p in incoming) FriendNotice(id: 'req-${p.handle}', kind: FriendNoticeKind.friendRequest, friend: p),
  for (final b in books)
    if (b.notice)
      FriendNotice(
        id: 'book-${b.id}-${b.status}',
        kind: switch (b.status) {
          _ when b.incoming => FriendNoticeKind.bookRequest,
          'active' => FriendNoticeKind.bookAccepted,
          'declined' => FriendNoticeKind.bookDeclined,
          _ => FriendNoticeKind.bookEnded,
        },
        friend: b.friend,
        book: b,
      ),
];
