// 화면 C: 채널 바(홈 · 검색 · 캘린더 · 컬렉션 공용) + 채널 관리
//
// ┌──────── 디자인 가이드 대응표: C 채널 ──────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                    │ 비즈니스 명칭(한글)              │ 원칙(P번호)   │
// │ C-0  │ ChannelHeader (CollapsingHeader)  │ 아바타 줄(늘 고정) + 채널 바 (네 탭 공용) · 채널 바가 먼저 접히는 첫 겹 (step 1, S-13) │ P04 · P08 │
// │ C-1  │ ChannelBar (가로 스크롤 텍스트 탭) │ 내 채널 바 (전체 + 내 IP) · 큰 글씨(t16) + 밑줄 = 위의 큰 줄 (아래 탭 줄은 작고 밑줄 없음) · 홈 내용을 좌우로 밀어도 바뀜 │ P06 · P04 │
// │ C-2  │ IconButton(ChannelGlyph 세 줄)     │ 채널 관리 열기                   │ P07 · P03     │
// │ C-3  │ CupertinoPageRoute                │ 오른쪽에서 밀려 들어오는 관리 화면 │ P03           │
// │ C-4  │ LongPressDraggable + DragTarget   │ 내 채널 (길게 눌러 순서 변경)     │ P03 · P07     │
// │ C-5  │ 타일 오른쪽 위 − / + 표시          │ 채널 빼기 · 더하기               │ P06 · P01     │
// │ C-6  │ Text(설명)                        │ "아직 수록 상품 없음" 안내        │ P10 · P01     │
// └──────────────────────────────────────────────────────────────────────────────┘
// 전환: C-2 → C-3 쌓기(push, 오른쪽에서). 바꾼 내용은 바로 앱 셸로 올라가 네 화면이 같이 바뀐다.
// 왜 이렇게: 모든 IP 를 늘 위에 고정하지 않고, 사람마다 자기 채널만 보이게.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../channels.dart';
import '../theme.dart';
import '../widgets.dart';

/// '전체' 칩의 id
const allChannelId = 'all';

/// 채널 바가 있는 화면의 공통 상태 (홈 · 검색 · 캘린더 · 컬렉션):
/// 선택한 채널 · 지금 불러온 범위 · 내 채널이 바뀌면 다시 불러오기.
/// 고른 채널은 앱 셸이 든다 ([shellChannel]) — 채널 맞춰 보기(설정)가 켜져 있으면 네 탭이 같은 채널, 꺼져 있으면
/// 탭마다 따로. 셸이 들고 있어 새 데이터로 탭 화면을 다시 만들어도 고른 채널이 전체로 돌아가지 않는다
mixin ChannelScope<T extends StatefulWidget> on State<T> {
  /// 선택한 채널 (allChannelId = 전체)
  String channel = allChannelId;
  List<String> _loadedFor = const [];

  /// 앱 셸이 내려 준 내 채널 (화면이 widget.myChannels 로 구현)
  List<String> get myChannels;

  /// 앱 셸이 든 이 탭의 채널 (화면이 widget.channel 로 구현, null = 셸 없이 화면만 띄운 테스트)
  String? get shellChannel;

  /// 채널을 고르면 셸에 알린다 (화면이 widget.onChannelChanged 로 구현)
  ValueChanged<String>? get onShellChannel;

  /// '전체'면 내 채널 전부, 아니면 그 채널 하나
  List<String> get scopeIds => channel == allChannelId ? myChannels : [channel];

  /// 범위가 정해졌을 때 데이터를 부르는 곳 (화면이 구현, GET은 api.dart)
  void loadScope(List<String> ids);

  void reloadScope() {
    _loadedFor = [...scopeIds];
    loadScope(_loadedFor);
  }

  /// initState 에서 부른다: 셸이 든 채널로 시작
  void initScope() {
    channel = _valid(shellChannel ?? channel);
    reloadScope();
  }

  String _valid(String id) => id == allChannelId || myChannels.contains(id) ? id : allChannelId;

  void selectChannel(String id) {
    setState(() {
      channel = id; // STATE: 선택 채널 → 그 범위로 다시 GET
      reloadScope();
    });
    onShellChannel?.call(id); // 채널 맞춰 보기면 다른 탭도 이 채널로
  }

  /// 내용 위에서 좌우로 밀면 옆 채널 (전체 → 내 채널 순서, 채널 바와 같은 순서).
  /// 가로로 넘기는 줄 · 배너 위에서 시작하면 그 줄이 먼저 받는다
  Widget channelSwipe(Widget child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragEnd: (d) {
      final v = d.primaryVelocity ?? 0;
      if (v.abs() < 300) return;
      final ids = [allChannelId, ...myChannels];
      final i = ids.indexOf(channel) + (v < 0 ? 1 : -1);
      if (i >= 0 && i < ids.length) selectChannel(ids[i]); // STATE: 밀기 → 옆 채널
    },
    child: child,
  );

  /// didUpdateWidget 에서 부른다: 셸의 채널(다른 탭에서 고른 것)을 따르고, 내 채널에서 빠진 채널을 보고 있었다면 '전체'로
  void syncScope() {
    channel = _valid(shellChannel ?? channel);
    if (scopeIds.join(',') != _loadedFor.join(',')) setState(reloadScope);
  }
}

