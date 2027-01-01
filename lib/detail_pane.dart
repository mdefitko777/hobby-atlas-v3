// 넓은 화면(폴드 펼침 · 태블릿 · 넓은 창)의 반반 화면 — 왼쪽은 앱 화면(홈 · 검색 …), 오른쪽은 자세히 칸.
// 상세 · 예고 · 친구 · 내 정보 · 알림 · 설정 · 작품 도감 · 메자스타 도구는 openPage 로 연다:
//   폰(칸 없음) → 지금처럼 쌓기(push, 오른쪽에서)
//   넓은 화면  → 마지막으로 연 화면의 맞은편 칸에 쌓는다. 처음(아무것도 안 열림)은 오른쪽.
//               왼쪽 칸에 쌓이면 앱 화면을 덮고, 그 칸이 비거나 탭을 누르면 앱 화면이 다시 보인다.
// 2026-12-27 주인: 배틀 추천을 열고 설정을 누르면 배틀 추천이 사라졌고, 뒤로 가면 다 닫혔다 →
// 방금 연 화면은 옆에 그대로 두고, 뒤로는 두 칸을 걸친 연 순서 하나를 거꾸로 닫는다 (한 번에 하나).
// 상태관리 패키지 없이: 칸마다 Navigator(GlobalKey) + 연 순서는 맨 위 PaneHost 의 목록(NavigatorObserver 가 채운다).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'theme.dart';
import 'widgets/routes.dart';

/// 오른쪽 자세히 칸의 Navigator — 넓은 화면에서만 붙어 있다(아니면 currentState == null)
final detailPaneKey = GlobalKey<NavigatorState>();

/// 왼쪽 칸의 Navigator — 앱 화면 위에 덮이는 화면들. 바닥은 투명한 빈 자리
final _leftPaneKey = GlobalKey<NavigatorState>();

/// 칸에 연 화면 하나 (PaneHost 에 연 순서대로)
class _Opened {
  _Opened(this.route, {required this.left, this.id, this.reopen, this.drop});
  Route<dynamic> route;
  final bool left;
  final String? id;

  /// 접혀서 칸이 없어질 때 앱 전체 쌓기로 다시 열기 — openPage 로 연 것만 (칸 안에서 Navigator.push 한 것은 null)
  void Function(NavigatorState root)? reopen;

  /// 다시 열 수 없게 닫힘 → 기다리던 쪽에 null
  final VoidCallback? drop;
}

/// 반반 화면의 연 순서 · 오른쪽 칸에 연 것(id) — MaterialApp.builder 에 둔다
class PaneHost extends StatefulWidget {
  const PaneHost({super.key, required this.child});
  final Widget child;

  @override
  State<PaneHost> createState() => _PaneHostState();
}

class _PaneHostState extends State<PaneHost> {
  /// 두 칸을 걸친 연 순서 (마지막 = 방금 연 것). 칸의 바닥(빈 칸 · 앱 화면 자리)은 넣지 않는다
  final _opened = <_Opened>[];

  /// openPage 가 push 하기 직전에 맡겨 둔 것 — 칸의 observer 가 didPush 에서 찾아 붙인다
  final _pending = <Route<dynamic>, _Opened>{};
  int _version = 0;
  bool _moveQueued = false;

  /// 오른쪽 칸 맨 위의 id → 왼쪽 목록이 같은 줄을 칠한다
  String? get _selected {
    for (final e in _opened.reversed) {
      if (!e.left) return e.id;
    }
    return null;
  }

  bool get _leftOpen => _opened.any((e) => e.left);

