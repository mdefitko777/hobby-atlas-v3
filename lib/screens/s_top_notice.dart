// 화면 S 위 줄 소식 — 아바타 줄 바로 아래의 띠. 친구 요청 · 같이 쓰기 요청(그 자리에서 ✕ / ✓)과 새 버전(받기).
// 2026-12-12 주인: 친구가 보낸 것은 맨 위 사용자 줄에서 바로 보이게, 앱 업데이트도 홈 사용자 줄에 받기 알림.
//
// ┌──────── 디자인 가이드 대응표: S 위 줄 소식 ───────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                  │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ S-21 │ _FriendStrip (붉은 띠)           │ 방금 온 친구 요청 · 같이 쓰기: 아바타 + 이름 · ✕ 거절 / ✓ 수락, 누르면 자세히 │ P01 · P07 │
// │ S-22 │ PendingFriendAvatar (빨간 점)    │ 아직 답 안 한 소식 — 띠를 치운 뒤 내 아바타 옆에 남는다 │ P01 │
// │ S-23 │ _UpdateStrip (파란 띠)           │ 새 버전 · 받기 → 업데이트 시트 · 받는 중 진행 막대. ✕ 면 ⬇ 아이콘만 │ P01 · P07 │
// └────────────────────────────────────────────────────────────────────────────────┘
// 띠는 온 때부터 앱을 나갈 때까지(또는 옆으로 밀어 치울 때까지) 보이고, 다음부터는 아바타 + 빨간 점만.
import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/blob_store.dart';
import '../json_util.dart';
import '../l10n/l10n.dart';
import '../sync/account.dart';
import '../sync/books_service.dart' show BooksFailure;
import '../sync/friend_notices.dart';
import '../sync/friends_service.dart' show FriendsFailure;
import '../theme.dart';
import '../update/app_update.dart';
import '../update/update_ui.dart';
import '../widgets.dart';
import 'q_friend_sheets.dart' show showFriendRequests;
import 'u_books.dart';
import 'u_social.dart' show FriendAvatar;

/// 치운 띠를 기억한다 (기기에만). 셸이 하나 들고 네 탭의 위 줄이 같이 본다
class TopNoticeState extends ChangeNotifier {
  static const _key = 'top_notices.json';

  Set<String> _away = {};

  /// 띠를 닫은 새 버전 (빌드 번호) — 그 뒤로는 ⬇ 아이콘만
  int _updateClosed = 0;
  bool _ready = false;

  Future<void> load() async {
    try {
      final j = jMap(jsonDecode(await BlobStore.read(_key) ?? '{}'));
      _away = jList(j['away']).whereType<String>().toSet();
      _updateClosed = jInt(j['update']);
    } on Object {
      // 처음 · 깨진 파일 → 다 새것으로
    }
    _ready = true;
    notifyListeners();
  }

  void _save() {
    notifyListeners();
    BlobStore.write(_key, jsonEncode({'away': _away.toList(), 'update': _updateClosed})).ignore();
  }

  /// 띠로 보일 것 · 아바타로 남길 것
  bool isFresh(FriendNotice n) => _ready && !_away.contains(n.id);

  void putAway(Iterable<String> ids) {
    if (ids.every(_away.contains)) return;
    _away.addAll(ids); // STATE: 띠 → 아바타 + 빨간 점
    _save();
  }

  /// 지금 있는 소식만 남긴다 (답한 요청을 친구가 다시 보내면 또 띠로 뜨게)
  void keepOnly(Set<String> ids) {
    if (!_ready || _away.every(ids.contains)) return;
    _away.retainAll(ids);
    _save();
  }

  /// 휴대폰 알림을 눌러 들어왔다 → 다시 띠로
  void bringBack() {
    if (_away.isEmpty) return;
    _away.clear();
    _save();
  }

  bool showUpdate(UpdateInfo info) => _ready && info.build > _updateClosed;

  void closeUpdate(UpdateInfo info) {
    _updateClosed = info.build; // STATE: 새 버전 띠 → ⬇ 아이콘
    _save();
  }
}

List<FriendNotice> _noticesOf(BuildContext context) {
  final a = AccountScope.of(context);
  return a.signedIn ? friendNotices(a.friends.incoming, a.books.books) : const [];
}

