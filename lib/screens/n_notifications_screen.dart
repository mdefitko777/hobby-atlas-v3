// 화면 N: 알림 — 오른쪽 위 🔔 에서 열림
//
// ┌──────── 디자인 가이드 대응표: N 알림 ──────────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ N-1  │ 밑줄 탭 4개 + 안 읽은 수             │ 전체 · 상품(발매·예약·가격) · 예고 · 친구 │ P06 · P01     │
// │ N-2  │ 날짜 묶음 머리                       │ 오늘 · 이번 주 · 이전                   │ P08           │
// │ N-3  │ 알림 줄: 사진 · 제목 · 한 줄 · 시간 · 점 │ 안 읽음 = 굵은 제목 + 하늘색 점          │ P01 · P04     │
// │ N-4  │ 줄 누르기 → 읽음 + 이동               │ 상품 상세 · 예고 · 친구 프로필 · 친구 요청 │ P07          │
// │ N-5  │ Dismissible → 토스트(되돌리기)        │ 밀어서 지우기                           │ P03 · P05     │
// │ N-6  │ AppBar: 모두 읽음 · ⚙                │ 한 번에 읽음 · 알림 설정(K 알림 페이지)    │ P07           │
// │ N-10 │ AppBar 오른쪽 ? (HelpButton)       │ 알림 종류 아이콘 · 밀어서 지우기 · ⚙      │ P10           │
// │ N-9  │ RefreshIndicator                   │ 당겨서 새 소식 확인                      │ P10           │
// │ N-7  │ 줄 안 거절 · 수락 단추 + 바텀 시트     │ 친구 요청 응답 (Gunpula v3 respond_friend) │ P05        │
// │ N-8  │ 친구 줄 (사진 = 상품)                │ 내 좋아요가 친구 구매함에 있음 → 상품 상세 │ P01 · P09     │
// │ N-11 │ LoadingView / ErrorView / EmptyView │ 불러오는 중 · 오류 · 알림 없음           │ P01 · P09     │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 🔔 → 쌓기(push, 오른쪽에서). 줄 → 각 화면 쌓기. 요청 → 덮기(바텀 시트).
// 범위: 내 채널의 상품 + 좋아요한 상품 · PB 예약(채널과 무관) + 친구 알림. 목록은 알림함(lib/notifications),
// 읽음 · 지움은 기기에 저장된다 (NotifyStore — 🔔 숫자와 같은 값). 받은 친구 요청(계정 get_me)은 맨 위에 "수락 · 거절".
import 'package:flutter/material.dart';

import '../api.dart';
import '../data/catalog.dart';
import '../data/user_store.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/friends.dart';
import '../models.dart';
import '../sync/account.dart';
import '../sync/friends_service.dart' show FriendsFailure;
import '../notifications/notify_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'd_kit_detail_screen.dart';
import 'i_profile_screen.dart';
import 'j_announcement_screen.dart';
import 'k_notify_settings.dart';
import '../clock.dart';

/// 프로토타입의 "지금" (캘린더의 오늘과 같은 날 저녁)
DateTime get noticeNow => appNow();

void openNotifications(
  BuildContext context, {
  required List<String> myChannels,
  Loaders loaders = const Loaders(),
  NotifyStore? notify,
}) {
  openPage(context, NotificationsScreen(myChannels: myChannels, loaders: loaders, notify: notify));
}

enum _Tab { all, goods, announce, friends }

extension on NoticeType {
  _Tab get tab => switch (this) {
    NoticeType.release || NoticeType.reserve || NoticeType.price => _Tab.goods,
    NoticeType.announce => _Tab.announce,
    NoticeType.friend || NoticeType.request => _Tab.friends,
  };

  IconData get icon => switch (this) {
    NoticeType.release => Icons.today_outlined, // 예약(event_available)과 다른 모양
    NoticeType.reserve => Icons.shopping_bag_outlined,
    NoticeType.price => Icons.trending_up,
    NoticeType.announce => Icons.campaign_outlined,
    NoticeType.friend => Icons.people_outline,
    NoticeType.request => Icons.person_add_alt_1_outlined,
  };
}

