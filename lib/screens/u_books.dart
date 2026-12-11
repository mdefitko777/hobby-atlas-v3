// 친구와 같이 쓰는 도감 — 친구 화면의 줄(빨간 점) · 설명 카드(수락 · 거절 · 취소 · 그만 쓰기) · 친구 프로필의 요청 줄.
// 데이터: lib/sync/books_service.dart (docs/supabase-v3-books.sql). 2026-12-11 주인: 요청은 친구 쪽에 빨간 점, 누르면 자세한 설명.
//
// ┌──────── 디자인 가이드 대응표: U-B 같이 쓰는 도감 ─────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ UB-1 │ BooksPanel (친구 화면, 요청 줄 아래) │ 같이 쓰는 도감 · 받은 요청 · 보낸 요청 (빨간 점 = 새 소식) │ P01 · P06 │
// │ UB-2 │ 바텀 시트 카드 (showBookCard)        │ 무엇을 같이 쓰나 · 합치는 법 · 그만두면 — 수락 · 거절 · 취소 · 그만 쓰기 │ P10 · P05 │
// │ UB-3 │ BookInviteRow (친구 프로필 I)        │ 「메자스타 도감 같이 쓰기」 → 같은 카드에서 요청 보내기 │ P07 │
// │ UB-4 │ 태그 시트 SoftTag (r_mezastar_screen) │ 친구가 표시한 칸 = 「{이름} 표시」         │ P01           │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../sync/account.dart';
import '../sync/books_service.dart';
import '../theme.dart';
import '../widgets.dart';

/// 그 종류 이름 (지금은 메자스타 하나)
String bookKindLabel(String kind) => tr('메자스타 도감');

/// 줄 둘째 줄 — 지금 상태 한 마디
String bookStatusLine(SharedBook b) => switch (b.status) {
  'pending' when b.incoming => tr('같이 쓰자는 요청이 왔어요'),
  'pending' => tr('답을 기다리는 중'),
  'active' when b.notice && b.mineRequest => trf('{name}님이 수락했어요 · 같이 쓰는 중', {'name': b.friend.name}),
  'active' => trf('같이 쓰는 중 · {n}칸', {'n': b.marked}),
  'declined' => trf('{name}님이 거절했어요', {'name': b.friend.name}),
  'ended' when b.endedByMe => tr('그만 썼어요'),
  'ended' => trf('{name}님이 그만 썼어요', {'name': b.friend.name}),
  _ => '',
};

/// UB-1 친구 화면 칸 — 요청 · 같이 쓰기가 하나도 없거나 서버에 없으면 그리지 않는다
class BooksPanel extends StatelessWidget {
  const BooksPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final books = AccountScope.of(context).books;
    if (books.unavailable || books.books.isEmpty) return const SizedBox.shrink();
    return SectionPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final b in books.books)
            ListTile(
              key: ValueKey('book-${b.id}'),
              leading: Badge(
                isLabelVisible: b.notice,
                backgroundColor: Gp.danger, // 새 요청 · 수락 · 거절 = 빨간 점 (친구 요청과 같은 색)
                smallSize: 9,
                child: Icon(Icons.style_outlined, color: Gp.channelColor('pokemon')),
              ),
              title: Text(trf('{book} · {name}', {'book': bookKindLabel(b.kind), 'name': b.friend.name})),
              subtitle: Text(
                bookStatusLine(b),
                style: TextStyle(fontSize: Gp.t12, color: b.notice ? Gp.danger : Gp.muted),
              ),
              trailing: Icon(Icons.chevron_right, color: Gp.faint),
              onTap: () => showBookCard(context, b),
            ),
        ],
      ),
    );
  }
}

/// UB-3 친구 프로필 줄 — 그 친구와의 요청 · 같이 쓰기가 있으면 그 상태, 없으면 요청 보내기
class BookInviteRow extends StatelessWidget {
  const BookInviteRow({super.key, required this.handle, required this.name});
  final String handle;
  final String name;

