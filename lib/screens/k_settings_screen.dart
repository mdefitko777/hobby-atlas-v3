// 화면 K: 설정 — 오른쪽 위 ⚙ 에서 열림 (내 정보와 따로)
//
// ┌──────── 디자인 가이드 대응표: K 설정 ──────────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ K-0  │ ListTile × 3 (로그인 · 상태 · 로그아웃) │ 계정 · 동기화 (옛 Gunpula 와 같은 계정)   │ P01 · P05 · P10 │
// │ K-3  │ ListTile(요약 · ›) → 알림(쌓기)      │ 알림: 켜짐 · 규칙 n개 / 꺼짐 (k_notify_settings.dart) │ P01 · P07 │
// │ K-2  │ ListTile → 고르는 시트              │ 언어: 한국어(기본) · 中文（简体）          │ P04 · P10     │
// │ K-2b │ SwitchListTile                     │ 채널 맞춰 보기: 홈 · 검색 · 캘린더 · 컬렉션이 같은 채널(기본 켜짐) │ P04 │
// │ K-2c │ SwitchListTile (포켓몬 채널일 때만)  │ 태그 도감 손잡이: 화면 오른쪽 끝 → 메자스타 · 프렌다 (r_tag_edge.dart) │ P07 │
// │ K-4  │ ListTile                           │ 상품 데이터 기준일 · 지금 새로 받기 · 버전 │ P10           │
// 작은 글씨(subtitle)는 상품 데이터(K-4)와 버전 줄에만 둔다 — 2026-11-22 주인. 다른 줄의 설명은 지웠고,
// 알려야 할 상태(동기화 오류 · 받아 둔 패치)는 설명 줄이 아니라 그 줄 제목 · 오른쪽 끝으로 옮겼다.
// │ K-4b │ ListTile → 고르는 시트              │ 미리 받기: 와이파이만 · 모바일 데이터도(기본) — 새 소식 사진 │ P07 · P10 │
// │ K-5  │ SwitchListTile · ListTile × 3      │ json-server: 구매함을 서버에도 저장(기본 꺼짐) · 서버 주소(Form 검사) · 지금 맞추기 · 서버에 있는 기록(K-6) │ P01 · P09 │
// │ K-5b │ SwitchListTile                     │ 다크패턴 예시 보기(기본 꺼짐, 기기에 남기지 않음) → 내 기록 시트 아래 나쁜 예 · 정직한 예 │ P05 │
// │ K-7  │ ListTile → HelpScreen(쌓기)          │ 도움말: 도감 칸(늘 컬러 · ♡ · 리본 · 내 사진) · 색 · 데이터 출처 · 알림 · 업데이트 │ P10 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 앱 셸 ⚙ → 쌓기(push, 오른쪽에서). 알림 · 도움말 → 쌓기.
// 레고 범위는 검색 탭 레고 채널로 옮겼다 (2026-11-12, 레고 설정은 레고에서).
// 언어: 한국어(기본) · 中文. 중국어면 화면 글(lib/l10n) · 상품 이름(Gunpula names.zh) · 예고 번역(ML Kit 일→중) · 알림이 중국어.
// 기기마다 따로 고른다 (lang.json, 계정에 맞추지 않음).
// 로그인 → P 로그인 화면(쌓기). 로그아웃 → 확인 대화상자(덮기).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/catalog.dart';
import '../dev_mode.dart';
import '../marks.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/form_rules.dart';
import '../sync/account.dart';
import '../sync/purchase_server_sync.dart';
import '../tab_side.dart';
import '../sync/sync_service.dart';
import '../notifications/local_notifier.dart';
import '../notifications/notify_store.dart';
import '../theme.dart';
import '../update/update_ui.dart';
import '../widgets.dart';
import 'k_notify_settings.dart';
import 'k_server_records.dart';
import 'p_sign_in_screen.dart';