/// N-10 알림 안내 — 사진 귀퉁이 아이콘 · 밀기 · ⚙. 열 때마다 만든다 (화면 언어가 바뀔 수 있다)
CoachTour get notificationsTour => CoachTour('notifications', tr('알림'), [
  CoachStep(Icons.campaign_outlined, tr('아이콘'), tr('사진 귀퉁이 아이콘으로 어떤 소식인지 알 수 있어요.'), card: true),
  CoachStep(Icons.swipe_left_outlined, tr('삭제'), tr('왼쪽으로 밀면 알림을 지울 수 있어요.'), card: true),
  CoachStep(Icons.settings_outlined, tr('알림 설정'), tr('내 채널 소식만 받거나 알림 규칙을 정할 수 있어요.')),
]);

/// N-3 알림 사진 칸 한 변
const _thumb = 52.0;

/// 🔔 를 누르기 전에 위쪽 알림의 상품 사진을 기기에 받아 둔다 — 알림 화면을 열면 바로 보이게 (머리 줄 🔔 가 부른다).
/// 사진은 알림 화면과 같이 카탈로그에서, 없으면 피드의 작은 표지 (예고 · 라이브 줄은 사진이 없다)
void prefetchNoticeImages(BuildContext context, NotifyStore store, List<String> channels) {
  final byId = Catalog.instance.byId;
  prefetchImages(context, [
    for (final r in store.visible(channels).take(16))
      if (!r.isAnnStage && !r.isLive) byId[r.kitId]?.image ?? r.thumb,
  ], size: _thumb);
}

/// "3시간 전" · "어제" · "10.16"
String noticeTime(DateTime at) => timeAgo(at, now: noticeNow);

