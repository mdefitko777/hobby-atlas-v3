// Hobby Atlas v3 — 개인용 수집 앱 (Gunpula 실제 데이터 · 기기 저장 · Gunpula 계정 동기화)
//
// ┌──────── 디자인 가이드 대응표: 앱 뼈대 ──────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명        │ 비즈니스 명칭(한글)                        │ 원칙(P번호)   │
// │ S-14 │ MaterialApp           │ Hobby Atlas                                │ —             │
// │ S-15 │ buildGpTheme()        │ 흑백 + 파랑(고름) · 민트(구매함) · 글자 6단계  │ P08 · P04 │
// │ S-15b │ GpMode (낮 ↔ 밤 두 벌) │ 밤 모드 — 서랍 아래 줄 맨 앞에서 손으로 켠다 (기기 설정을 따라가지 않는다) │ P08 · P03 │
// │ S-16 │ MarksHost · PaneHost  │ 좋아요 · 구매함 / 오른쪽 칸에 연 것 (앱 전체) │ P04 · P01 │
// │ S-17 │ AccountScope          │ 로그인 · 동기화 · 친구 (앱 전체)            │ P01           │
// │ S-18 │ NotifyScope           │ 알림함 · 안 읽은 수 · 알림 설정 (앱 전체)    │ P01           │
// │ S-19 │ ChangeNotifierProvider │ 구매함을 json-server 에도 (설정, 처음에는 꺼짐) │ P01         │
// │ S-20 │ FirstRunGate          │ 처음 설치: 데이터 받는 화면(W) → 앱 셸        │ P01           │
// └────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'data/catalog.dart';
import 'data/class_demo_seed.dart';
import 'data/user_store.dart';
import 'detail_pane.dart';
import 'home_widgets.dart';
import 'widgets/coach.dart';
import 'l10n/l10n.dart';
import 'marks.dart';
import 'notifications/friend_alerts.dart';
import 'notifications/notify_store.dart';
import 'screens/s_app_shell.dart';
import 'screens/y_whats_new.dart' show WhatsNew;
import 'screens/y_widget_screen.dart' show WidgetEditScreen;
import 'screens/w_first_run_screen.dart';
import 'share/share_intake.dart';
import 'sync/account.dart';
import 'sync/purchase_server_sync.dart';
import 'sync/supabase_backend.dart';
import 'dev_mode.dart';
import 'tab_side.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.load(); // 화면 언어 (기기 파일 하나 — 첫 화면부터 그 언어로)
  await GpMode.load(); // 밤 모드 (기기 파일 하나 — 첫 화면부터 그 색으로, 흰 번쩍임 없이)
  await TabPlace.load(); // 넓은 화면 탭 자리 (설정 › 탭 자리)
  await DevMode.load(); // 설정 › 개발자 (관리자 계정 · 버전 글자 7번)
  await Coach.load(); // 처음 화면마다 안내 앞 몇 장 (본 것은 coach-seen.json)
  WhatsNew.load().ignore(); // 새 기능을 읽었는지 (아바타 · 서랍 파란 점)
  // 홈 화면 위젯 선택 창 이름을 앱 언어로 (언어를 바꾸면 다시)
  HomeWidgets.pushLabels().ignore();
  L10n.notifier.addListener(() => HomeWidgets.pushLabels().ignore());
  final meLoaded = UserStore.instance.load(); // 내 기록 (기기)
  Catalog.instance.ensureLoaded().ignore(); // 캐시 → 뒤에서 새 데이터 확인
  // 계정: Gunpula Supabase (config/supabase.json). 저장된 세션이 있으면 바로 받아 온다.
  final auth = SupabaseAuthService();
  Account.instance = Account(auth: auth, rpc: SupabaseRpc(auth), storage: SupabasePhotoStorage(auth))
    ..start()
    ..sync.attachLifecycle();
  attachFriendAlerts(Account.instance); // 친구 요청 · 같이 쓰기 → 앱이 꺼져 있으면 휴대폰 알림
  auth.start().ignore();
  // 새 소식 알림: 알림함 읽기 · 휴대폰 알림 준비 · 3시간마다 확인 등록 · 앱을 열 때 · 돌아올 때 확인
  NotifyStore.instance.start(me: UserStore.instance, meLoaded: meLoaded).ignore();
  // 공유로 받기: 다른 앱의 "공유 → Hobby Atlas" (공유로 켜졌으면 그 사진 · 글을 앱 셸이 연다)
  ShareIntake.instance.start().ignore();
  // 구매함을 json-server 에도 (설정에서 켰을 때만 — 처음에는 꺼짐)
  PurchaseServerSync.instance.start(storeLoaded: meLoaded).ignore();
  // 기말 시연판만 (CLASS_DEMO): 메자스타 기록이 비어 있으면 예시를 넣는다 — lib/data/class_demo_seed.dart
  meLoaded.then((_) => seedClassDemo(UserStore.instance)).ignore();
  runApp(const HobbyAtlasApp());
}