/// C-0 아바타 줄 + 채널 바 — 네 탭이 같은 머리를 쓴다. 아바타 줄은 늘 고정, 채널 바만 앱 셸의 HeaderCollapse 가 접는다 (S-13)
class ChannelHeader extends StatelessWidget {
  const ChannelHeader({
    super.key,
    required this.leading,
    required this.myChannels,
    required this.selected,
    required this.onSelect,
    required this.onMyChannelsChanged,
  });

  /// 좁은 화면: 아바타 · Lv · 검색 · 알림 줄 (넓은 화면은 측면 탭에 있으므로 null)
  final Widget? leading;
  final List<String> myChannels;
  final String selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<List<String>> onMyChannelsChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 8, 2), child: leading),
        CollapsingHeader(
          child: ChannelBar(
            myChannels: myChannels,
            selected: selected,
            onSelect: onSelect,
            onMyChannelsChanged: onMyChannelsChanged,
          ),
        ),
      ],
    );
  }
}

/// C-1 내 채널 바
class ChannelBar extends StatelessWidget {
  const ChannelBar({
    super.key,
    required this.myChannels,
    required this.selected,
    required this.onSelect,
    required this.onMyChannelsChanged,
  });

  final List<String> myChannels;

  /// allChannelId 또는 채널 id
  final String selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<List<String>> onMyChannelsChanged;