String _groupOf(DateTime at) {
  final days = DateTime(
    noticeNow.year,
    noticeNow.month,
    noticeNow.day,
  ).difference(DateTime(at.year, at.month, at.day)).inDays;
  if (days <= 0) return '오늘';
  if (days < 7) return '이번 주';
  return '이전';
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.myChannels, this.loaders = const Loaders(), this.notify});
  final List<String> myChannels;
  final Loaders loaders;

  /// 읽음 · 지움을 적는 곳 (기본: 앱 전체 한 벌, 테스트는 NotifyStore.memory())
  final NotifyStore? notify;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  /// 처음 쓸 때(initState) 한 번 찾아 둔다 — dispose 에서 위쪽 위젯을 찾으면 안 된다
  late final NotifyStore _store = widget.notify ?? NotifyScope.read(context);
  late Future<List<AppNotice>> _future = widget.loaders.notifications(); // STATE: 알림함
  late int _rev = _store.inboxRevision;
  _Tab _tab = _Tab.all;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
    // 열 때 받은 친구 요청을 한 번 새로 (실패해도 받아 둔 것으로 보여 준다)
    final a = AccountScope.read(context);
    if (a.signedIn) {
      // 친구 컬렉션도 받아 "친구가 이미 갖고 있어요" 줄을 만든다 (N-8)
      a.friends.refresh().then(
        (_) => Future.wait([
          for (final f in a.friends.friends) a.friends.collection(f.handle).then((_) {}, onError: (Object _) {}),
        ]),
        onError: (Object _) {},
      );
    }
  }

  /// N-8 내가 좋아요한 상품을 친구가 이미 갖고 있다 → 겹쳐 사지 않게 · 같이 보기 (id `own-<아이디>-<kit_id>`)
  List<AppNotice> _overlaps(Account account) {
    if (!account.signedIn) return const [];
    final byId = Catalog.instance.byId;
    return [
      for (final o in likedOwnedByFriends(
        account.friends.collections,
        UserStore.instance.idsWith(const {CollectStatus.wanted}).toSet(),
      ))
        if (byId[o.kitId] case final k?)
          AppNotice(
            id: 'own-${o.handle}-${o.kitId}',
            type: NoticeType.friend,
            title: k.name,
            body: trf('{name}님 구매함에 있어요', {'name': o.name.isEmpty ? '@${o.handle}' : o.name}),
            image: k.image,
            at: noticeNow,
            read: false,
            kitId: k.id,
          ),
    ];
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    super.dispose();
  }

  /// 알림함이 바뀌면(백그라운드 확인 · 당겨서 새로 고침) 목록을 다시, 읽음 · 지움만 바뀌면 다시 그리기만
  void _onStore() {
    if (!mounted) return;
    setState(() {
      if (_store.inboxRevision != _rev) {
        _rev = _store.inboxRevision;
        _future = widget.loaders.notifications(); // STATE: 새 알림 → 목록 다시
      }
    });
  }

  bool _isRead(AppNotice n) => _store.isRead(n.id, fallback: n.read);

  /// 계정의 받은 친구 요청 → 알림 줄 (id 'req-<아이디>')
  List<AppNotice> _requests(Account account) => [
    if (account.signedIn)
      for (final p in account.friends.incoming)
        AppNotice(
          id: 'req-${p.handle}',
          type: NoticeType.request,
          title: trf('{name}님의 친구 요청', {'name': p.name}),
          body: trf('@{handle} · 수락하면 서로의 구매함 · 좋아요를 볼 수 있어요', {'handle': p.handle}),
          image: '',
          at: noticeNow,
          read: false,
          friend: p.handle,
        ),
  ];

  /// 받은 친구 요청이 맨 앞 + 내 채널 범위(설정 › 내 채널 소식만) + 지우지 않은 것.
  /// franchiseId 가 빈 것(좋아요 · PB 예약 · 친구)은 늘 보인다.
  List<AppNotice> _scoped(List<AppNotice> all, List<AppNotice> requests) => [
    ...requests,
    ...all.where((n) => n.franchiseId.isEmpty || !_store.config.onlyMine || widget.myChannels.contains(n.franchiseId)),
  ].where((n) => !_store.isDismissed(n.id)).toList();

  void _readAll(List<AppNotice> list) {
    final ids = [
      for (final n in list)
        if (!_isRead(n)) n.id,
    ];
    if (ids.isEmpty) return;
    _store.setRead(ids, true); // STATE: 모두 읽음 → 점 · 굵은 글씨 사라짐 · 🔔 숫자 0 (저장)
    showToast(context, trf('{n}개를 읽음으로 표시했어요', {'n': ids.length}), onUndo: () => _store.setRead(ids, false));
  }

  void _remove(AppNotice n) {
    final wasRead = _isRead(n);
    _store.setDismissed(n.id, true); // STATE: 밀어서 지우기 → 목록에서 빠짐 (저장)
    showToast(
      context,
      tr('알림을 지웠어요'),
      onUndo: () {
        _store.setDismissed(n.id, false);
        if (!wasRead) _store.setRead([n.id], false);
      },
    );
  }

  /// N-4 읽음 + 이동
  Future<void> _open(AppNotice n) async {
    _store.setRead([n.id], true); // STATE: 누름 → 읽음 (저장)
    try {
      if (n.type == NoticeType.request) return _answerRequest(n);
      if (n.kitId.isNotEmpty) {
        final kits = await widget.loaders.kitsByIds([n.kitId]);
        if (!mounted) return;
        if (kits.isNotEmpty) {
          openKitDetail(context, kits.first, loaders: widget.loaders);
        } else {
          showToast(context, tr('이 상품은 지금 카탈로그에 없어요'));
        }
      } else if (n.annId.isNotEmpty) {
        // 라이브 줄은 뒤 작업이 새 예고 파일로 만든다 — 이 기기 파일에 없으면 새 데이터를 보고 다시 찾는다
        final a = await findAnnouncement(
          widget.loaders,
          n.franchiseId,
          n.annId,
          onSlow: () {
            if (mounted) showToast(context, tr('새 데이터를 받는 중이에요 · 잠시만요'));
          },
        );
        if (mounted && a != null) openAnnouncement(context, a, loaders: widget.loaders);
      } else if (n.friend.isNotEmpty) {
        final p = await widget.loaders.profile();
        final f = p.friends.where((f) => f.handle == n.friend).firstOrNull;
        if (!mounted) return;
        if (f == null) {
          showToast(context, trf('@{handle} 님의 프로필을 찾지 못했어요', {'handle': n.friend}));
        } else {
          openFriend(context, f, loaders: widget.loaders);
        }
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message); // P09
    }
  }

  /// 계정 요청이면 서버에 답한다 (가짜 데이터 요청은 목록에서만 빠짐)
  Future<void> _respond(AppNotice n, {required bool accept}) async {
    final account = AccountScope.read(context);
    final real = n.id.startsWith('req-') && account.signedIn;
    if (!real) {
      if (accept) {
        _store.setDismissed(n.id, true);
        showToast(context, tr('친구가 됐어요 · 친구 목록에서 볼 수 있어요'));
      } else {
        _remove(n);
      }
      return;
    }
    try {
      await account.friends.respond(n.friend, accept: accept);
      if (mounted) showToast(context, accept ? tr('친구가 됐어요 · 친구 목록에서 볼 수 있어요') : tr('요청을 거절했어요'));
    } on FriendsFailure catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  /// N-7 친구 요청 응답
  void _answerRequest(AppNotice n) {
    showGpSheet<void>(
      context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(n.title, subtitle: n.body, padding: const EdgeInsets.fromLTRB(0, 0, 0, 14)),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(sheet);
                        _respond(n, accept: false);
                      },
                      child: Text(tr('거절')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(sheet);
                        _respond(n, accept: true);
                      },
                      child: Text(tr('수락')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final requests = [..._requests(account), ..._overlaps(account)]; // 요청 · 친구 컬렉션이 바뀌면 다시 그림
    return FutureBuilder<List<AppNotice>>(
      future: _future,
      builder: (context, snap) {
        final scoped = _scoped(snap.hasData ? snap.data! : const [], requests);
        final list = _tab == _Tab.all ? scoped : scoped.where((n) => n.type.tab == _tab).toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('알림')),
            actions: [
              TextButton(
                onPressed: list.any((n) => !_isRead(n)) ? () => _readAll(list) : null, // N-6
                child: Text(tr('전체 읽음')),
              ),
              IconButton(
                tooltip: tr('알림 설정'),
                onPressed: () => openNotifySettings(context, notify: _store),
                icon: const Icon(Icons.settings_outlined),
              ),
              HelpButton(tour: notificationsTour), // N-10
              const SizedBox(width: 6),
            ],
          ),
          body: switch (snap) {
            // 다시 부르는 중에는 앞 목록을 그대로 (깜빡이지 않게)
            _ when snap.hasData => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tabs(scoped),
                Expanded(
                  child: RefreshIndicator(
                    // N-9 당겨서 지금 확인
                    onRefresh: () => _store.checkNow(force: true),
                    child: _list(list),
                  ),
                ),
              ],
            ),
            _ when snap.connectionState != ConnectionState.done => const LoadingView(), // N-11
            _ => ErrorView(
              message: errorText(snap.error ?? ''), // Exception: 머리를 떼고 번역
              onRetry: () => setState(() => _future = widget.loaders.notifications()),
            ),
          },
        );
      },
    );
  }

  /// N-1 탭 + 안 읽은 수
  Widget _tabs(List<AppNotice> scoped) {
    int unread(_Tab t) => scoped.where((n) => !_isRead(n) && (t == _Tab.all || n.type.tab == t)).length;
    Widget tab(String label, _Tab t) => UnderlineTab(
      label: tr(label),
      count: unread(t) == 0 ? null : unread(t),
      selected: _tab == t,
      onTap: () => setState(() => _tab = t), // STATE: 탭 → 목록 거르기
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
      child: SingleChildScrollView(
        // 좁은 화면에서는 옆으로 밀기
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [tab('전체', _Tab.all), tab('상품', _Tab.goods), tab('예고', _Tab.announce), tab('친구', _Tab.friends)],
        ),
      ),
    );
  }

  Widget _list(List<AppNotice> list) {
    if (list.isEmpty) {
      // 당겨서 새로 고침이 되도록 스크롤 가능한 빈 화면
      return LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: box.maxHeight,
            child: EmptyView(
              // N-11 P09
              icon: Icons.notifications_none,
              message: tr('새 알림이 없어요'),
              detail: tr('내 채널 새 상품 · 좋아요한 상품 변경 · PB 예약이 여기에 모여요'),
            ),
          ),
        ),
      );
    }
    final groups = <String, List<AppNotice>>{};
    for (final n in list) {
      (groups[n.id.startsWith('req-') ? '친구 요청' : _groupOf(n.at)] ??= []).add(n);
    }
    // 한 줄씩 펼쳐 보이는 줄만 만든다 — 알림함은 300줄까지라, 친구 컬렉션을 받을 때마다 300줄을 다시 만들면
    // 여는 동안 끊겼다 (점검 2026-11-14). 묶음 머리 = String, 알림 = AppNotice
    final rows = <Object>[
      for (final e in groups.entries) ...[e.key, ...e.value],
    ];
    // 위에 새 알림이 들어오거나 하나를 밀어 지워도 각 줄(밀던 중인 줄 포함)이 제 상태를 지키게 열쇠로 자리를 찾는다
    // (children 목록은 이것을 알아서 했다)
    final at = {
      for (final (i, r) in rows.indexed)
        if (r is AppNotice) ValueKey(r.id): i,
    };
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
      itemCount: rows.length,
      findChildIndexCallback: (key) => at[key],
      itemBuilder: (context, i) {
        final row = rows[i];
        if (row is AppNotice) {
          return Dismissible(
            // N-5
            key: ValueKey(row.id),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => _remove(row),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              color: Gp.soft,
              child: Icon(Icons.delete_outline, color: Gp.danger),
            ),
            child: _NoticeRow(
              notice: row,
              read: _isRead(row),
              time: row.id.startsWith('req-') ? tr('수락 · 거절') : noticeTime(row.at),
              onTap: () => _open(row),
              // N-7b 친구 요청은 줄 안에서 바로 수락 · 거절 (2026-12-28 대개편 §14, 누르면 시트도 그대로)
              onAnswer: row.type == NoticeType.request ? (accept) => _respond(row, accept: accept) : null,
            ),
          );
        }
        // N-2 묶음 머리 (묶음 열쇠는 한국어)
        return SectionHeader(tr(row as String), padding: const EdgeInsets.fromLTRB(16, 16, 16, 6));
      },
    );
  }
}