  void _changed() {
    if (!mounted) return;
    // 그리는 도중(칸 Navigator 가 처음 붙을 때 등)에 불리면 다음 틀에서
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
      return;
    }
    setState(() => _version++); // STATE: 칸에 연 순서 → 뒤로 · 왼쪽 덮기 · 칠한 줄
  }

  Future<T?> _open<T>(Widget page, {String? id}) {
    final last = _opened.lastOrNull;
    // 방금 연 것을 또 누름(칠해진 카드) → 이미 보이고 있다
    if (id != null && last?.id == id) return Future<T?>.value();
    final left = last != null && !last.left && _leftPaneKey.currentState != null;
    final nav = (left ? _leftPaneKey : detailPaneKey).currentState!;
    final done = Completer<T?>();
    void finish(T? v) {
      if (!done.isCompleted) done.complete(v);
    }

    final route = GpSlideRoute<T>(builder: (_) => page);
    _pending[route] = _Opened(
      route,
      left: left,
      id: id,
      reopen: (root) => root.push(GpSlideRoute<T>(builder: (_) => page)).then(finish),
      drop: () => finish(null),
    );
    nav.push(route).then(finish);
    return done.future;
  }

  void _pushed(Route<dynamic> route, bool left) {
    _opened.add(_pending.remove(route) ?? _Opened(route, left: left));
    _changed();
  }

  void _gone(Route<dynamic> route) {
    _pending.remove(route);
    _opened.removeWhere((e) => e.route == route);
    _changed();
  }

  void _replaced(Route<dynamic>? old, Route<dynamic>? now) {
    for (final e in _opened) {
      if (e.route == old && now != null) {
        e
          ..route = now
          ..reopen = null; // 바뀐 화면은 무엇인지 모른다
      }
    }
    _changed();
  }

  /// 뒤로: 방금 연 것 하나만 닫는다 (그 칸의 maybePop — 화면의 PopScope 도 지킨다)
  void _popLatest() {
    final last = _opened.lastOrNull;
    if (last == null) return;
    (last.left ? _leftPaneKey : detailPaneKey).currentState?.maybePop();
  }

  /// 칸 Navigator 가 사라짐 — 탭 자리를 바꿔 옮겨 붙은 것인지, 접혀서 없어진 것인지는 다음 틀에서 본다.
  /// 접혔으면 연 화면을 연 순서대로 앱 전체 쌓기로 다시 연다 (화면 안 상태 · 칸 안에서 더 연 화면은 없어진다)
  void _paneGone(NavigatorState? root) {
    if (_moveQueued) return;
    _moveQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _moveQueued = false;
      if (detailPaneKey.currentState != null || _leftPaneKey.currentState != null) return;
      final moved = [..._opened];
      _opened.clear();
      _pending.clear();
      for (final e in moved) {
        if (root != null && root.mounted && e.reopen != null) {
          e.reopen!(root);
        } else {
          e.drop?.call();
        }
      }
      if (mounted && moved.isNotEmpty) setState(() => _version++); // STATE: 칸이 없어짐 → 연 순서 비움
    });
  }

  @override
  Widget build(BuildContext context) => _PaneStack(
    host: this,
    version: _version,
    child: _PaneScope(id: _selected, child: widget.child),
  );
}

/// 연 순서가 바뀔 때 다시 그릴 것(뒤로 · 왼쪽 덮기)만 — 목록 카드는 [_PaneScope] 만 본다
class _PaneStack extends InheritedWidget {
  const _PaneStack({required this.host, required this.version, required super.child});
  final _PaneHostState host;
  final int version;

  @override
  bool updateShouldNotify(_PaneStack old) => version != old.version;
}

class _PaneScope extends InheritedWidget {
  const _PaneScope({required this.id, required super.child});
  final String? id;

  @override
  bool updateShouldNotify(_PaneScope old) => id != old.id;
}

_PaneHostState? _hostOf(BuildContext context, {bool listen = false}) => listen
    ? context.dependOnInheritedWidgetOfExactType<_PaneStack>()?.host
    : context.getInheritedWidgetOfExactType<_PaneStack>()?.host;

/// 지금 오른쪽 칸에 열린 것의 id (테스트 · 확인용)
String? paneSelectedId(BuildContext context) => context.getInheritedWidgetOfExactType<_PaneScope>()?.id;

/// 이 id 가 지금 오른쪽 칸에 열려 있나 — 그리는 중에 부르면, 바뀔 때 다시 그려진다
bool isPaneSelected(BuildContext context, String? id) {
  final scope = context.dependOnInheritedWidgetOfExactType<_PaneScope>();
  return id != null && scope != null && detailPaneKey.currentState != null && scope.id == id;
}

/// 반반 화면인가 (칸이 붙어 있나)
bool panesShown() => detailPaneKey.currentState != null;

/// 왼쪽 칸에 화면이 쌓여 앱 화면을 덮고 있나 — 그리는 중에 부르면, 바뀔 때 다시 그려진다
bool leftPaneOpen(BuildContext context) => _hostOf(context, listen: true)?._leftOpen ?? false;

/// 오른쪽 칸에 연 화면이 있나 — 그리는 중에 부르면, 바뀔 때 다시 그려진다
bool rightPaneOpen(BuildContext context) => _hostOf(context, listen: true)?._opened.any((e) => !e.left) ?? false;

/// 왼쪽 칸을 비워 앱 화면으로 (탭을 누를 때 · 컬렉션으로 건너갈 때)
void closeLeftPane() => _leftPaneKey.currentState?.popUntil((r) => r.isFirst);

/// 두 칸 다 비움 (홈 화면 위젯으로 새로 열 때)
void closePanes() {
  closeLeftPane();
  detailPaneKey.currentState?.popUntil((r) => r.isFirst);
}

/// 칸 안쪽 표시 — 여기서 연 화면도 칸 규칙을 따른다
class _InsidePane extends InheritedWidget {
  const _InsidePane({required super.child});

  @override
  bool updateShouldNotify(_InsidePane old) => false;
}

