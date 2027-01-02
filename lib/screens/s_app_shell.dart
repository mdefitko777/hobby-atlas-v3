// 화면 S: 앱 셸 — 위: 아바타 줄(아바타 · Lv · 🔍 · 🔔) → 채널 바 / 아래: 바닥에 붙은 반투명 탭 바 (홈 · 검색 · (카메라) · 캘린더 · 컬렉션)
//
// ┌──────── 디자인 가이드 대응표: S 앱 셸 ───────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                  │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ S-1  │ MyAvatar (색 고리 + 사진, 채널 바 위)  │ 서랍(M) 열기 → 머리에서 내 정보 · 좋아요 · 구매함 · 예약 · 친구 · 공유 카드 · 사용법 · 설정 │ P04 · P06 │
// │ S-2  │ BackdropFilter 바닥 탭 바       │ 반투명 하단 탭 바 (양옆 여백 없음)      │ P08           │
// │ S-3  │ 하단 탭 4개 (폰 · 반반 화면 왼쪽)      │ 홈 · 검색 · 캘린더 · 컬렉션(+도감)        │ P06 · P04     │
// │ S-4  │ 가운데 카메라 버튼              │ 찍어서 찾기 (사진 · 바코드 · 갤러리)   │ P07           │
// │ S-5  │ NavigationRail (가로 폰: 높이 <520)    │ 측면 탭 (아바타 · 🔍 / 탭 4개 / 🔔)        │ 적응형 · P04  │
// │ S-6  │ IndexedStack                    │ 탭 상태 유지                           │ P03           │
// │ S-7  │ 내 채널 목록(UserStore 에 저장)    │ 네 화면이 같이 쓰는 내 IP 채널         │ P04           │
// │ S-7b │ 고른 채널 (채널 맞춰 보기)          │ 한 탭에서 고른 채널을 네 탭이 같이 (설정에서 끄면 탭마다) │ P04 │
// │ S-9  │ 오른쪽 위 🔔 (안 읽은 수)          │ 알림 열기 · 휴대폰 알림 누르면 이동     │ P01           │
// │ S-10 │ 오른쪽 위 🔍 → 검색 덮개(B-0)       │ 어느 탭에서나 찾기 (앱 전체를 덮는 쌓기 화면) │ P04 · P07 │
// │ S-19 │ 서랍 › 사용법 (HelpPage)           │ 위 줄 · 네 탭 · 도감 · 친구 · 내 정보 아이콘 뜻을 한 쪽에 │ P10   │
// │ S-11 │ Drawer (아바타 · 홈 가장자리 밀기)     │ 서랍 (M)                               │ P07           │
// │ S-13 │ HeaderCollapse · CollapsingHeader │ 살짝(120 쯤) 내려 읽으면 채널 바가 접히고 또 살짝(120 더) 밀면 탭 줄까지, 조금이라도 올리면 · 탭을 바꾸면 두 겹 다 다시 (200ms) │ P08 │
// │ S-21 │ TopNoticeStrips (s_top_notice)   │ 아바타 줄 아래 띠: 친구 요청 · 같이 쓰기(✕ / ✓) · 새 버전 받기 │ P01 · P07 │
// │ S-22 │ PendingFriendAvatar              │ 띠를 치운 뒤: 답 안 한 친구의 아바타 + 빨간 점 │ P01          │
// │ S-12 │ SplitView(왼쪽 칸 | 오른쪽 칸)   │ 반반 화면 (폴드 · 태블릿 · 넓은 창 ≥700dp): 방금 연 화면의 맞은편 칸에 연다 │ 적응형 │
// │ S-8  │ AnimatedSlide · AnimatedPositioned │ 아래로 스크롤하면 탭 바 숨김, 카메라만 오른쪽 아래 │ P08 · P07 │
// └────────────────────────────────────────────────────────────────────────────────┘
// 전환: S-3 옆으로(탭) · S-4 덮기(bottom sheet) · S-1 덮기(Drawer → M) · S-9 쌓기(push, 넓은 화면은 방금 연 화면의 맞은편 칸) ·
//       S-10 쌓기(앱 전체를 덮는 검색 덮개, 반반 화면도 덮는다).
// S-8: X · Threads처럼 내용을 내려 읽는 동안 탭 바를 숨겨 화면을 넓히고, 카메라 버튼만 남긴다.
// S-13: 아바타 줄은 늘 고정. 손가락을 따라 접히던 머리는 어지럽다고 해서(2026-11-21 주인) 천천히 읽는 동안은 그대로 두고,
//       살짝 내려 읽으면 채널 바를, 또 살짝 밀면 탭 줄을 200ms 에 한 겹씩 접는다 (2026-11-22 주인).
// 왜 이렇게: 위 IP 줄 + 아래 화면 줄 + 도감 안 탭처럼 길을 여럿 두지 않고, 아래 탭 하나 + 화면 안 채널 바 하나.
import 'dart:async' show Timer;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../l10n/l10n.dart';
import '../api.dart';
import '../data/catalog.dart';
import '../data/user_store.dart';
import '../detail_pane.dart';
import '../channels.dart';
import '../level.dart';
import '../marks.dart';
import '../models.dart' show CollectStatus;
import '../notifications/friend_alerts.dart' show friendsPayload;
import 'guide/pokedex_guide.dart' show openPokemon;
import '../notifications/local_notifier.dart';
import '../notifications/notify_store.dart';
import '../share/share_intake.dart';
import '../sync/account.dart';
import '../sync/friend_notices.dart';
import '../theme.dart';
import '../update/update_ui.dart';
import '../widgets.dart';
import 'a_home_screen.dart';
import 'g_guide_tab.dart';
import 'b_search_screen.dart';
import 'b_category_browse.dart' show categoryBrowseTour;
import 'b_category_products.dart' show categoryProductsTour;
import 'c_channel_screen.dart' show allChannelId;
import 'd_kit_detail_screen.dart';
import 'e_camera_screen.dart';
import 'e_photo_find_screen.dart' show openShared, photoFindTour;
import 'f_collection_screen.dart';
import 'g_guide_view.dart' show guideTours;
import 'guide/work_guide_screen.dart' show WorkGuideScreen;
import 'guide/world_guide.dart' show openWorldKits;
import 'h_calendar_screen.dart';
import 'i_profile_screen.dart';
import 'j_announcement_screen.dart';
import 'm_friends_drawer.dart';
import 'n_notifications_screen.dart';
import 'r_battle_screen.dart' show BattleScreen;
import 'r_rank_screen.dart' show RankScreen;
import 'r_play_stats_screen.dart' show PlayStatsScreen;
import 'r_mezastar_screen.dart' show tagTour;
import 'r_mezastar_tools.dart' show MzToolRow;
import 'r_play_log_screen.dart' show PlayLogScreen;
import 'r_qr_wallet.dart' show QrWalletScreen;
import 'r_tag_edge.dart';
import 'r_tagstar_screen.dart' show TagstarScreen;
import 's_top_notice.dart';
import 't_bbx_battle_screen.dart' show BbxBattleScreen, BbxStatsScreen, bbxBattleTour;
import 't_bbx_builder_screen.dart' show BbxBuilderScreen, bbxBuilderTour;
import 't_bbx_camera.dart' show openBbxCamera;
import 't_bbx_tools.dart' show BbxToolRow;
import 'u_social.dart' show MyAvatar;
import 'y_whats_new.dart' show WhatsNew;
import 'y_widget_screen.dart' show widgetTour;
import '../tab_side.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.loaders = const Loaders(), this.notify});

  final Loaders loaders;

  /// 알림 한 벌 (테스트는 NotifyStore.memory())
  final NotifyStore? notify;

  @override
  State<AppShell> createState() => _AppShellState();
}