/// N-3 알림 한 줄
class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.notice, required this.read, required this.time, required this.onTap, this.onAnswer});
  final AppNotice notice;
  final bool read;

  /// 주면 때 글 대신 거절 · 수락 단추 (true = 수락)
  final ValueChanged<bool>? onAnswer;

  /// "3시간 전" · 친구 요청은 "누르면 수락 · 거절"
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = notice;
    final person = n.type == NoticeType.request || (n.type == NoticeType.friend && n.image.isEmpty);
    final thumb = SizedBox.square(
      dimension: _thumb,
      child: person ? CircleThumb(image: '', label: n.title.characters.first, size: _thumb) : PhotoThumb(n.image),
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        color: read ? null : Gp.accent.withValues(alpha: 0.04),
        padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                thumb,
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Gp.panel,
                      border: Border.all(color: Gp.line),
                    ),
                    child: Icon(n.type.icon, size: Gp.iXS, color: Gp.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: Gp.t14, fontWeight: read ? FontWeight.w400 : FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    n.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: Gp.t12, color: Gp.muted, height: 1.35),
                  ),
                  const SizedBox(height: 4),
                  if (onAnswer case final answer?)
                    Row(
                      children: [
                        OutlinedButton(
                          key: ValueKey('notice-decline-${n.id}'),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => answer(false),
                          child: Text(tr('거절')),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: ValueKey('notice-accept-${n.id}'),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => answer(true),
                          child: Text(tr('수락')),
                        ),
                      ],
                    )
                  else
                    Text(
                      time,
                      style: TextStyle(fontSize: Gp.t11, color: Gp.faint),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedOpacity(
              opacity: read ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Gp.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