void openSettings(BuildContext context) {
  openPage(context, const SettingsScreen());
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.notify});

  /// 알림 설정 한 벌 (기본: 앱 전체, 테스트는 NotifyStore.memory())
  final NotifyStore? notify;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final NotifyStore _n = widget.notify ?? NotifyScope.read(context);
  bool _refreshing = false;

  /// 버전 글자를 누른 횟수 · 처음 누른 때 (3초 안에 7번 = 개발자 메뉴)
  int _taps = 0;
  DateTime _tapStart = DateTime(0);

  /// 버전 글자 7번 — 관리자 계정이면 개발자 메뉴를 연다 (앱에 비밀번호는 없다: 메일 + 코드로 로그인한 계정의 표시만 본다)
  void _versionTap() {
    final now = DateTime.now();
    if (now.difference(_tapStart) > const Duration(seconds: 3)) {
      _taps = 0;
      _tapStart = now;
    }
    if (++_taps < DevMode.taps) return;
    _taps = 0;
    // 기말판은 계정이 없어 비밀번호 없이 연다 (main 은 관리자 계정만 — README 「main 과 이 분기」)
    if (DevMode.on) {
      showToast(context, tr('개발자 메뉴가 이미 열려 있어요'));
    } else {
      DevMode.set(true); // STATE: 개발자 메뉴 열기
      showToast(context, tr('개발자 메뉴를 열었어요'));
    }
  }

  /// 휴대폰 설정에서 이 앱 알림이 켜져 있나 (안드로이드에서만, 모르면 null) — 꺼져 있으면 알림 줄 요약이 "꺼짐"
  bool? _permitted;
  late bool _wasEnabled = _n.config.enabled;

  @override
  void initState() {
    super.initState();
    _checkPermission();
    _n.addListener(_onNotify);
  }

  @override
  void dispose() {
    _n.removeListener(_onNotify);
    super.dispose();
  }

  /// 알림 페이지에서 켜며 권한을 받고 돌아오면 요약이 "꺼짐"으로 남지 않게 — 켜고 끌 때만 권한을 다시 본다
  void _onNotify() {
    if (_n.config.enabled == _wasEnabled) return;
    _wasEnabled = _n.config.enabled;
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final p = await LocalNotifier.permitted();
    if (mounted && p != _permitted) setState(() => _permitted = p); // STATE: 휴대폰 알림 권한 → 알림 줄 요약
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final changed = await Catalog.instance.refresh(force: true);
    if (!mounted) return;
    setState(() => _refreshing = false);
    final c = Catalog.instance;
    showToast(
      context,
      changed ? trf('새로 받았어요 · {n}개', {'n': c.kits.length}) : (c.error.isEmpty ? tr('이미 최신이에요') : tr(c.error)),
    );
  }

  static String _prefetchLabel(bool wifiOnly) => wifiOnly ? tr('와이파이만') : tr('모바일 데이터도');

  /// K-4b 미리 받기 — 주인은 거의 모바일 데이터라 기본은 「모바일 데이터도」 (하루 15 MB 안에서)
  Future<void> _pickPrefetch() async {
    final picked = await showPickSheet<bool>(
      context,
      title: tr('미리 받기'),
      values: const [true, false],
      current: _n.config.prefetchWifiOnly,
      label: _prefetchLabel,
    );
    if (picked != null) _n.setPrefetchWifiOnly(picked);
  }

  /// K-2 언어 고르기 — 고르면 L10n 이 앱 전체를 그 언어로 다시 만든다 (main.dart)
  Future<void> _pickLanguage(BuildContext context) async {
    final picked = await showGpSheet<AppLang>(
      context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (lang, label) in const [(AppLang.ko, '한국어'), (AppLang.zh, '中文（简体）')])
              ListTile(
                key: Key('language-${lang.name}'),
                title: Text(label),
                trailing: L10n.current == lang ? Icon(Icons.check, color: Gp.accent) : null,
                onTap: () => Navigator.pop(sheet, lang),
              ),
          ],
        ),
      ),
    );
    if (picked != null) await L10n.set(picked);
  }

  Future<void> _signOut() async {
    final account = AccountScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('로그아웃할까요?')),
        content: Text(
          '${account.store.cloudDirty ? tr('아직 올리지 못한 변경이 있어요. 로그아웃해도 이 기기에는 남지만, 다시 로그인할 때까지 다른 기기에는 보이지 않아요.') : tr('이 기기의 구매함 · 좋아요는 그대로 남아요.')}'
          '\n\n${tr('다른 계정으로 로그인하면 이 기기의 구매함 · 좋아요는 그 계정 것으로 바뀌어요 (지금 계정 것은 서버에 그대로 있어요).')}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(tr('취소'))),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tr('로그아웃'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await account.signOut();
    if (mounted) showToast(context, tr('로그아웃했어요'));
  }

  /// K-5 서버 주소 고치기 — Form 이 주소 모양을 먼저 검사한다 (lib/logic/form_rules.dart)
  Future<void> _editServerUrl(PurchaseServerSync s) async {
    final formKey = GlobalKey<FormState>();
    final ctrl = TextEditingController(text: s.url);
    final saved = await showGpSheet<String>(
      context,
      tall: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(sheet).bottom + 16),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(tr('서버 주소'), padding: const EdgeInsets.fromLTRB(0, 0, 0, 12)),
              TextFormField(
                key: const Key('server-url-field'),
                controller: ctrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(hintText: PurchaseServerSync.defaultUrl),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (v) => serverUrlMessage(serverUrlProblem(v ?? '')),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('server-url-save'),
                onPressed: () {
                  if (formKey.currentState!.validate()) Navigator.pop(sheet, ctrl.text);
                },
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                child: Text(tr('저장')),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved != null) await s.setUrl(saved);
  }

  /// K-5 json-server — 켜면 구매함을 노트북 서버에도. 꺼져 있으면 서버에 닿지 않는다 (lib/sync/purchase_server_sync.dart)
  Widget _serverPanel(PurchaseServerSync s) {
    final busy = s.phase == PurchaseServerPhase.syncing;
    final failed = s.phase == PurchaseServerPhase.error;
    return SectionPanel(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader('json-server'),
          SwitchListTile(
            key: const Key('settings-json-server'),
            secondary: const Icon(Icons.dns_outlined),
            title: Text(tr('구매함을 서버에도 저장')),
            value: s.enabled,
            onChanged: (on) => s.setEnabled(on).ignore(), // STATE: json-server 켜기 → 아래 두 줄 · 맞추기
          ),
          if (s.enabled) ...[
            ListTile(
              key: const Key('settings-json-server-url'),
              leading: const Icon(Icons.link),
              title: Text(tr('서버 주소')),
              trailing: Text(s.url, style: TextStyle(color: Gp.muted)),
              onTap: () => _editServerUrl(s),
            ),
            ListTile(
              key: const Key('settings-json-server-status'),
              leading: Icon(failed ? Icons.error_outline : Icons.sync, color: failed ? Gp.danger : null),
              title: Text(switch (s.phase) {
                PurchaseServerPhase.idle => tr('아직 맞추지 않았어요'),
                PurchaseServerPhase.syncing => tr('맞추는 중…'),
                PurchaseServerPhase.done => trf('보냄 {sent} · 받음 {got}', {'sent': s.lastSent, 'got': s.lastReceived}),
                PurchaseServerPhase.error =>
                  s.errorStatus == null ? tr('서버에 닿지 않아요') : trf('서버가 {code}로 답했어요', {'code': s.errorStatus}),
              }),
              trailing: busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(onPressed: () => s.syncNow().ignore(), child: Text(tr('지금 맞추기'))),
            ),
            ListTile(
              key: const Key('settings-json-server-records'),
              leading: const Icon(Icons.list_alt),
              title: Text(tr('서버에 있는 기록')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openServerRecords(context, () => s.repository().fetchAll()),
            ),
          ],
          ValueListenableBuilder(
            valueListenable: darkPatternDemoOn,
            builder: (_, on, _) => SwitchListTile(
              key: const Key('settings-dark-pattern'),
              secondary: const Icon(Icons.report_gmailerrorred_outlined),
              title: Text(tr('다크패턴 예시 보기')),
              value: on,
              onChanged: (v) => darkPatternDemoOn.value = v, // STATE: 내 기록 시트 아래 예시 (저장 안 함)
            ),
          ),
        ],
      ),
    );
  }

  /// K-0 계정 · 동기화
  Widget _accountPanel(Account a) {
    final sync = a.sync;
    final busy = sync.phase == SyncPhase.syncing;
    final syncLine = [sync.statusLine, if (a.deviceState.statusLine.isNotEmpty) a.deviceState.statusLine].join('\n');
    return SectionPanel(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(tr('계정 · 동기화')),
          if (!a.ready)
            ListTile(leading: const Icon(Icons.cloud_outlined), title: Text(tr('계정 확인 중…')))
          else if (!a.available)
            ListTile(leading: const Icon(Icons.cloud_off_outlined), title: Text(tr('계정 연결 설정이 없어요')))
          else if (!a.signedIn)
            ListTile(
              leading: const Icon(Icons.login),
              title: Text(tr('로그인')),
              trailing: Icon(Icons.chevron_right, color: Gp.faint),
              onTap: () => openSignIn(context),
            )
          else ...[
            ListTile(
              leading: Icon(switch (sync.phase) {
                SyncPhase.offline => Icons.cloud_off_outlined,
                SyncPhase.error => Icons.error_outline,
                _ => Icons.cloud_done_outlined,
              }, color: sync.phase == SyncPhase.error ? Gp.danger : null),
              title: Text(a.email.isEmpty ? tr('로그인됨') : a.email),
              // 설명 줄은 뺐다 (2026-11-22 주인: 상품 데이터 · 버전 말고는 작은 글씨 없이).
              // 동기화가 틀어졌을 때만 남긴다 — 그때는 설명이 아니라 알려야 할 일이라서
              subtitle: sync.phase == SyncPhase.error ? Text(syncLine) : null,
              isThreeLine: sync.phase == SyncPhase.error && syncLine.contains('\n'),
              trailing: busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(
                      onPressed: () {
                        sync.syncNow(reason: 'manual');
                        a.deviceState.syncNow().ignore(); // 베이 · 도감 손으로 켜기 등 기기 기록 · 내 사진 목록도
                        a.photoRestore.restore().ignore();
                      },
                      child: Text(tr('지금 동기화')),
                    ),
            ),
            ListTile(leading: const Icon(Icons.logout), title: Text(tr('로그아웃')), onTap: _signOut),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = Catalog.instance;
    final account = AccountScope.of(context); // 로그인 · 동기화 상태가 바뀌면 다시 그림
    // json-server 맞추기 상태가 바뀌면 다시 그림 (Provider). 위에 없으면(화면 테스트) 앱 전체 하나
    final server = context.watch<PurchaseServerSync?>() ?? PurchaseServerSync.instance;
    return Scaffold(
      appBar: AppBar(title: Text(tr('설정'))),
      body: ListView(
        padding: EdgeInsets.only(bottom: 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          _accountPanel(account),
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('데이터')),
                ListenableBuilder(
                  listenable: _n,
                  builder: (context, _) => ListTile(
                    // K-4b 뒤에서 새 소식 사진 받기 (lib/background/image_prefetch.dart) — 설정은 알림 설정 파일에 같이
                    key: const Key('settings-prefetch'),
                    leading: const Icon(Icons.downloading_outlined),
                    title: Text(tr('미리 받기')),
                    trailing: Text(_prefetchLabel(_n.config.prefetchWifiOnly), style: TextStyle(color: Gp.muted)),
                    onTap: _pickPrefetch,
                  ),
                ),
              ],
            ),
          ),
          SectionPanel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListenableBuilder(
              // 알림 설정은 NotifyStore 한 벌 (🔔 · 알림 화면과 같은 값, 기기에 저장)
              listenable: _n,
              builder: (context, _) => ListTile(
                // K-3 P07 — 규칙 · 채널별 설정은 알림 페이지에
                key: const Key('settings-notify'),
                leading: const Icon(Icons.notifications_none),
                title: Text(tr('알림')),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      notifySummary(_n.config, permitted: _permitted),
                      style: TextStyle(color: Gp.muted),
                    ),
                    Icon(Icons.chevron_right, color: Gp.faint),
                  ],
                ),
                onTap: () => openNotifySettings(context, notify: _n),
              ),
            ),
          ),
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('앱')),
                ListTile(
                  // K-2 화면 언어 — 한국어(기본) · 中文. 고르면 앱 전체가 그 언어로 다시 열린다 (lib/l10n)
                  key: const Key('settings-language'),
                  leading: const Icon(Icons.language),
                  title: Text(tr('언어')),
                  trailing: Text(L10n.isZh ? '中文（简体）' : '한국어', style: TextStyle(color: Gp.muted)),
                  onTap: () => _pickLanguage(context),
                ),
                SwitchListTile(
                  // K-2b 홈에서 고른 채널이 검색 · 캘린더 · 컬렉션에도 (끄면 탭마다 따로) — 계정에 맞춘다 (channel_sync)
                  key: const Key('settings-channel-sync'),
                  secondary: const Icon(Icons.sync_alt),
                  title: Text(tr('채널 맞춰 보기')),
                  value: Marks.of(context).store.channelSync,
                  onChanged: Marks.read(context).store.setChannelSync, // STATE: 채널 맞춰 보기 → 앱 셸
                ),
                if (Marks.of(context).store.myChannels.contains('pokemon') ||
                    Marks.of(context).store.myChannels.contains('beyblade'))
                  SwitchListTile(
                    // K-2c 화면 오른쪽 끝 태그 도감 손잡이 (r_tag_edge.dart) — 포켓몬 채널일 때만, 기기에만
                    key: const Key('settings-tag-edge'),
                    secondary: const Icon(Icons.style_outlined),
                    title: Text(tr('태그 도감 손잡이')),
                    value: Marks.of(context).store.tagEdgeOn,
                    onChanged: (on) => Marks.read(context).store.setTagEdge(on: on), // STATE: 손잡이 → 앱 셸
                  ),
                const TabSidePicker(), // K-2d 넓은 화면 탭 자리
                ListTile(
                  // K-7
                  leading: const Icon(Icons.help_outline),
                  title: Text(tr('도움말')),
                  trailing: Icon(Icons.chevron_right, color: Gp.faint),
                  onTap: () => openPage(context, const HelpScreen()),
                ),
                VersionTile(onLabelTap: _versionTap), // 지금 빌드 · 업데이트 확인 (버전 글자 7번 = 개발자)
              ],
            ),
          ),
          // K-9 개발자 — 버전 글자를 7번 눌러 연다 (시연판 CLASS_DEMO 는 처음부터 열림). json-server · 다크패턴 예시도 여기
          ValueListenableBuilder<bool>(
            valueListenable: DevMode.notifier,
            builder: (context, on, _) => !on
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _serverPanel(server),
                      SectionPanel(
                        key: const Key('settings-dev'),
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(tr('개발자')),
                            ListTile(
                              // K-4
                              leading: const Icon(Icons.storage_outlined), // 상자 = 미조립과 겹치지 않게
                              title: Text(tr('상품 데이터')),
                              subtitle: Text(
                                cat.kits.isEmpty
                                    ? (cat.progress.isNotEmpty ? cat.progress : tr('아직 받지 않았어요'))
                                    : trf('{date} · {n}개', {'date': dateDot(cat.updatedAt), 'n': cat.kits.length}),
                              ),
                              trailing: _refreshing
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : TextButton(onPressed: _refresh, child: Text(tr('지금 새로 받기'))),
                            ),
                            ListTile(
                              key: const Key('settings-dev-close'),
                              leading: const Icon(Icons.lock_outline),
                              title: Text(tr('개발자 메뉴 닫기')),
                              onTap: () => DevMode.set(false), // STATE: 개발자 메뉴 닫기
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// K-7 도움말 — 짧게: 도감 칸 · 색 · 데이터 출처 · 알림 · 업데이트
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget cell(CellTier t, IconData icon, String label) => Column(
      children: [
        SizedBox.square(
          dimension: 44,
          child: tierFrame(
            t,
            Stack(
              fit: StackFit.expand,
              children: [
                // 늘 같은 색 — 상태는 표시로만
                Center(
                  child: Icon(icon, size: Gp.iM, color: Gp.ink),
                ),
                tierMarks(t, size: 14),
              ],
            ),
            radius: Gp.rSmall,
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: Gp.t12)),
      ],
    );
    Widget tip(IconData icon, String title, String body) =>
        ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(body));
    Widget dot(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: Gp.t12)),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('도움말'))),
      body: ListView(
        padding: EdgeInsets.only(bottom: 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('도감 칸')),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    cell(CellTier.none, Icons.image_outlined, tr('아직')),
                    cell(CellTier.liked, Icons.image_outlined, tr('♡ 좋아요')),
                    cell(CellTier.owned, Icons.image_outlined, tr('리본 구매함')),
                    cell(CellTier.photo, Icons.photo_camera_outlined, tr('내 사진')),
                  ],
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [dot(Gp.accent, tr('파랑 = 좋아요')), dot(Gp.own, tr('민트 = 구매함'))],
                  ),
                ),
              ],
            ),
          ),
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('데이터')),
                tip(
                  Icons.cloud_download_outlined,
                  tr('상품 정보'),
                  tr('Gunpula 가 공식 사이트에서 매일 모아요 (BANDAI SPIRITS · 포켓몬센터 …)'),
                ),
                tip(Icons.toys_outlined, tr('레고 정보'), tr('Rebrickable (rebrickable.com) 의 레고 카탈로그 데이터를 써요')),
                tip(Icons.toys_outlined, tr('레고 범위'), tr('검색 탭 › 레고 채널 › 전체 · 종류 · 세대 줄 오른쪽')),
                tip(Icons.payments_outlined, tr('가격'), tr('한국 · 일본 정가 · 국내 시세는 상세 › 시세 찾아보기')),
                tip(Icons.flag_outlined, tr('틀린 정보'), tr('상품 상세 맨 아래 › 제보 (GitHub)')),
              ],
            ),
          ),
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('알림')),
                tip(Icons.schedule, tr('3시간마다 확인'), tr('앱을 열 때도 한 번 더')),
                tip(Icons.today_outlined, tr('좋아요한 상품'), tr('발매 이번 달 · D-7 · D-1 · 당일')),
                tip(Icons.notifications_none, tr('새 상품 (채널별)'), tr('설정 › 알림 › 채널을 누르면 전체 · 규칙 · 조건 알림')),
              ],
            ),
          ),
          SectionPanel(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(tr('앱 업데이트')),
                tip(Icons.system_update_outlined, tr('위 줄 ⬇ · 설정 › 앱 › 버전'), tr('새 버전을 받아 설치 창으로')),
                tip(Icons.download_done, tr('작은 업데이트 (패치)'), tr('뒤에서 받아 두고 앱을 다시 열면 적용 · 설치 창 없음')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 서버 주소 칸의 틀린 까닭 → 보이는 글 (null = 통과)
String? serverUrlMessage(ServerUrlProblem? p) => switch (p) {
  null => null,
  ServerUrlProblem.empty => tr('주소를 적어 주세요'),
  ServerUrlProblem.scheme => tr('http:// 로 시작해야 해요'),
  ServerUrlProblem.host => tr('컴퓨터 주소가 빠졌어요'),
  ServerUrlProblem.port => tr('포트는 1–65535 사이예요'),
  ServerUrlProblem.path => tr('주소와 포트까지만 적어 주세요'),
};

/// K-2d 넓은 화면(폴드 펼침 · 태블릿)의 탭 자리 — 작은 화면 그림 다섯 중 고르기 (2026-12-23 주인).
/// 옆 띠(왼쪽 · 오른쪽) 또는 아래 탭 바(왼쪽 칸 · 아래 전체 · 오른쪽 칸). 쓰는 손에 맞춰. 좁은 화면은 늘 아래
class TabSidePicker extends StatelessWidget {
  const TabSidePicker({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TabSide>(
    valueListenable: TabPlace.notifier,
    builder: (context, side, _) => Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 40, child: Icon(Icons.view_sidebar_outlined, color: Gp.muted)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('탭 자리'), style: const TextStyle(fontSize: Gp.t16)),
                  Text(
                    tr('넓은 화면'),
                    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 다섯 그림 — 칸이 좁으면 줄을 넘겨 다음 줄로
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in TabSide.values) _SideChoice(side: s, on: s == side, onTap: () => TabPlace.set(s)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 작은 화면 그림 — 가운데 가는 선 = 반반 화면, 굵은 띠 = 탭이 놓이는 곳
class _SideChoice extends StatelessWidget {
  const _SideChoice({required this.side, required this.on, required this.onTap});
  final TabSide side;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = on ? Gp.accent : Gp.faint;
    final label = switch (side) {
      TabSide.left => tr('왼쪽'),
      TabSide.bottom => tr('왼쪽 아래'),
      TabSide.bottomFull => tr('아래'),
      TabSide.bottomRight => tr('오른쪽 아래'),
      TabSide.right => tr('오른쪽'),
    };
    final bar = BoxDecoration(color: c, borderRadius: BorderRadius.circular(2));
    const w = 44.0, h = 32.0, inner = w - 8;
    final band = DecoratedBox(decoration: bar);
    final placed = switch (side) {
      TabSide.left => Positioned(left: 0, top: 0, bottom: 0, width: 6, child: band),
      TabSide.right => Positioned(right: 0, top: 0, bottom: 0, width: 6, child: band),
      TabSide.bottom => Positioned(left: 0, bottom: 0, height: 5, width: inner / 2 - 1, child: band),
      TabSide.bottomRight => Positioned(right: 0, bottom: 0, height: 5, width: inner / 2 - 1, child: band),
      TabSide.bottomFull => Positioned(left: 0, right: 0, bottom: 0, height: 5, child: band),
    };
    return Semantics(
      selected: on,
      button: true,
      label: label,
      child: InkWell(
        key: ValueKey('settings-tab-side-${side.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 60,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: w,
                  height: h,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    border: Border.all(color: c, width: on ? 2 : 1.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Stack(
                    children: [
                      Center(child: Container(width: 1, color: c.withValues(alpha: 0.5))),
                      placed,
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                ExcludeSemantics(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: Gp.t11, color: on ? Gp.ink : Gp.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