/// 하단 탭 (가운데 +는 탭이 아니라 동작)
// 2026-12-28 대개편: 홈 · 종류 · (카메라) · 도감 · 컬렉션. 검색은 위 줄 🔍 하나, 캘린더는 홈 안, 도감은 컬렉션에서 나와 제 탭.
const _tabs = <(IconData, IconData, String)>[
  (Icons.home_outlined, Icons.home, '홈'), // 새 소식 · 캘린더
  (Icons.category_outlined, Icons.category, '종류'), // 상품 둘러보기 (b_search_screen.dart 탭 모양)
  (Icons.menu_book_outlined, Icons.menu_book, '도감'), // g_guide_tab.dart
  (Icons.space_dashboard_outlined, Icons.space_dashboard, '컬렉션'), // My Page · 좋아요 · 예약 · 구매함
];

/// 아래 탭 번호 (카메라는 탭이 아니라 동작)
const _tabHome = 0, _tabGuide = 2, _tabCollection = 3;

/// 반반 화면에서 화면 전체로 볼 수 있는 탭 (기기에 기억하는 이름)
String? _fullKey(int tab) => switch (tab) {
  1 => 'type',
  _tabGuide => 'guide',
  _ => null,
};

/// 홈 안내 = 위 줄 + 홈 (처음 앱을 열 때 · 서랍 › 사용법)
// 처음 한 번: 아바타 · 레벨 · 손잡이 · 검색 · 알림 · 채널 관리 · 카메라 · 필터 (보이는 단추만, 2026-12-25 손잡이 · ≡ · 필터가 빠져 있었다)
CoachTour get homeTour => CoachTour('home', tr('홈'), [...topRowSteps, ...homeSteps], first: 8);

