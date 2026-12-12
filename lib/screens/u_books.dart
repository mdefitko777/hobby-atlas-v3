// 친구와 같이 쓰는 도감 — 친구 화면의 줄(빨간 점) · 설명 카드(수락 · 거절 · 취소 · 그만 쓰기) · 친구 프로필의 요청 줄.
// 데이터: lib/sync/books_service.dart (docs/supabase-v3-books.sql). 2026-12-11 주인: 요청은 친구 쪽에 빨간 점, 누르면 자세한 설명.
//
// ┌──────── 디자인 가이드 대응표: U-B 같이 쓰는 도감 ─────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ UB-1 │ BooksPanel (친구 화면, 요청 줄 아래) │ 같이 쓰는 도감 · 받은 요청 · 보낸 요청 (빨간 점 = 새 소식) │ P01 · P06 │
// │ UB-2 │ 바텀 시트 카드 (showBookCard)        │ 나 ─ 도감 ─ 친구 그림(점선 = 기다림 · 초록 = 쓰는 중) · 표시한 사람 · 단추. 규칙 글은 사용법(friendsHelp) │ P01 · P05 │
// │ UB-3 │ BookInviteRow (친구 프로필 I)        │ 「메자스타 도감 같이 쓰기」 → 같은 카드에서 요청 보내기 │ P07 │
// │ UB-4 │ 태그 시트 SoftTag (r_mezastar_screen) │ 친구가 표시한 칸 = 「{이름} 표시」         │ P01           │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' show min;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models.dart' show CollectStatus;
import '../sync/account.dart';
import '../sync/books_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_tools.dart' show MzData, TagTile, TileRow, loadMzData;
import 'u_social.dart' show FriendAvatar, MyAvatar;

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

  /// 시트 아래 단추 — 줄을 꽉 채우는 네모 (46)
  static final _btn = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size.fromHeight(46)),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gp.radius))),
  );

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
    final actions = <Widget>[
      if (b == null)
        FilledButton(
          style: _btn,
          key: const ValueKey('book-invite'),
          onPressed: _busy ? null : () => _do((s) => s.invite(handle), trf('{name}님에게 요청을 보냈어요', {'name': name})),
          child: Text(tr('요청 보내기')),
        )
      else if (b.incoming) ...[
        OutlinedButton(
          style: _btn,
          key: const ValueKey('book-decline'),
          onPressed: _busy ? null : () => _do((s) => s.respond(b, accept: false), tr('요청을 거절했어요')),
          child: Text(tr('거절')),
        ),
        FilledButton(
          style: _btn.copyWith(
            backgroundColor: WidgetStatePropertyAll(Gp.own),
            foregroundColor: const WidgetStatePropertyAll(Colors.white),
          ),
          key: const ValueKey('book-accept'),
          onPressed: _busy
              ? null
              : () => _do((s) => s.respond(b, accept: true), trf('{name}님과 같이 쓰기 시작했어요', {'name': name})),
          child: Text(tr('같이 쓰기')),
        ),
      ] else if (b.pending)
        OutlinedButton(
          style: _btn,
          key: const ValueKey('book-cancel'),
          onPressed: _busy ? null : () => _do((s) => s.end(b), tr('요청을 취소했어요')),
          child: Text(tr('요청 취소')),
        )
      else if (b.active)
        OutlinedButton(
          key: const ValueKey('book-end'),
          style: _btn.copyWith(foregroundColor: WidgetStatePropertyAll(Gp.danger)),
          onPressed: _busy ? null : () => _do((s) => s.end(b), tr('같이 쓰기를 그만뒀어요 · 표시는 그대로예요')),
          child: Text(tr('그만 쓰기')),
        )
      else
        FilledButton(style: _btn, onPressed: () => Navigator.of(context).pop(), child: Text(tr('확인'))),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Link(book: b, handle: handle, name: name),
            if (b != null && b.active) _BookTags(book: b),
            const SizedBox(height: 22),
            Row(
              children: [
                for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: a)],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 나 ─ 도감 ─ 친구: 점선 = 답 기다림, 초록 실선 + ✓ = 같이 쓰는 중, 점선 + ✕ = 거절 · 그만둠
class _Link extends StatelessWidget {
  const _Link({required this.book, required this.handle, required this.name});
  final SharedBook? book;
  final String handle, name;

  static const _size = 66.0;

  @override
  Widget build(BuildContext context) {
    final b = book;
    final on = b?.active ?? false;
    final over = b != null && !b.active && !b.pending;
    // 아바타 칸(92)이 아바타(66)보다 넓다 — 남는 만큼 선을 아바타 쪽으로 더 그어 붙인다
    Widget line({required bool left}) => Expanded(
      child: SizedBox(
        height: _size,
        child: CustomPaint(
          painter: _LinePainter(on ? Gp.own : Gp.faint, dash: !on, from: left ? -13 : 0, over: left ? 0 : 13),
        ),
      ),
    );
    Widget person(Widget avatar, String label) => SizedBox(
      width: 92,
      child: Column(
        children: [
          SizedBox.square(dimension: _size, child: avatar),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
          ),
        ],
      ),
    );
    final color = Gp.channelColor('pokemon');
    return Semantics(
      key: const ValueKey('book-status'),
      label: joinDot([tr('메자스타 도감 같이 쓰기'), if (b != null) bookStatusLine(b)]),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          person(const MyAvatar(size: _size), tr('나')),
          line(left: true),
          Padding(
            padding: const EdgeInsets.only(top: (_size - 60) / 2),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(Gp.rLarge),
                  ),
                  child: Icon(Icons.style_outlined, color: color, size: 28),
                ),
                if (on || over)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: on ? Gp.own : Gp.muted,
                        shape: BoxShape.circle,
                        border: Border.all(color: Gp.bg, width: 2),
                      ),
                      child: Icon(on ? Icons.check : Icons.close, size: 13, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          line(left: false),
          person(FriendAvatar(handle: handle, name: name, size: _size), name),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.color, {required this.dash, this.from = 0, this.over = 0});

  /// 칸 밖으로 더 긋는 길이 (왼쪽 시작 · 오른쪽 끝)
  final double from, over;
  final Color color;
  final bool dash;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = dash ? StrokeCap.butt : StrokeCap.round;
    if (!dash) return canvas.drawLine(Offset(from, y), Offset(size.width + over, y), p);
    final end = size.width + over;
    for (var x = from + 2; x < end - 2; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(min(x + 5, end), y), p);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color || old.dash != dash;
}

