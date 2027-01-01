// 하트 조각 — 하트 모음 · 도감 여러 장 고르기 · 배틀 추천 「하트」 가 같이 쓴다. 2026-12-27 주인:
// 여러 장을 한 번에 하트 단계로 · 같이 쓰는 도감이면 사람마다 다른 하트 (나 · 상대 · 둘).
import 'package:flutter/material.dart';

import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_play.dart' show mzTagOf;
import '../marks.dart';
import '../sync/account.dart';
import '../sync/books_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'u_social.dart' show FriendAvatar, MyAvatar;

/// 누구 하트
enum HeartWho { me, friend, both }

/// 상대 하트를 받는 같이 쓰는 도감 (없으면 내 하트만 — 서버 SQL 전이거나 같이 쓰지 않음)
SharedBook? heartBook(BuildContext context) => switch (AccountScope.of(context).books.activeOf(bookKindMezastar)) {
  final b? when b.heartsShared => b,
  _ => null,
};

/// 태그 id → 하트. [both] — [union] 이 false 면 둘 다 단 태그만(하트 모음), true 면 한 사람이라도(배틀 추천), 값은 합
Map<String, int> heartsFor(UserStore store, SharedBook? book, HeartWho who, {bool union = false}) {
  final mine = store.tagHearts;
  final theirs = book?.friendHearts ?? const <String, int>{};
  return switch (who) {
    HeartWho.me => mine,
    HeartWho.friend => theirs,
    HeartWho.both => {
      for (final id in {...mine.keys, ...theirs.keys})
        if (union || (mine.containsKey(id) && theirs.containsKey(id))) id: (mine[id] ?? 0) + (theirs[id] ?? 0),
    },
  };
}

/// 나 · 상대 · 둘 — 아바타. [labels] = 처음 나오는 곳(하트 모음)은 아바타 + 이름, 다른 곳은 아바타만
class HeartWhoTabs extends StatelessWidget {
  const HeartWhoTabs({super.key, required this.book, required this.who, required this.onPick, this.labels = false});
  final SharedBook book;
  final HeartWho who;
  final ValueChanged<HeartWho> onPick;
  final bool labels;

  @override
  Widget build(BuildContext context) {
    const size = 24.0;
    Widget me() => const MyAvatar(size: size, ringWidth: 1.5);
    Widget friend() => FriendAvatar(handle: book.friend.handle, name: book.friend.name, size: size);
    Widget tab(HeartWho w, Widget face, String label) {
      final on = who == w;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: InkWell(
          key: ValueKey('heart-who-${w.name}'),
          borderRadius: BorderRadius.circular(Gp.radius),
          onTap: () => onPick(w),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Gp.radius),
              border: Border.all(color: on ? Gp.accent : Colors.transparent, width: 1.5),
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  face,
                  if (labels) ...[
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: Gp.t14,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                        color: on ? Gp.ink : Gp.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      children: [
        tab(HeartWho.me, me(), tr('나')),
        tab(HeartWho.friend, friend(), book.friend.name),
        tab(
          HeartWho.both,
          SizedBox(
            width: size * 1.6,
            height: size,
            child: Stack(
              children: [
                me(),
                Positioned(left: size * 0.6, child: friend()),
              ],
            ),
          ),
          tr('공동'),
        ),
      ],
    );
  }
}

/// 여러 장 고르기 아래 줄 — ♥♥♥ · ♥♥ · ♥ · 하트 삭제. [except] = 지금 단계 (하트 모음에서는 빼고)
class HeartBulkBar extends StatelessWidget {
  const HeartBulkBar({super.key, required this.count, required this.onPick, this.except});
  final int count;
  final int? except;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.panel,
    child: SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Gp.line)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            for (var n = maxTagHearts; n >= 1; n--)
              if (n != except)
                Expanded(
                  child: IconButton(
                    key: ValueKey('heart-bulk-$n'),
                    tooltip: trf('하트 {n}', {'n': '$n'}),
                    onPressed: count == 0 ? null : () => onPick(n),
                    icon: HeartLevel(n, size: 18, compact: true),
                  ),
                ),
            Expanded(
              child: IconButton(
                key: const ValueKey('heart-bulk-0'),
                tooltip: tr('하트 삭제'),
                onPressed: count == 0 ? null : () => onPick(0),
                icon: Icon(Icons.heart_broken_outlined, color: Gp.muted),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 여러 장을 한 번에 [n] 하트로 (0 = 빼기) + 되돌리기 토스트
void applyHearts(BuildContext context, Iterable<String> ids, int n) {
  final store = Marks.read(context).store;
  final list = ids.toList();
  if (list.isEmpty) return;
  final before = {for (final id in list) id: store.tagHeart(id)};
  final ranks = {for (final id in list) id: ?store.tagHeartRank[mzTagOf(id)]};
  store.setTagHearts(list, n);
  showToast(
    context,
    n == 0
        ? trf('{count}장의 하트를 뺐어요', {'count': '${list.length}'})
        : trf('{count}장을 하트 {n}에 넣었어요', {'count': '${list.length}', 'n': '$n'}),
    onUndo: () => store.restoreTagHearts(before, ranks),
  );
}