/// 무슨 소식인지 짧게 (길게 누르면 · 화면 읽기)
String friendNoticeLabel(FriendNoticeKind k) => switch (k) {
  FriendNoticeKind.friendRequest => tr('친구 요청'),
  FriendNoticeKind.bookRequest => tr('메자스타 도감 같이 쓰기'),
  FriendNoticeKind.bookAccepted => tr('같이 쓰는 중'),
  FriendNoticeKind.bookDeclined => tr('거절했어요'),
  FriendNoticeKind.bookEnded => tr('그만 썼어요'),
};

void _openNotice(BuildContext context, FriendNotice n) =>
    n.book == null ? showFriendRequests(context) : showBookCard(context, n.book);

/// 아바타 줄 아래 띠들 (없으면 아무것도 그리지 않는다)
class TopNoticeStrips extends StatelessWidget {
  const TopNoticeStrips({super.key, required this.state, this.update});
  final TopNoticeState state;
  final AppUpdate? update;

  @override
  Widget build(BuildContext context) {
    final u = update ?? AppUpdate.instance;
    final notices = _noticesOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([state, u]),
      builder: (context, _) {
        final n = notices.where(state.isFresh).firstOrNull;
        final info = u.available;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (n != null) _FriendStrip(key: ValueKey('top-${n.id}'), notice: n, state: state),
            if (info != null && state.showUpdate(info)) _UpdateStrip(info: info, update: u, state: state),
          ],
        );
      },
    );
  }
}

/// S-22 답 안 한 소식이 남은 친구 — 내 아바타 옆 (띠가 떠 있는 동안은 숨김)
class PendingFriendAvatar extends StatelessWidget {
  const PendingFriendAvatar({super.key, required this.state});
  final TopNoticeState state;