/// S-19 위 줄 안내 (네 탭 공통 — 홈 안내 앞에)
List<CoachStep> get topRowSteps => [
  CoachStep(
    Icons.account_circle_outlined,
    tr('아바타'),
    tr('아바타를 누르면 내 정보와 친구 그리고 설정을 열 수 있어요.'),
    target: const Key('shell-avatar'),
  ),
  CoachStep.widget(
    const LevelChip(level: 1, small: true),
    tr('수집 레벨'),
    tr('상품을 많이 모으면 레벨이 올라가요.'),
    target: const Key('shell-level'),
  ),
  // 아직 손잡이를 정하지 않은 기기에만 보이는 빨간 점 단추 (안 보이면 처음 안내에서 저절로 빠진다)
  CoachStep(
    Icons.style_outlined,
    tr('태그 도감 손잡이'),
    tr('빨간 점이 있는 이 단추를 누르면 메자스타와 베이 도감을 여는 손잡이를 켤 수 있어요.'),
    target: const Key('tag-edge-intro'),
  ),
  CoachStep(Icons.system_update_alt, tr('새 버전'), tr('새 버전이 나오면 이 아이콘이 생겨요.'), card: true),
  CoachStep.dot(Gp.danger, tr('빨간 점'), tr('친구 요청이 오면 빨간 점이 생기고 아바타를 눌러 답할 수 있어요.')),
  CoachStep(Icons.search, tr('검색'), tr('상품 이름이나 ID로 찾을 수 있어요.')),
  CoachStep(Icons.notifications_none, tr('알림'), tr('새 소식과 친구 요청을 모아 볼 수 있어요.')),
  CoachStep.widget(ChannelGlyph(), tr('채널 관리'), tr('채널을 더하거나 빼고 순서도 바꿀 수 있어요.'), target: const Key('channel-manage')),
];

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  /// 새 데이터(Catalog.version)를 받으면 탭 화면만 다시 만든다 — 셸(지금 탭 · 서랍 · 연 시트 · 오른쪽 칸)은 그대로.
  /// 탭마다 그 화면을 만든 데이터 세대. 뒤에서 알아서 받은 데이터(lastChangeQuiet)면 지금 보고 있는 탭은
  /// 떠날 때 다시 만든다 (검색어 · 스크롤 · 연 목록을 지킨다). 당겨서 새로 고침 · 지금 새로 받기는 바로.
  int _dataVersion = Catalog.instance.version;
  late final List<int> _pageGen = List.filled(_tabs.length, _dataVersion);

  /// 하단 탭 바가 보이는지 (아래로 스크롤하면 숨김)
  bool _barShown = true;

  /// S-13 채널 바를 접었나 — 네 탭이 한 벌. 탭을 바꾸거나 다른 탭으로 보내면 편다
  final _header = HeaderCollapseController();

  List<String> _myChannels = [...defaultMyChannels]; // S-7 P04 — 실제 값은 UserStore(기기 저장)에서

  /// S-7b 탭마다 고른 채널 · 채널 맞춰 보기(UserStore.channelSync, 처음 켜짐)면 네 탭이 늘 같은 값.
  /// 셸이 들고 있어 새 데이터로 탭 화면을 다시 만들어도(_pageGen) 고른 채널이 전체로 돌아가지 않는다
  final List<String> _tabChannels = List.filled(_tabs.length, allChannelId);
  bool _channelSync = true;

  /// 탭 [tab] 에서 채널을 골랐다 — 맞춰 보기면 네 탭 모두
  void _pickChannel(int tab, String id) => setState(() {
    // STATE: 고른 채널 → 네 탭(맞춰 보기) 또는 그 탭만
    if (_channelSync) {
      _tabChannels.fillRange(0, _tabChannels.length, id);
    } else {
      _tabChannels[tab] = id;
    }
  });

  /// 내 채널에서 빠진 채널을 고르고 있던 탭은 전체로
  void _dropMissingChannels() {
    for (var i = 0; i < _tabChannels.length; i++) {
      if (_tabChannels[i] != allChannelId && !_myChannels.contains(_tabChannels[i])) _tabChannels[i] = allChannelId;
    }
  }

  final _scaffold = GlobalKey<ScaffoldState>();

  /// S-21 · S-23 위 줄 소식 띠 (네 탭이 한 벌)
  final _top = TopNoticeState();
  late final AppLifecycleListener _leave;
  Account? _account;

  late final NotifyStore _notify = widget.notify ?? NotifyScope.read(context);
  UserStore? _me;

  /// 탭 묶음 (화면 모양이 바뀌어도 유지)
  final _bodyKey = GlobalKey();

  /// 반반 화면의 두 칸 — 탭 자리를 바꿔 칸이 다른 틀로 옮겨 가도 쌓인 화면이 그대로
  final _leftPaneKey = GlobalKey(), _rightPaneKey = GlobalKey();

  /// 내 정보 숫자 → 컬렉션 탭의 그 목록 (F-11)
  CollectionJump _jump = CollectionJump.myPage;
  int _jumpTick = 0;

  void _setChannels(List<String> ids) {
    setState(() {
      _myChannels = [...ids]; // STATE: 내 채널 → 네 화면의 채널 바와 목록
      _dropMissingChannels();
    });
    _me?.setMyChannels(ids); // 기기에 저장 (다음 실행 · 새 데이터를 받아 셸을 다시 만들 때도 그대로)
  }

  void _onTabSide() => setState(() {});

  @override
  void initState() {
    super.initState();
    TabPlace.notifier.addListener(_onTabSide); // 설정 › 탭 자리
    Catalog.instance.addListener(_onCatalog);
    LocalNotifier.taps.addListener(_onNotificationTap);
    _top.load().ignore();
    // 앱을 나가면 떠 있던 띠는 아바타 + 빨간 점으로 남긴다
    _leave = AppLifecycleListener(onPause: () => _top.putAway([for (final n in _friendNotices()) n.id]));
    ShareIntake.instance.incoming.addListener(_onShared);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onNotificationTap(); // 앱이 꺼져 있을 때 알림을 눌러 켰으면
      _onShared(); // 공유로 켜졌으면
      _askNotifyOnce();
      _coachTab(_tab); // 처음 켰으면 홈 안내
      askUpdateOnce(context); // 큰 업데이트면 한 번 묻기 (나중에 → ⬇ 아이콘만)
      watchUpdateOnResume(); // 켤 때 못 봤으면(오프라인) 돌아올 때 다시 ⬇ 확인
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 내 채널은 내 기록(UserStore)에 저장된다 — 처음 읽기가 끝나면 · 다른 곳에서 바뀌면 따라간다
    final me = Marks.read(context).store;
    if (!identical(me, _me)) {
      _me?.removeListener(_onUserStore);
      _me = me..addListener(_onUserStore);
      _myChannels = [...me.myChannels];
      _channelSync = me.channelSync;
    }
    final account = AccountScope.read(context);
    if (!identical(account, _account)) {
      _account?.removeListener(_onAccount);
      _account = account..addListener(_onAccount);
    }
  }

  List<FriendNotice> _friendNotices() {
    final a = _account;
    return a == null || !a.signedIn ? const [] : friendNotices(a.friends.incoming, a.books.books);
  }

  void _onAccount() {
    final a = _account!;
    // 목록을 다 받은 뒤에만 — 덜 받은 목록으로 지우면 치운 띠가 켤 때마다 다시 뜬다
    if (a.signedIn && a.friends.me != null && a.books.loaded) _top.keepOnly({for (final n in _friendNotices()) n.id});
  }

  @override
  void dispose() {
    TabPlace.notifier.removeListener(_onTabSide);
    Catalog.instance.removeListener(_onCatalog);
    LocalNotifier.taps.removeListener(_onNotificationTap);
    ShareIntake.instance.incoming.removeListener(_onShared);
    _me?.removeListener(_onUserStore);
    _account?.removeListener(_onAccount);
    _leave.dispose();
    _top.dispose();
    _header.dispose();
    super.dispose();
  }

  void _onCatalog() {
    final cat = Catalog.instance;
    if (!mounted || cat.version == _dataVersion) return;
    setState(() {
      _dataVersion = cat.version; // STATE: 새 데이터 → 탭 화면 다시 만들기 (보고 있는 탭은 뒤에서 받은 것이면 떠날 때)
      for (var i = 0; i < _pageGen.length; i++) {
        if (i != _tab || !cat.lastChangeQuiet) _pageGen[i] = _dataVersion;
      }
    });
  }

  /// 탭 바꾸기 — 떠나는 탭이 옛 데이터로 남아 있었으면 지금 다시 만든다 (보이지 않는 동안)
  void _setTab(int i) {
    if (i != _tab) {
      _pageGen[_tab] = _dataVersion;
      _header.show(); // 옮겨 간 탭은 어디까지 내려 있었는지 모른다 → 채널 바부터 보인다
    }
    _tab = i;
    _coachTab(i);
  }

  /// 네 탭은 처음 열 때 그 탭 안내 앞 몇 장 (? 가 없는 탭 — 다시 보기는 서랍 › 사용법)
  void _coachTab(int i) {
    final tour = switch (i) {
      0 => homeTour,
      1 => categoryBrowseTour(era: false),
      3 => collectionTour,
      _ => null,
    };
    if (tour == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Coach.firstRun(context, tour);
    });
  }

  void _onUserStore() {
    final me = _me!;
    if (!listEquals(me.myChannels, _myChannels)) {
      setState(() {
        _myChannels = [...me.myChannels]; // STATE: 저장된 내 채널 → 채널 바
        _dropMissingChannels();
      });
    }
    if (me.channelSync != _channelSync) {
      setState(() {
        // STATE: 채널 맞춰 보기 → 켜면 지금 탭의 채널로 네 탭을 맞춘다, 끄면 지금 그대로에서 탭마다 따로
        _channelSync = me.channelSync;
        if (_channelSync) _tabChannels.fillRange(0, _tabChannels.length, _tabChannels[_tab]);
      });
    }
  }

  /// 휴대폰 알림을 눌렀을 때: `kit:<id>` → 상품 상세, 그 밖에는 알림 화면
  Future<void> _onNotificationTap() async {
    final payload = LocalNotifier.taps.value;
    if (payload == null || !mounted) return;
    LocalNotifier.taps.value = null;
    // 친구 요청 · 같이 쓰기 → 홈 위 줄의 띠에서 바로 답한다
    if (payload == friendsPayload) {
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      _top.bringBack();
      return;
    }
    // ann:<franchise>:<예고 id> → 공식 예고 (예고 단계 알림 · 라이브 예정 · 라이브 시작 전)
    if (payload.split(':') case ['ann', final ch, final id]) {
      try {
        // 뒤 작업이 건 라이브 알림은 이 기기 예고 파일보다 새것일 수 있다 → 없으면 새 데이터를 보고 다시 찾는다
        final a = await findAnnouncement(widget.loaders, ch, id, onSlow: _toastFetching);
        if (!mounted) return;
        if (a != null) return openAnnouncement(context, a, loaders: widget.loaders);
      } on ApiException catch (e) {
        if (mounted) showToast(context, e.message);
      }
    }
    // dex:<번호> → 포켓몬 도감 (메자스타 태그가 한국에 나옴 — lib/notifications/tag_arrivals.dart)
    if (payload.split(':') case ['dex', final n] when int.tryParse(n) != null) {
      openPokemon(context, int.parse(n), loaders: widget.loaders);
      return;
    }
    final kitId = payload.startsWith('kit:') ? payload.substring(4) : '';
    if (kitId.isNotEmpty) {
      _notify.markKitRead(kitId);
      // 「새 상품」은 이 기기 목록에 아직 없을 수 있다 — 새 데이터를 받아 찾는 동안 기다린다는 것을 알려 준다
      final slow = Timer(const Duration(milliseconds: 800), _toastFetching);
      try {
        final kits = await widget.loaders.kitsByIds([kitId]);
        slow.cancel();
        if (!mounted) return;
        if (kits.isNotEmpty) {
          openKitDetail(context, kits.first, loaders: widget.loaders);
          return;
        }
      } on ApiException catch (e) {
        slow.cancel();
        if (mounted) showToast(context, e.message);
      } finally {
        slow.cancel(); // 다른 오류로 끝나도 「받는 중」이 뒤늦게 뜨지 않게
      }
    }
    if (mounted) openNotifications(context, myChannels: _myChannels, loaders: widget.loaders, notify: _notify);
  }

  void _toastFetching() {
    if (mounted) showToast(context, tr('새 데이터를 받는 중이에요 · 잠시만요'));
  }

  /// 다른 앱에서 "공유 → Hobby Atlas" 로 받은 사진 · 글 · 주소 → 사진 · 공유로 찾기 (E-8 · E-15)
  void _onShared() {
    if (!mounted) return;
    final item = ShareIntake.instance.take();
    if (item is SharedOpen) return _openTarget(item.target);
    if (item != null) openShared(context, item, loaders: widget.loaders, onGoSearch: _goSearch).ignore();
  }

  /// 홈 화면 위젯 (android HomeWidgets.kt) → 그곳. 앞에 열린 화면은 닫고 연다 (위젯을 누를 때마다 쌓이지 않게).
  /// 넓은 화면의 오른쪽 칸도 비운다 — 시트 · 카메라 뒤에 지난 화면이 남지 않게
  void _openTarget(String target) {
    // 메자스타 기능은 태그스타 화면(R-TS)으로 — 앱 화면을 닫지 않고 그 위에 (2026-12-26 주인: 배틀 추천 · QR 같이)
    if (TagstarScreen.show(context, target)) return;
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    closePanes();
    final l = widget.loaders;
    void page(Widget w) => openPage(context, w);
    switch (target) {
      case 'mz':
        _toolSheet(MzToolRow(padding: EdgeInsets.zero, onPicked: () => Navigator.pop(context)));
      case 'mz-battle':
        page(const BattleScreen());
      case 'mz-camera':
        page(const BattleScreen(startWithPhoto: true));
      case 'mz-qr':
        page(const QrWalletScreen());
      case 'mz-rank':
        page(const RankScreen());
      case 'mz-log':
        page(const PlayLogScreen());
      case 'mz-stats':
        page(const PlayStatsScreen());
      case 'bb':
        _toolSheet(BbxToolRow(loaders: l, padding: EdgeInsets.zero, onPicked: () => Navigator.pop(context)));
      case 'bb-combo':
        page(BbxBuilderScreen(loaders: l));
      case 'bb-saved':
        page(BbxBuilderScreen(loaders: l, initialTab: 1));
      case 'bb-camera':
        openBbxCamera(context, loaders: l).ignore();
      case 'bb-deck':
        page(BbxBuilderScreen(loaders: l, initialTab: 2));
      case 'bb-log':
        page(BbxBattleScreen(loaders: l));
      case 'bb-stats':
        page(BbxStatsScreen(loaders: l));
      case 'cam':
        _openAdd();
      case 'cam-camera':
        openCamera(context, CameraMode.photo, loaders: l, onGoSearch: _goSearch, channel: _addChannel);
      case 'cam-barcode':
        openCamera(context, CameraMode.barcode, loaders: l, onGoSearch: _goSearch, channel: _addChannel);
      case 'cam-album':
        openAlbum(context, loaders: l, onGoSearch: _goSearch, channel: _addChannel);
      case 'search':
        _goSearch();
    }
  }

  /// 1×1 위젯: 그 묶음의 도구 줄만 아래 시트로 (손잡이 판의 줄과 같은 것)
  void _toolSheet(Widget row) => showGpSheet<void>(
    context,
    builder: (sheet) => SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 16), child: row),
    ),
  );

  /// 지금 탭의 채널 = 사진으로 찾기의 생김새 후보 기본 칩 (전체면 칩도 전체)
  String? get _addChannel {
    final tabChannel = _tabChannels[_tab];
    return tabChannel == allChannelId ? null : tabChannel;
  }

  /// 처음 실행 때 한 번: 알림 권한(안드로이드 13+)
  Future<void> _askNotifyOnce() => _notify.askPermissionOnce();

  /// S-10 검색 덮개 (위 줄 🔍 · 컬렉션 빈 화면 · 카메라 결과의 "이름으로 검색" · 공유) — 지금 탭의 채널에서 찾는다
  /// B-26 탭마다 지금 범위 (종류 = 고른 분류, 도감 = 그 채널 도감, 컬렉션 = 내 것) — 🔍 가 이 범위로 연다
  final _scopes = List<SearchScope?>.filled(_tabs.length, null);

  SearchScope? get _scopeNow {
    if (_tab == _tabCollection) {
      final store = Marks.read(context).store;
      return SearchScope(
        label: tr('내 것'),
        icon: Icons.person_outline,
        test: (k) => switch (store.statusOf(k.id)) {
          CollectStatus.owned || CollectStatus.wanted => true,
          _ => false,
        },
      );
    }
    return _scopes[_tab];
  }

  void _goSearch() {
    final tab = _tab;
    openSearch(
      scope: _scopeNow,
      context,
      channel: _tabChannels[tab],
      onChannelChanged: (id) => _pickChannel(tab, id),
      onMyChannelsChanged: _setChannels,
      onCamera: _openAdd,
      loaders: widget.loaders,
    );
  }

  /// S-19 사용법 — 위 줄 · 네 탭 · 도감 · 친구 · 내 정보의 도움말을 한 쪽에 (탭 · 서랍 · 내 정보의 ? 를 모았다)
  void _openHelp() => openPage(
    context,
    HelpPage(
      tours: [
        homeTour,
        searchTour,
        categoryBrowseTour(era: false),
        categoryBrowseTour(era: true),
        calendarTour,
        collectionTour,
        ...guideTours(),
        categoryProductsTour(groupByUnit: true),
        detailTour,
        photoFindTour(),
        tagTour(tr('메자스타')),
        bbxBuilderTour(),
        bbxBattleTour,
        friendsTour,
        profileTour,
        notificationsTour,
        levelTour,
        widgetTour,
      ],
    ),
  );

  void _openAdd() {
    final channel = _addChannel;
    showGpSheet<void>(
      // S-4 P07
      context,
      builder: (sheet) => AddSheet(
        onPick: (pick) {
          Navigator.pop(sheet);
          if (!mounted) return;
          switch (pick) {
            case 'photo':
              openCamera(context, CameraMode.photo, loaders: widget.loaders, onGoSearch: _goSearch, channel: channel);
            case 'barcode':
              openCamera(context, CameraMode.barcode, loaders: widget.loaders, onGoSearch: _goSearch, channel: channel);
            default:
              openAlbum(context, loaders: widget.loaders, onGoSearch: _goSearch, channel: channel);
          }
        },
      ),
    );
  }

  /// 내 정보 숫자 · 홈 내 보드 · Lv → 컬렉션 탭 + 그 목록(좋아요 · 구매함 · 도감)
  void _jumpTo(CollectionJump j) {
    closeLeftPane(); // 넓은 화면: 왼쪽 칸에 쌓인 화면을 걷어 컬렉션 탭이 보이게
    setState(() {
      final tab = j == CollectionJump.guide ? _tabGuide : _tabCollection;
      _setTab(tab); // STATE: 컬렉션 탭 + 그 목록 (도감 = 아래 탭 도감)
      // 내 정보 숫자는 모든 채널을 센다 → 컬렉션은 전체로 (맞춰 보기면 네 탭 모두)
      if (_channelSync) {
        _tabChannels.fillRange(0, _tabChannels.length, allChannelId);
      } else {
        _tabChannels[tab] = allChannelId;
      }
      _jump = j;
      _jumpTick++;
      _barShown = true;
      _header.show();
    });
  }

  void _openProfile() => openProfile(
    // S-1 → I 내 정보
    context,
    loaders: widget.loaders,
    myChannels: _myChannels,
    onJump: _jumpTo,
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // 가로로 눕힌 폰(높이가 낮음) → 측면 탭: 위 아바타 줄과 아래 탭 바를 빼서 내용 높이를 확보
    final shortLandscape = size.width > size.height && size.height < 520;
    final wide = shortLandscape;
    // 폴드 펼침 · 태블릿 · 넓은 창 → 반반 화면 (QQ 처럼, S-12)
    final twoPane = !shortLandscape && size.width >= twoPaneBreakpoint;
    // 넓은 화면 탭 자리 (설정 › 탭 자리): 옆이면 위 줄(아바타 · 검색 · 알림)도 탭 띠로 옮긴다
    final store = Marks.of(context).store;
    final side = twoPane ? TabPlace.side : TabSide.bottom;
    final railed = side.rail;
    final account = AccountScope.of(context); // 이름 첫 글자 · 친구 요청 수
    // S-1 P04 아바타 → 서랍(M). 서랍 머리를 한 번 더 누르면 내 정보(I)
    final avatar = ValueListenableBuilder<bool>(
      // 새 기능을 아직 안 읽었으면 파란 점 — 서랍 › 새 기능 줄에도 같은 점
      valueListenable: WhatsNew.unseen,
      builder: (context, unseen, child) =>
          Badge(isLabelVisible: unseen, smallSize: 9, backgroundColor: Gp.accent, child: child),
      child: MyAvatar(
        key: const Key('shell-avatar'), // 안내 동그라미 자리
        // 아바타 사진(I-3)이 있으면 사진, 없으면 첫 글자
        fallback: 'A',
        size: 34,
        ringWidth: 2,
        tooltip: tr('내 정보'),
        onTap: () => _scaffold.currentState?.openDrawer(),
      ),
    );
    final search = IconButton(
      // S-10 검색 덮개 (어느 탭에서나)
      key: const ValueKey('top-search'),
      tooltip: tr('검색'),
      onPressed: _goSearch,
      icon: Icon(Icons.search, color: Gp.ink),
    );
    final bell = IconButton(
      // S-9 알림 (N)
      tooltip: tr('알림'),
      onPressed: () =>
          openNotifications(context, myChannels: _myChannels, loaders: widget.loaders, notify: _notify), // N
      icon: ListenableBuilder(
        listenable: _notify,
        builder: (context, _) {
          // 안 읽은 알림 + 받은 친구 요청 · 같이 쓰는 도감 새 소식
          final unread = _notify.unreadCount(_myChannels) + account.friendsBadge;
          prefetchNoticeImages(context, _notify, _myChannels); // 🔔 를 누르면 위쪽 알림 사진이 바로 보이게
          return Badge(
            isLabelVisible: unread > 0,
            backgroundColor: Gp.accent, // 안 읽은 알림 수 = 브랜드 색
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: Icon(Icons.notifications_none, color: Gp.ink),
          );
        },
      ),
    );
    // 새 빌드가 있을 때만 ⬇ (S-23 띠가 떠 있는 동안은 띠가 대신)
    final updateIcon = ListenableBuilder(
      listenable: _top,
      builder: (context, _) => UpdateButton(hideWhen: _top.showUpdate),
    );
    // 위 줄 (늘 고정 — 채널 바만 S-13 으로 접힌다). ⚙ · ? 는 서랍(설정 · 사용법)으로
    final topRow = Row(
      children: [
        avatar,
        const SizedBox(width: 6),
        KeyedSubtree(
          key: const Key('shell-level'), // 안내 동그라미 자리
          child: LevelButton(
            key: ValueKey(_dataVersion), // 새 데이터면 다시 센다
            loaders: widget.loaders,
            // 레벨 시트의 작품 칸 → 그 도감 (건담 = 작품 도감, 그 밖 = 그 세대 · 작품 상품)
            onOpen: (context, s) {
              if (s.work case final w?) {
                openPage(context, WorkGuideScreen(work: w, loaders: widget.loaders));
              } else if (s.world case final w?) {
                openWorldKits(context, w, widget.loaders);
              }
            },
          ),
        ),
        PendingFriendAvatar(state: _top), // S-22 답 안 한 친구 소식 (빨간 점)
        const Spacer(),
        updateIcon,
        const TagEdgeIntroButton(), // R-12b 포켓몬 채널 · 아직 안 고름 → 빨간 점 단추
        search,
        bell,
      ],
    );
    // 아바타 줄 + 그 아래 소식 띠 (친구 요청 · 새 버전) — 없으면 아바타 줄만
    final header = railed
        ? TopNoticeStrips(state: _top) // 위 줄은 옆 탭 띠에
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              topRow,
              TopNoticeStrips(state: _top),
            ],
          );
    Widget page(int i) => switch (i) {
      _tabHome => HomeScreen(
        // A (새 소식 · 캘린더)
        key: ValueKey((0, _pageGen[0])),
        leading: wide ? null : header,
        myChannels: _myChannels,
        onMyChannelsChanged: _setChannels,
        channel: _tabChannels[0],
        onChannelChanged: (id) => _pickChannel(0, id),
        loaders: widget.loaders,
      ),
      _tabGuide => GuideTabScreen(
        // G0
        key: ValueKey((2, _pageGen[2])),
        leading: wide ? null : header,
        myChannels: _myChannels,
        onMyChannelsChanged: _setChannels,
        channel: _tabChannels[2],
        onChannelChanged: (id) => _pickChannel(2, id),
        onScope: (sc) => _scopes[_tabGuide] = sc, // B-26
        loaders: widget.loaders,
      ),
      _tabCollection => CollectionScreen(
        // F (My Page · 좋아요 · 예약 · 구매함)
        key: ValueKey((3, _pageGen[3])),
        leading: wide ? null : header,
        myChannels: _myChannels,
        onMyChannelsChanged: _setChannels,
        channel: _tabChannels[3],
        onChannelChanged: (id) => _pickChannel(3, id),
        onGoSearch: _goSearch,
        onGuide: () => _jumpTo(CollectionJump.guide),
        loaders: widget.loaders,
        jump: _jump,
        jumpTick: _jumpTick,
      ),
      _ => SearchScreen(
        // B 종류 (둘러보기)
        key: ValueKey((1, _pageGen[1])),
        leading: wide ? null : header,
        myChannels: _myChannels,
        onMyChannelsChanged: _setChannels,
        channel: _tabChannels[1],
        onChannelChanged: (id) => _pickChannel(1, id),
        onScope: (sc) => _scopes[1] = sc, // B-26 그리기만 바꾸지 않는다 (🔍 를 누를 때 읽는다)
        onCamera: _openAdd,
        loaders: widget.loaders,
      ),
    };
    // 화면 모양이 바뀌어도(폴드 접기/펴기) 탭들의 상태가 그대로 옮겨 가게 GlobalKey
    final body = KeyedSubtree(
      key: _bodyKey,
      child: HeaderCollapse(
        // S-13 네 탭 채널 바 접기 한 벌 (화면 모양이 바뀌어도 접힌 상태가 그대로 가게 _bodyKey 안)
        controller: _header,
        child: IndexedStack(
          // S-6 P03
          index: _tab,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              // 뒤에 살아 있는 탭의 스크롤 알림은 막는다 — 채널 바가 접히면 그 탭들도 크기가 바뀌어
              // "스크롤할 게 없음" 알림을 보내 탭 바 · 채널 바를 도로 꺼내 버린다
              NotificationListener<Notification>(
                onNotification: (n) => i != _tab && (n is ScrollNotification || n is ScrollMetricsNotification),
                child: PaneFullScope(
                  // S-12b 도감 · 종류만 — 반반 화면일 때 줄 끝에 ▯ 단추가 생긴다
                  full: twoPane && _fullKey(i) != null ? store.paneFull.contains(_fullKey(i)) : null,
                  onToggle: () => store.togglePaneFull(_fullKey(i)!), // STATE: 화면 전체 ↔ 반 (기기 저장)
                  child: page(i),
                ),
              ),
          ],
        ),
      ),
    );
    void pickTab(int i) {
      closeLeftPane(); // 넓은 화면: 왼쪽 칸에 쌓인 화면을 걷고 앱 화면으로
      setState(() {
        _setTab(i); // STATE: 탭 번호 → IndexedStack
        _barShown = true;
        _header.show(); // 같은 탭을 다시 눌러도 채널 바부터
      });
    }

    // 옆 탭 띠: 위에 아바타 · 검색 · 알림, 가운데 카메라 + 탭 4개 — 왼쪽 칸에는 아래 탭 줄 · 카메라 단추가 없다
    final rail = !railed
        ? null
        : _SideTabs(
            index: _tab,
            onSelect: pickTab,
            onCamera: _openAdd,
            left: side == TabSide.left,
            top: [
              avatar,
              PendingFriendAvatar(state: _top),
              const SizedBox(height: 4),
              updateIcon,
              const TagEdgeIntroButton(),
              search,
              bell,
            ],
          );
    // 아래 탭 바 + 카메라를 얹은 틀 — 좁은 화면은 내용 전체, 넓은 화면은 고른 칸(왼쪽 · 오른쪽 · 둘 다)에
    Widget barred(Widget child) => _NarrowLayout(
      body: child,
      barShown: _barShown,
      bar: _BottomBar(index: _tab, onSelect: pickTab),
      camera: _CameraButton(onTap: _openAdd),
      onScroll: (shown) {
        if (shown != _barShown) setState(() => _barShown = shown); // STATE: 스크롤 방향 → 탭 바 숨김/표시
      },
    );
    // 상세 칸이 들어가는 아래 탭 바(오른쪽 칸 아래 · 아래 전체)는 내용 위에 띄우지 않고 밑에 붙인다 —
    // 띄우면 상세 아래 줄(좋아요 · 구매함)을 덮고, 스크롤로 숨기면 구석으로 간 카메라가 구매함을 덮었다 (2026-12-25)
    Widget docked(Widget child) => _DockedLayout(
      body: child,
      bar: _BottomBar(index: _tab, onSelect: pickTab),
      camera: _CameraButton(onTap: _openAdd),
    );
    final narrow = side == TabSide.bottom ? barred(body) : body;
    // 반반 화면: 앱 화면 위에 왼쪽 칸 · 오른쪽 칸 (lib/detail_pane.dart — 방금 연 화면의 맞은편 칸에 연다)
    final leftPane = LeftPaneView(key: _leftPaneKey, child: body);
    final rightPane = DetailPaneView(key: _rightPaneKey);
    final full = twoPane && !leftPaneOpen(context) && store.paneFull.contains(_fullKey(_tab));
    // 왼쪽 칸 아래 탭 바: 왼쪽에 화면이 쌓이면 띄우지 않고 밑에 붙인다 (상세 아래 줄을 덮지 않게 · 탭으로 앱 화면에 돌아가게)
    final leftBarred = twoPane && leftPaneOpen(context) ? docked(leftPane) : barred(leftPane);
    // R-12 오른쪽 끝 태그 도감 손잡이 — 포켓몬 채널을 골랐고 켜 둔 기기만
    // 손잡이 판: 포켓몬(메자스타 · 프렌다) · 베이블레이드 X 채널 중 하나라도 있으면
    final edgeTags = _myChannels.contains('pokemon'), edgeBey = _myChannels.contains('beyblade');
    final tagEdge = (edgeTags || edgeBey) && store.tagEdgeOn;
    return TagEdge(
      insetLeft: side == TabSide.left ? _SideTabs.width : 0,
      insetRight: side == TabSide.right ? _SideTabs.width : 0,
      enabled: tagEdge,
      tags: edgeTags,
      bey: edgeBey,
      loaders: widget.loaders,
      child: Scaffold(
        key: _scaffold,
        extendBody: true, // 탭 바 뒤로 내용이 비쳐 보이게
        // S-11 서랍 (M): 아바타 · 홈에서 왼쪽 가장자리를 오른쪽으로 밀기
        drawer: FriendsDrawer(
          loaders: widget.loaders,
          onOpenProfile: _openProfile,
          onJump: _jumpTo,
          onHelp: _openHelp,
          myChannels: _myChannels, // 줄 끝 수를 내 정보 · 컬렉션 탭과 같은 범위에서 센다
        ),
        drawerEdgeDragWidth: _tab == _tabHome ? 56 : 0,
        drawerScrimColor: Gp.shadow,
        body: SafeArea(
          bottom: false,
          child: wide
              ? Row(
                  children: [
                    // S-5 높이가 모자라면 측면 탭이 위아래로 스크롤 (넘침 방지)
                    LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: IntrinsicHeight(
                            child: NavigationRail(
                              selectedIndex: _tab,
                              labelType: shortLandscape ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                              onDestinationSelected: (i) => setState(() => _setTab(i)),
                              // 가로 폰: 탭이 먼저 보이게 — 아바타 · 🔍 / 탭 4개 / 🔔 (카메라는 검색 덮개의 카메라로)
                              // 찾기는 아바타 아래 (아래 탭 "검색" 둘러보기와 헷갈리지 않게 탭 줄 위에)
                              leading: shortLandscape
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          avatar,
                                          PendingFriendAvatar(state: _top),
                                          updateIcon,
                                          search,
                                        ],
                                      ),
                                    )
                                  : Column(
                                      children: [
                                        const SizedBox(height: 8),
                                        avatar,
                                        PendingFriendAvatar(state: _top),
                                        const SizedBox(height: 8),
                                        updateIcon,
                                        search,
                                        bell,
                                        const SizedBox(height: 10),
                                        _CameraButton(onTap: _openAdd),
                                        const SizedBox(height: 8),
                                      ],
                                    ),
                              trailing: shortLandscape
                                  ? IconButtonTheme(
                                      data: const IconButtonThemeData(
                                        style: ButtonStyle(visualDensity: VisualDensity.compact),
                                      ),
                                      child: bell,
                                    )
                                  : null,
                              destinations: [
                                for (final t in _tabs)
                                  NavigationRailDestination(
                                    icon: Icon(t.$1),
                                    selectedIcon: Icon(t.$2),
                                    label: Text(tr(t.$3)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    // 측면 탭일 때는 소식 띠가 화면 맨 위에 (아바타 줄이 옆에 있어서)
                    Expanded(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
                            child: TopNoticeStrips(state: _top),
                          ),
                          Expanded(child: body),
                        ],
                      ),
                    ),
                  ],
                )
              : twoPane
              ? full
                    // S-12b 도감 · 종류를 화면 전체로 — 연 화면은 오른쪽 반 위에 덮고, 탭 줄은 아래 전체에
                    ? () {
                        final split = SplitView(
                          left: leftPane,
                          right: rightPane,
                          start: side == TabSide.left ? rail : null,
                          end: side == TabSide.right ? rail : null,
                          sideWidth: _SideTabs.width,
                          full: true,
                          cover: rightPaneOpen(context),
                        );
                        return side.rail ? split : docked(split);
                      }()
                    : switch (side) {
                        // S-12 반반 화면 — 탭 줄은 설정 › 탭 자리대로
                        TabSide.bottomFull => docked(SplitView(left: leftPane, right: rightPane)),
                        TabSide.bottomRight => SplitView(left: leftPane, right: docked(rightPane)),
                        _ => SplitView(
                          left: side == TabSide.bottom ? leftBarred : leftPane,
                          right: rightPane,
                          start: side == TabSide.left ? rail : null,
                          end: side == TabSide.right ? rail : null,
                          sideWidth: _SideTabs.width,
                        ),
                      }
              : narrow,
        ),
      ),
    );
  }
}