  @override
  Widget build(BuildContext context) {
    final ids = [allChannelId, ...myChannels];
    return SizedBox(
      height: 60,
      child: Row(
        children: [
          Expanded(
            child: ShaderMask(
              // 오른쪽 끝을 흐리게 — 더 있다는 신호
              shaderCallback: (r) => const LinearGradient(
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0, 0.88, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final id in ids)
                    UnderlineTab(
                      label: id == allChannelId ? tr('전체') : tr(channelOf(id).label),
                      selected: id == selected,
                      // 아래 탭 줄과 둘 다 '전체' 로 시작해 똑같아 보였다 (2026-11-21 주인)
                      fontSize: Gp.t16,
                      onTap: () => onSelect(id), // STATE: 선택 채널 → 아래 목록 다시 거름
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            key: const Key('channel-manage'), // 안내 동그라미 자리
            tooltip: tr('채널 관리'),
            icon: ChannelGlyph(), // C-2 P07
            onPressed: () => Navigator.of(context).push(
              GpSlideRoute<void>(
                // C-3 P03
                builder: (_) => ChannelManagerScreen(initial: myChannels, onChanged: onMyChannelsChanged),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

/// C-3 채널 관리
class ChannelManagerScreen extends StatefulWidget {
  const ChannelManagerScreen({super.key, required this.initial, required this.onChanged});

  final List<String> initial;
  final ValueChanged<List<String>> onChanged;

  @override
  State<ChannelManagerScreen> createState() => _ChannelManagerScreenState();
}

class _ChannelManagerScreenState extends State<ChannelManagerScreen> {
  late final List<String> _mine = [...widget.initial];

  void _update(void Function() change) {
    setState(change); // STATE: 내 채널 목록 → 이 화면 두 격자 + 앱 셸의 채널 바
    widget.onChanged([..._mine]);
  }

  void _moveTo(String id, int index) => _update(() {
    _mine.remove(id);
    _mine.insert(index.clamp(0, _mine.length), id);
  });

  @override
  Widget build(BuildContext context) {
    final more = [
      for (final c in allChannels)
        if (!_mine.contains(c.id)) channelOf(c.id),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr('채널'))),
      body: LayoutBuilder(
        builder: (context, box) {
          // 창 너비에 맞춰 3~6열
          final cols = (box.maxWidth / 120).floor().clamp(3, 6);
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              _GroupTitle(title: tr('내 채널'), hint: tr('길게 누르면 순서를 바꿀 수 있어요.')),
              if (_mine.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    tr('아래에서 + 를 눌러 채널을 추가하세요'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Gp.muted),
                  ),
                )
              else
                _Grid(
                  cols: cols,
                  children: [
                    for (final (i, id) in _mine.indexed)
                      DragTarget<String>(
                        // C-4 P03
                        onWillAcceptWithDetails: (d) => d.data != id,
                        onAcceptWithDetails: (d) => _moveTo(d.data, i),
                        builder: (context, cand, _) => LongPressDraggable<String>(
                          data: id,
                          feedback: Material(
                            color: Colors.transparent,
                            child: SizedBox(
                              width: box.maxWidth / cols - 12,
                              height: 96,
                              child: _ChannelTile(channel: channelOf(id), badge: _Badge.none, lifted: true),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.3,
                            child: _ChannelTile(channel: channelOf(id), badge: _Badge.none),
                          ),
                          child: _ChannelTile(
                            channel: channelOf(id),
                            badge: _Badge.remove, // C-5 P06
                            highlighted: cand.isNotEmpty,
                            onTap: () => _update(() => _mine.remove(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 20),
              _GroupTitle(title: tr('더 많은 채널')),
              _Grid(
                cols: cols,
                children: [
                  for (final c in more)
                    _ChannelTile(
                      channel: c,
                      badge: _Badge.add, // C-5 P06
                      onTap: () => _update(() => _mine.add(c.id)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tr('흐린 채널은 아직 상품이 없어요. 추가해 두면 새 상품이 홈에 먼저 떠요.'), // C-6 P10
                style: TextStyle(color: Gp.muted, fontSize: Gp.t12),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.title, this.hint = ''});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    // 다른 화면과 같은 머리: 파란 막대 + 제목, 안내는 오른쪽 (공통화면3_c.png)
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(color: Gp.accent, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hint,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t12, color: Gp.faint),
            ),
          ),
        ],
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.cols, required this.children});
  final int cols;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: cols,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 1.05,
      children: children,
    );
  }
}

/// 처음 열 때 채널 고르기 (W-0, lib/screens/w_first_run_screen.dart) — 채널 관리와 같은 칸.
/// 고른 칸 = 진한 테두리 + ✓, 안 고른 칸 = 빈 동그라미
class ChannelPickGrid extends StatelessWidget {
  const ChannelPickGrid({super.key, required this.picked, required this.onToggle});
  final Set<String> picked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => _Grid(
      cols: (box.maxWidth / 120).floor().clamp(3, 6),
      children: [
        for (final c in allChannels)
          KeyedSubtree(
            key: ValueKey('pick-channel-${c.id}'),
            child: _ChannelTile(
              channel: channelOf(c.id),
              badge: picked.contains(c.id) ? _Badge.check : _Badge.empty,
              highlighted: picked.contains(c.id),
              onTap: () => onToggle(c.id),
            ),
          ),
      ],
    ),
  );
}

enum _Badge { add, remove, check, empty, none }

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.channel,
    required this.badge,
    this.onTap,
    this.highlighted = false,
    this.lifted = false,
  });

  final Channel channel;
  final _Badge badge;
  final VoidCallback? onTap;
  final bool highlighted;
  final bool lifted;

  /// 파란 동그라미 (✓ — 처음 고르기), 아니면 흰 동그라미 + 회색 테두리 (− · + · 빈 칸)
  bool get _filled => badge == _Badge.check;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            // 회색 평평한 칸 (공통화면3_c.png) — 끌어 올린 칸만 그림자
            decoration: BoxDecoration(
              color: Gp.soft,
              borderRadius: BorderRadius.circular(Gp.radius),
              border: highlighted ? Border.all(color: Gp.accent, width: 1.5) : null,
              boxShadow: lifted ? [BoxShadow(color: Gp.shadow, blurRadius: 24, offset: Offset(0, 10))] : null,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 흐린 채널 = 아직 상품 없음
                  Opacity(
                    opacity: channel.hasData ? 1 : 0.45,
                    child: CircleThumb(image: channel.image, label: tr(channel.label)),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      tr(channel.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: Gp.t12, color: channel.hasData ? Gp.ink : Gp.faint),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (badge != _Badge.none)
          Positioned(
            top: 7,
            right: 7,
            child: IgnorePointer(
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _filled ? Gp.accent : Gp.panel,
                  border: Border.all(color: _filled ? Gp.accent : Gp.faint),
                ),
                child: badge == _Badge.empty
                    ? null
                    : Icon(
                        switch (badge) {
                          _Badge.remove => Icons.remove,
                          _Badge.check => Icons.check,
                          _ => Icons.add,
                        },
                        size: 12,
                        color: _filled ? Colors.white : Gp.muted,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}