  @override
  Widget build(BuildContext context) {
    final notices = _noticesOf(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (notices.isEmpty || notices.any(state.isFresh)) return const SizedBox.shrink();
        final n = notices.first;
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: joinDot([n.friend.name, friendNoticeLabel(n.kind)]),
            child: InkWell(
              key: const Key('top-pending'),
              customBorder: const CircleBorder(),
              onTap: () => _openNotice(context, n),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Badge(
                  smallSize: 10,
                  backgroundColor: Gp.danger,
                  child: FriendAvatar(handle: n.friend.handle, name: n.friend.name, size: 32),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 띠 한 줄 틀 — 왼쪽 그림 · 글 · 오른쪽 동그란 단추들
class _Strip extends StatelessWidget {
  const _Strip({
    required this.dismissKey,
    required this.tint,
    required this.lead,
    required this.title,
    required this.actions,
    required this.onTap,
    required this.onAway,
    this.subtitle = '',
    this.progress,
  });
  final Key dismissKey;
  final Color tint;
  final Widget lead;
  final String title, subtitle;
  final List<Widget> actions;
  final VoidCallback onTap, onAway;

  /// 받는 중 0–1
  final double? progress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 8, 8, 2),
    child: Dismissible(
      key: dismissKey,
      onDismissed: (_) => onAway(),
      child: Material(
        color: Color.alphaBlend(tint.withValues(alpha: 0.08), Gp.bg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gp.radius),
          side: BorderSide(color: tint.withValues(alpha: 0.3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
                child: Row(
                  children: [
                    lead,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                          ),
                          if (subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                            ),
                        ],
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              if (progress != null) LinearProgressIndicator(value: progress, minHeight: 3, color: tint),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 띠 오른쪽 동그란 단추 ([fill] = 채운 색, 없으면 테두리만)
class _Round extends StatelessWidget {
  const _Round({super.key, required this.icon, required this.tip, required this.onTap, this.fill});
  final IconData icon;
  final String tip;
  final VoidCallback? onTap;
  final Color? fill;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: fill ?? Gp.bg,
            shape: BoxShape.circle,
            border: fill == null ? Border.all(color: Gp.line) : null,
          ),
          child: Icon(icon, size: Gp.iM, color: fill == null ? Gp.muted : Colors.white),
        ),
      ),
    ),
  );
}

class _FriendStrip extends StatefulWidget {
  const _FriendStrip({super.key, required this.notice, required this.state});
  final FriendNotice notice;
  final TopNoticeState state;

  @override
  State<_FriendStrip> createState() => _FriendStripState();
}

class _FriendStripState extends State<_FriendStrip> {
  bool _busy = false;

  Future<void> _do(Future<void> Function(Account a) f, {String done = ''}) async {
    if (_busy) return;
    setState(() => _busy = true); // STATE: 단추 잠김
    try {
      await f(AccountScope.read(context));
      if (mounted && done.isNotEmpty) showToast(context, done);
    } on FriendsFailure catch (e) {
      if (mounted) showToast(context, e.message);
    } on BooksFailure catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false); // STATE: 단추 풀림
    }
  }

  void _answer(bool yes) {
    final n = widget.notice;
    final b = n.book;
    final name = {'name': n.friend.name};
    _do(
      (a) => b == null ? a.friends.respond(n.friend.handle, accept: yes) : a.books.respond(b, accept: yes),
      done: !yes
          ? tr('요청을 거절했어요')
          : b == null
          ? trf('{name}님과 친구가 됐어요', name)
          : trf('{name}님과 같이 쓰기 시작했어요', name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notice;
    final good = n.kind == FriendNoticeKind.bookAccepted;
    return Semantics(
      label: friendNoticeLabel(n.kind),
      child: _Strip(
        dismissKey: ValueKey('away-${n.id}'),
        tint: good ? Gp.own : Gp.danger,
        lead: _BadgedAvatar(n),
        title: n.friend.name,
        subtitle: n.answerable ? '' : friendNoticeLabel(n.kind), // 답할 것은 그림으로 충분하다 (2026-12-12 주인: 긴 글 없이)
        onTap: () => _openNotice(context, n),
        onAway: () => widget.state.putAway([n.id]),
        actions: n.answerable
            ? [
                _Round(
                  key: const Key('top-decline'),
                  icon: Icons.close,
                  tip: tr('거절'),
                  onTap: _busy ? null : () => _answer(false),
                ),
                _Round(
                  key: const Key('top-accept'),
                  icon: Icons.check,
                  tip: tr('수락'),
                  fill: Gp.own,
                  onTap: _busy ? null : () => _answer(true),
                ),
              ]
            : [
                _Round(
                  key: const Key('top-close'),
                  icon: Icons.close,
                  tip: tr('닫기'),
                  onTap: _busy ? null : () => _do((a) => a.books.seen(n.book!)),
                ),
              ],
      ),
    );
  }
}

/// 친구 아바타 + 오른쪽 아래 무슨 소식인지 (사람 = 친구 요청, 카드 = 같이 쓰는 도감)
class _BadgedAvatar extends StatelessWidget {
  const _BadgedAvatar(this.n);
  final FriendNotice n;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 46,
    child: Stack(
      children: [
        FriendAvatar(handle: n.friend.handle, name: n.friend.name, size: 42),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: Gp.bg,
              shape: BoxShape.circle,
              border: Border.all(color: Gp.line),
            ),
            child: Icon(
              n.book == null ? Icons.person_add_alt_1 : Icons.style_outlined,
              size: 12,
              color: n.book == null ? Gp.accent : Gp.channelColor('pokemon'),
            ),
          ),
        ),
      ],
    ),
  );
}

/// S-23 새 버전 — 누르면 업데이트 시트(바뀐 점 · 업데이트), 받는 동안 %
class _UpdateStrip extends StatelessWidget {
  const _UpdateStrip({required this.info, required this.update, required this.state});
  final UpdateInfo info;
  final AppUpdate update;
  final TopNoticeState state;

  @override
  Widget build(BuildContext context) {
    final p = update.progress;
    void open() => showUpdateSheet(context, info, update: update);
    return _Strip(
      dismissKey: ValueKey('away-update-${info.build}'),
      tint: Gp.accent,
      lead: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: Gp.accent.withValues(alpha: 0.14), shape: BoxShape.circle),
        child: Icon(Icons.system_update_alt, size: Gp.iL, color: Gp.accent),
      ),
      title: trf('새 버전 {v}', {'v': info.versionLabel}),
      subtitle: p == null ? info.sizeLabel : '$p%',
      progress: p == null ? null : p / 100,
      onTap: open,
      onAway: () => state.closeUpdate(info),
      actions: [
        _Round(
          key: const Key('top-update-close'),
          icon: Icons.close,
          tip: tr('닫기'),
          onTap: () => state.closeUpdate(info),
        ),
        _Round(key: const Key('top-update'), icon: Icons.download, tip: tr('업데이트'), fill: Gp.accent, onTap: open),
      ],
    );
  }
}