/// 위젯을 놓을 때 · 위젯 설정에서 켜지는 입구 (android WidgetConfigActivity) — 앱 전체가 아니라 위젯 화면 하나만.
/// 계정 · 동기화 · 알림은 켜지 않는다 (빨리 뜨게, 앱이 두 번 켜진 것처럼 돌지 않게)
@pragma('vm:entry-point')
Future<void> widgetConfigMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.load();
  await GpMode.load();
  final target = await HomeWidgets.configTarget();
  if (target == null) {
    await HomeWidgets.done();
    return;
  }
  runApp(
    MaterialApp(
      title: 'Hobby Atlas',
      debugShowCheckedModeBanner: false,
      theme: buildGpTheme(),
      locale: L10n.locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: WidgetEditScreen(target: target, config: true),
    ),
  );
}

class HobbyAtlasApp extends StatelessWidget {
  const HobbyAtlasApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 언어를 바꾸면 앱 전체를 그 언어로 다시 만든다 (설정 → 언어). 보던 탭은 처음으로 — 언어를 바꿀 때만이라 괜찮다
    return ValueListenableBuilder<AppLang>(
      valueListenable: L10n.notifier,
      // 밤 모드는 색만 바뀌므로 key 를 주지 않는다 — 보던 탭 · 검색어 · 연 시트가 그대로 남는다
      builder: (context, lang, _) =>
          ValueListenableBuilder<bool>(valueListenable: GpMode.notifier, builder: (context, _, _) => _app(lang)),
    );
  }

  Widget _app(AppLang lang) {
    return MaterialApp(
      key: ValueKey(lang),
      title: 'Hobby Atlas', // S-14
      debugShowCheckedModeBanner: false,
      theme: buildGpTheme(), // S-15 P08
      locale: L10n.locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // S-16 앱 전체 한 벌: 계정(AccountScope) · 알림(NotifyScope) · 좋아요 · 구매함(MarksHost = Provider)
      // · json-server 맞추기(Provider) · 반반 화면 오른쪽 칸(PaneHost)
      builder: (context, child) => AccountScope(
        account: Account.instance, // S-17
        child: NotifyScope(
          store: NotifyStore.instance, // S-18
          child: MarksHost(
            child: ChangeNotifierProvider<PurchaseServerSync>.value(
              value: PurchaseServerSync.instance, // S-19 json-server 맞추기 (설정)
              child: PaneHost(child: child!),
            ),
          ),
        ),
      ),
      // 처음 설치(캐시 없음)면 셸 대신 받는 화면 (V). 새 데이터를 받으면 셸은 그대로 두고 탭 화면만 다시 불러온다
      // (s_app_shell.dart _onCatalog — 셸을 새로 만들면 지금 탭 · 검색어 · 서랍 · 연 시트가 사라졌다)
      home: FirstRunGate(
        catalog: Catalog.instance,
        // 처음 설치: 채널 고르기 → 내 채널 (받기는 그 채널로 이어서 맞춘다)
        onChannels: UserStore.instance.setMyChannels,
        initialChannels: UserStore.instance.myChannels,
        builder: (context) => const AppShell(),
      ),
    );
  }
}