  @override
  Widget build(BuildContext context) {
    final books = AccountScope.of(context).books;
    if (books.unavailable) return const SizedBox.shrink();
    final live = books.liveWith(handle, bookKindMezastar);
    return Material(
      color: Gp.panel,
      child: ListTile(
        key: const ValueKey('profile-book'),
        contentPadding: const EdgeInsets.fromLTRB(Gp.gutter, 0, 8, 0),
        leading: Badge(
          isLabelVisible: live?.notice ?? false,
          backgroundColor: Gp.danger,
          smallSize: 9,
          child: Icon(Icons.style_outlined, size: Gp.iL, color: Gp.channelColor('pokemon')),
        ),
        title: Text(tr('메자스타 도감 같이 쓰기'), style: const TextStyle(fontSize: Gp.t16)),
        subtitle: live == null
            ? null
            : Text(
                bookStatusLine(live),
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
        trailing: Icon(Icons.chevron_right, color: Gp.faint),
        onTap: () => live != null
            ? showBookCard(context, live)
            : showBookCard(context, null, inviteHandle: handle, inviteName: name),
      ),
    );
  }
}

/// UB-2 설명 카드. [book] 이 없으면 [inviteHandle] 에게 보낼 요청 카드
Future<void> showBookCard(BuildContext context, SharedBook? book, {String inviteHandle = '', String inviteName = ''}) {
  final books = AccountScope.read(context).books;
  // 수락됨 · 거절됨 · 그만둠 알림은 카드를 열면 본 것 (받은 요청은 답해야 꺼진다)
  if (book != null && book.notice && !book.incoming) books.seen(book).ignore();
  return showGpSheet<void>(
    context,
    tall: true,
    builder: (_) => _BookCard(book: book, inviteHandle: inviteHandle, inviteName: inviteName),
  );
}

class _BookCard extends StatefulWidget {
  const _BookCard({required this.book, required this.inviteHandle, required this.inviteName});
  final SharedBook? book;
  final String inviteHandle;
  final String inviteName;

  @override
  State<_BookCard> createState() => _BookCardState();
}

class _BookCardState extends State<_BookCard> {
  bool _busy = false;

  Future<void> _do(Future<void> Function(BooksService s) f, String done) async {
    setState(() => _busy = true); // STATE: 버튼 잠김
    final books = AccountScope.read(context).books;
    try {
      await f(books);
      if (!mounted) return;
      Navigator.of(context).pop();
      showToast(context, done);
    } on BooksFailure catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false); // STATE: 버튼 풀림
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final name = b?.friend.name ?? widget.inviteName;
    final handle = b?.friend.handle ?? widget.inviteHandle;
    final points = [
      (Icons.style_outlined, tr('둘이 같은 메자스타 태그 도감에 구매함 · 좋아요를 표시해요')),
      (Icons.merge_type, tr('시작할 때 두 사람 표시를 합쳐요 — 둘 다 표시한 칸은 구매함이 남아요')),
      (Icons.history, tr('한 칸은 마지막으로 바꾼 사람 것이 남고, 친구가 표시한 칸에는 이름이 보여요')),
      (Icons.logout, tr('언제든 그만둘 수 있어요 — 그만둬도 내 기기의 표시는 그대로예요')),
    ];
    final status = b == null ? '' : bookStatusLine(b);
    final actions = <Widget>[
      if (b == null)
        FilledButton(
          key: const ValueKey('book-invite'),
          onPressed: _busy ? null : () => _do((s) => s.invite(handle), trf('{name}님에게 요청을 보냈어요', {'name': name})),
          child: Text(tr('요청 보내기')),
        )
      else if (b.incoming) ...[
        OutlinedButton(
          key: const ValueKey('book-decline'),
          onPressed: _busy ? null : () => _do((s) => s.respond(b, accept: false), tr('요청을 거절했어요')),
          child: Text(tr('거절')),
        ),
        FilledButton(
          key: const ValueKey('book-accept'),
          onPressed: _busy
              ? null
              : () => _do((s) => s.respond(b, accept: true), trf('{name}님과 같이 쓰기 시작했어요', {'name': name})),
          child: Text(tr('수락')),
        ),
      ] else if (b.pending)
        OutlinedButton(
          key: const ValueKey('book-cancel'),
          onPressed: _busy ? null : () => _do((s) => s.end(b), tr('요청을 취소했어요')),
          child: Text(tr('요청 취소')),
        )
      else if (b.active)
        OutlinedButton(
          key: const ValueKey('book-end'),
          style: OutlinedButton.styleFrom(foregroundColor: Gp.danger),
          onPressed: _busy ? null : () => _do((s) => s.end(b), tr('같이 쓰기를 그만뒀어요 · 표시는 그대로예요')),
          child: Text(tr('그만 쓰기')),
        )
      else
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('확인'))),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.style_outlined, color: Gp.channelColor('pokemon')),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('메자스타 도감 같이 쓰기'),
                    style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CircleThumb(image: '', label: name, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '@$handle',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (status.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                status,
                key: const ValueKey('book-status'),
                style: TextStyle(fontSize: Gp.t14, color: b!.notice ? Gp.danger : Gp.ink),
              ),
            ],
            const SizedBox(height: 14),
            for (final (icon, text) in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: Gp.iS, color: Gp.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(text, style: const TextStyle(fontSize: Gp.t14, height: 1.4)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 8), a],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