/// S-4 카메라 버튼 — 찍어서 찾기라 카메라 모양 (+ 로 두면 무엇을 더하는지 헷갈린다)
class _CameraButton extends StatelessWidget {
  const _CameraButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RaisedCircleButton(
      tooltip: tr('카메라'),
      size: _cameraSize,
      onTap: onTap,
      filled: true,
      child: const Icon(Icons.photo_camera_outlined, color: Colors.white, size: Gp.iL),
    );
  }
}

const _cameraSize = 52.0;
const _barHeight = 62.0;

/// 넓은 화면 옆 탭 띠 (설정 › 탭 자리 = 왼쪽 · 오른쪽) — 아래 탭 바를 그대로 세운 것 (2026-12-23 주인: A 안).
/// 같은 유리 바탕 · 같은 아이콘. 위: 아바타 · 검색 · 알림 / 가운데: 탭 4개(글자 없이) / 맨 아래: 카메라
class _SideTabs extends StatelessWidget {
  const _SideTabs({
    required this.index,
    required this.onSelect,
    required this.onCamera,
    required this.left,
    this.top = const [],
  });

  /// 맨 위 (아바타 · 검색 · 알림 — 반반 화면에서 위 줄 대신)
  final List<Widget> top;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onCamera;

  /// 화면 왼쪽 끝에 붙나 (안쪽 선을 어느 쪽에 그을지)
  final bool left;