/// 화면 열기: 넓으면 마지막으로 연 화면의 맞은편 칸(처음은 오른쪽), 아니면 쌓기.
/// 닫을 때 Navigator.pop(context, 값) 의 값을 돌려준다
Future<T?> openPage<T>(BuildContext context, Widget page, {String? id}) {
  final host = _hostOf(context);
  final inside = context.getInheritedWidgetOfExactType<_InsidePane>() != null;
  // 앱 셸(맨 아래 화면: 왼쪽 · 서랍 · 손잡이 판)이나 칸 안에서 연 것만 칸으로.
  // 위에 덮인 전체 화면(검색 덮개 · 카메라 결과 · 태그스타 화면 등)에서는 그 위에 쌓기
  final fromShell = ModalRoute.of(context)?.isFirst ?? false;
  if (host == null || detailPaneKey.currentState == null || (!inside && !fromShell)) {
    return Navigator.of(context, rootNavigator: true).push(GpSlideRoute<T>(builder: (_) => page));
  }
  return host._open<T>(page, id: id);
}

/// 칸 Navigator 의 쌓기 · 닫기를 PaneHost 의 연 순서에 옮겨 적는다
class _PaneWatcher extends NavigatorObserver {
  _PaneWatcher(this.host, {required this.left});
  final _PaneHostState? Function() host;
  final bool left;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) host()?._pushed(route, left); // 바닥(빈 칸 · 앱 화면 자리)은 빼고
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => host()?._gone(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => host()?._gone(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => host()?._replaced(oldRoute, newRoute);
}

/// 두 칸 공통: observer · 사라질 때 알리기 (접히면 연 화면을 앱 전체 쌓기로 옮긴다)
mixin _PaneViewState<W extends StatefulWidget> on State<W> {
  bool get left;
  _PaneHostState? _host;
  NavigatorState? _root;
  late final watcher = _PaneWatcher(() => _host, left: left);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host = _hostOf(context);
    _root = Navigator.maybeOf(context, rootNavigator: true);
  }

  @override
  void dispose() {
    _host?._paneGone(_root);
    super.dispose();
  }
}

/// 왼쪽 칸: 앱 화면([child]) 위에 칸 Navigator. 비어 있으면 손가락 · 읽어 주기가 앱 화면으로 간다
class LeftPaneView extends StatefulWidget {
  const LeftPaneView({super.key, required this.child});
  final Widget child;

  @override
  State<LeftPaneView> createState() => _LeftPaneViewState();
}

class _LeftPaneViewState extends State<LeftPaneView> with _PaneViewState {
  @override
  bool get left => true;

  @override
  Widget build(BuildContext context) {
    final covered = leftPaneOpen(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // 덮인 동안 앱 화면은 멈춰 둔다 (상태는 그대로 — 칸이 비면 하던 곳에서 다시)
        TickerMode(
          enabled: !covered,
          child: ExcludeSemantics(excluding: covered, child: widget.child),
        ),
        IgnorePointer(
          ignoring: !covered,
          // 바닥 자리의 ModalBarrier 가 앱 화면의 읽어 주기를 막지 않게
          child: ExcludeSemantics(
            excluding: !covered,
            child: _InsidePane(
              child: ClipRect(
                child: Navigator(
                  key: _leftPaneKey,
                  observers: [watcher],
                  onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand()),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 오른쪽 칸 본체: 칸 Navigator + 아무것도 안 열었을 때 안내 + 두 칸의 뒤로 가기
class DetailPaneView extends StatefulWidget {
  const DetailPaneView({super.key});

  @override
  State<DetailPaneView> createState() => _DetailPaneViewState();
}

class _DetailPaneViewState extends State<DetailPaneView> with _PaneViewState {
  @override
  bool get left => false;

  @override
  Widget build(BuildContext context) {
    final host = _hostOf(context, listen: true);
    return PopScope<Object?>(
      // 안드로이드 뒤로 가기: 두 칸을 걸쳐 방금 연 것부터 하나씩 (다 닫으면 앱의 뒤로)
      canPop: host == null || host._opened.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // 서랍이 열려 있으면 서랍부터 (셸 화면의 PopScope 가 서랍 닫기보다 먼저 불린다)
        final route = ModalRoute.of(context);
        if (route != null && route.willHandlePopInternally) {
          route.navigator?.pop();
          return;
        }
        host?._popLatest();
      },
      child: _InsidePane(
        child: ClipRect(
          child: Navigator(
            key: detailPaneKey,
            observers: [watcher],
            onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => const _EmptyPane()),
          ),
        ),
      ),
    );
  }
}

/// 빈 칸: 옅은 로고만 (QQ 의 펭귄 자리)
class _EmptyPane extends StatelessWidget {
  const _EmptyPane();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Gp.bg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.view_in_ar_outlined, size: 72, color: Gp.ghost),
            SizedBox(height: 10),
            Text(
              'Hobby Atlas',
              style: TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Gp.ghost),
            ),
          ],
        ),
      ),
    );
  }
}