/// 같이 쓰는 중: 최근에 표시한 태그 그림 + 누가 표시했나 (오른쪽 아래 작은 아바타). 테두리 = 구매함 초록 · 좋아요 빨강
class _BookTags extends StatefulWidget {
  const _BookTags({required this.book});
  final SharedBook book;

  @override
  State<_BookTags> createState() => _BookTagsState();
}

class _BookTagsState extends State<_BookTags> {
  late final Future<MzData> _data = loadMzData();

  @override
  Widget build(BuildContext context) => FutureBuilder<MzData>(
    future: _data,
    builder: (context, snap) {
      final data = snap.data;
      if (data == null) return const SizedBox.shrink(); // 오프라인이면 그림만 빠진다
      final b = widget.book;
      final items = [
        for (final e in b.items.entries)
          if (e.value.status != CollectStatus.none && data.byId[e.key] != null) e,
      ]..sort((x, y) => y.value.at.compareTo(x.value.at));
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: TileRow(
          columns: 4,
          gap: 8,
          children: [
            for (final e in items.take(8))
              TagTile(
                key: ValueKey('book-tag-${e.key}'),
                card: data.byId[e.key],
                onTap: null,
                frame: (e.value.status == CollectStatus.owned ? Gp.own : Gp.danger).withValues(alpha: 0.35),
                mark: e.value.byMe
                    ? const MyAvatar(size: 22, ringWidth: 1.5)
                    : FriendAvatar(handle: b.friend.handle, name: b.friend.name, size: 22),
              ),
          ],
        ),
      );
    },
  );
}