  static const width = 64.0;

  @override
  Widget build(BuildContext context) {
    Widget item(int i) {
      final t = _tabs[i];
      final on = i == index;
      return Tooltip(
        message: tr(t.$3),
        child: Semantics(
          selected: on,
          button: true,
          label: tr(t.$3),
          child: GestureDetector(
            key: ValueKey('side-tab-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(i),
            child: SizedBox(
              width: width,
              height: 56,
              child: Icon(on ? t.$2 : t.$1, size: Gp.iL, color: on ? Gp.ink : Gp.navIdle),
            ),
          ),
        ),
      );
    }

    final edge = BorderSide(color: Gp.line);
    return ClipRect(
      key: const ValueKey('side-tabs'),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Gp.glass,
            border: left ? Border(right: edge) : Border(left: edge),
          ),
          child: SafeArea(
            left: left,
            right: !left,
            child: Column(
              children: [
                const SizedBox(height: 10),
                ...top,
                const Spacer(),
                for (var i = 0; i < _tabs.length; i++) item(i),
                const SizedBox(height: 20),
                _CameraButton(onTap: onCamera),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 좁은 화면: 내용 + 바닥 탭 바 + 카메라 버튼(S-8 스크롤에 따라 위치 이동)
class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout({
    required this.body,
    required this.bar,
    required this.camera,
    required this.barShown,
    required this.onScroll,
  });

  final Widget body;
  final Widget bar;
  final Widget camera;
  final bool barShown;
  final ValueChanged<bool> onScroll;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    const curve = Curves.easeOutCubic;
    const duration = Duration(milliseconds: 260);
    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollMetricsNotification>(
              // 내용이 짧아 스크롤할 수 없게 되면 탭 바를 다시 보인다
              onNotification: (n) {
                // depth 0 = 그 탭의 바깥 목록만 (검색창 글자칸 · 가로 줄 같은 안쪽 스크롤은 무시)
                if (n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.maxScrollExtent <= 0) {
                  onScroll(true);
                }
                return false;
              },
              child: NotificationListener<UserScrollNotification>(
                onNotification: (n) {
                  // 세로 스크롤만 본다 (가로로 넘기는 줄은 무시)
                  if (n.metrics.axis == Axis.vertical) {
                    if (n.direction == ScrollDirection.reverse) onScroll(false);
                    if (n.direction == ScrollDirection.forward) onScroll(true);
                  }
                  return false;
                },
                child: body,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedSlide(
              // S-8
              offset: barShown ? Offset.zero : const Offset(0, 1.1),
              duration: duration,
              curve: curve,
              child: bar,
            ),
          ),
          AnimatedPositioned(
            // S-8 P07
            duration: duration,
            curve: curve,
            left: barShown ? (box.maxWidth - _cameraSize) / 2 : box.maxWidth - _cameraSize - 18,
            bottom: barShown ? safeBottom + (_barHeight - _cameraSize) / 2 : safeBottom + 22,
            child: camera,
          ),
        ],
      ),
    );
  }
}

/// 넓은 화면에서 상세 칸 밑의 탭 바 — 내용 아래에 붙여 두고 숨기지 않는다 (카메라는 늘 바 가운데)
class _DockedLayout extends StatelessWidget {
  const _DockedLayout({required this.body, required this.bar, required this.camera});

  final Widget body;
  final Widget bar;
  final Widget camera;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Column(
      children: [
        // 아래 안전 여백은 탭 바가 가진다 → 내용 칸은 바닥에 닿지 않는다
        Expanded(
          child: MediaQuery(
            data: mq.copyWith(padding: mq.padding.copyWith(bottom: 0), viewPadding: mq.viewPadding.copyWith(bottom: 0)),
            child: body,
          ),
        ),
        Stack(
          alignment: Alignment.topCenter,
          children: [
            bar,
            Padding(
              padding: const EdgeInsets.only(top: (_barHeight - _cameraSize) / 2),
              child: camera,
            ),
          ],
        ),
      ],
    );
  }
}

/// S-2 바닥에 붙은 반투명 탭 바 (양옆 여백 없이 화면 끝까지)
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget item(int i) {
      final t = _tabs[i];
      final on = i == index;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(i),
          child: Semantics(
            selected: on,
            button: true,
            label: tr(t.$3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(on ? t.$2 : t.$1, size: Gp.iL, color: on ? Gp.ink : Gp.navIdle),
                const SizedBox(height: 3),
                Text(
                  tr(t.$3),
                  style: TextStyle(
                    fontSize: Gp.t11,
                    letterSpacing: 0.4,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                    color: on ? Gp.ink : Gp.navIdle,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Gp.glass,
            border: Border(top: BorderSide(color: Gp.line)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: _barHeight,
              child: Row(
                children: [
                  item(0), // S-3 P06
                  item(1),
                  const Spacer(), // 가운데: 카메라 버튼 자리(S-4는 위에 겹쳐 놓는다)
                  item(2),
                  item(3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// S-4 카메라 시트: 카메라 · 바코드 · 앨범 → E 화면 (이름은 명사로 — 2026-12-23 주인)
class AddSheet extends StatelessWidget {
  const AddSheet({super.key, required this.onPick});

  /// 'photo' · 'barcode' · 'album'
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.center_focus_strong_outlined),
              title: Text(tr('카메라')),
              subtitle: Text(tr('상자나 실물을 찍으면 후보를 보여 줘요')),
              onTap: () => onPick('photo'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(tr('바코드')),
              subtitle: Text(tr('상자 뒷면 바코드로 정확히 찾을 수 있어요.')),
              onTap: () => onPick('barcode'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('앨범')),
              subtitle: Text(tr('저장 사진 · 캡처 검색')),
              onTap: () => onPick('album'),
            ),
          ],
        ),
      ),
    );
  }
}
