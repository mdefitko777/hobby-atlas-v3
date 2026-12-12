// 화면 R-S: 메자스타 통계 — 배틀 기록(UserStore mz_plays)을 모아 기간 · 가게마다 판 수 · 쓴 돈(시작 · 포획 따로),
// 볼마다 잡은 비율, ★5 · ★6 잡은 비율, 교환 찬스, 노린 포켓몬, 날짜마다 쓴 돈. 계산은 lib/logic/mezastar_play.dart.
// 2026-12-12 주인: 긴 설명 글 없이 원 · 그림 · 숫자만. 원 · 막대를 누르면 덜 쓰는 숫자(나온 비율 · 쓴 돈 · 판 수)가 한 줄 나온다.
//
// ┌──────── 디자인 가이드 대응표: R-S 메자스타 통계 ──────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                    │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RS-1  │ UnderlineTab ×3 · 가게 아이콘       │ 기간(전체 · 이번 달 · 최근 7일) · 가게 고르기 시트(가게마다 쓴 돈) │ P04 │
// │ RS-2  │ _Spend                            │ 쓴 돈 · 판 수 · 두 색 막대(시작 · 포획)       │ P01 │
// │ RS-3  │ _StatRing ×4 (공식 볼 그림)         │ 볼마다 잡은 비율 · 잡음/도전, 누르면 나온 비율  │ P06 · P10   │
// │ RS-4  │ _StatRing ★6 · ★5                 │ 상대 등급마다 잡은 비율, 누르면 나온 비율      │ P10 │
// │ RS-7  │ _trades                            │ 교환 찬스: 뜬 수/산 판 · 더 높은 등급 · 같은 등급 수 · 바꾼 그림들 │ P06 · P10 │
// │ RS-6  │ TagTile 격자                       │ 노린 포켓몬: 잡은 비율 · 잡음/도전, 누르면 쓴 돈 │ P06 │
// │ RS-5  │ _DayBars                           │ 날짜마다 쓴 돈 (시작 · 포획 두 색), 누르면 판 수 │ P06         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_tools.dart';
import 'r_play_log_screen.dart' show mzStoreShort;

/// 통계 기간
enum MzRange { all, month, week }

class PlayStatsScreen extends StatefulWidget {
  const PlayStatsScreen({super.key});

  @override
  State<PlayStatsScreen> createState() => _PlayStatsScreenState();
}

class _PlayStatsScreenState extends State<PlayStatsScreen> {
  late final Future<MzData> _data = loadMzData();
  MzRange _range = MzRange.all;
  String? _store;

  /// 눌러서 펼친 칸 (원 · 포켓몬 · 날짜 하나)
  String _open = '';

  void _tap(String k) => setState(() => _open = _open == k ? '' : k); // STATE: 누른 칸 → 숫자 한 줄 더

  static const _pad = EdgeInsets.fromLTRB(Gp.gutter, 22, Gp.gutter, 12);

  Future<void> _pickStore(List<MzPlay> inRange) async {
    final rows = mzByStore(inRange);
    final total = MzTotals.of(inRange);
    final s = await showGpSheet<String>(
      context,
      tall: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        children: [
          for (final (name, t) in [('', total), ...rows])
            ListTile(
              key: ValueKey('stats-store-${name.isEmpty ? '모든 가게' : name}'),
              leading: Icon(
                name.isEmpty ? Icons.apps : Icons.storefront_outlined,
                color: (_store ?? '') == name ? Gp.accent : Gp.muted,
              ),
              title: Text(name.isEmpty ? tr('모든 가게') : name),
              trailing: Text(
                won(t.spend),
                style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
              ),
              selected: (_store ?? '') == name,
              onTap: () => Navigator.pop(sheet, name),
            ),
        ],
      ),
    );
    if (s == null || !mounted) return;
    setState(() => _store = s.isEmpty ? null : s); // STATE: 가게
  }

  @override
  Widget build(BuildContext context) {
    final all = Marks.of(context).store.mzPlays;
    final now = DateTime.now();
    final from = switch (_range) {
      MzRange.all => null,
      MzRange.month => DateTime(now.year, now.month),
      MzRange.week => DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
    };
    final inRange = mzFilter(all, from: from);
    final plays = mzFilter(all, from: from, store: _store);
    final t = MzTotals.of(plays);
    final balls = mzBalls(plays);
    final ballTotal = balls.values.fold(0, (a, v) => a + v.count);
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('메자스타 통계'))),
      body: all.isEmpty
          ? EmptyView(message: tr('아직 배틀 기록이 없어요'))
          : FutureBuilder<MzData>(
              future: _data,
              builder: (context, snap) {
                final data = snap.data;
                return ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
                  children: [
                    Padding(
                      key: const Key('stats-range'),
                      padding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
                      child: Row(
                        children: [
                          for (final r in MzRange.values)
                            UnderlineTab(
                              label: tr(switch (r) {
                                MzRange.all => '전체',
                                MzRange.month => '이번 달',
                                MzRange.week => '최근 7일',
                              }),
                              selected: _range == r,
                              onTap: () => setState(() => _range = r), // STATE: 기간
                            ),
                          const Spacer(),
                          IconButton(
                            key: const Key('stats-store'),
                            tooltip: tr('가게 고르기'),
                            icon: Icon(
                              _store == null ? Icons.storefront_outlined : Icons.storefront,
                              color: _store == null ? Gp.ink : Gp.accent,
                            ),
                            onPressed: () => _pickStore(inRange),
                          ),
                        ],
                      ),
                    ),
                    if (plays.isEmpty)
                      EmptyView(message: tr('이 기간 · 가게에는 기록이 없어요'))
                    else ...[
                      _Spend(t, store: _store),
                      SectionHeader(
                        tr('나온 볼'),
                        padding: _pad,
                        trailing: _Counts([
                          (Icons.catching_pokemon, '${t.caught}/${t.tries}', tr('잡음'), Gp.muted),
                          (Icons.bookmark, '${t.bought}', tr('산 것'), Gp.own),
                        ]),
                      ),
                      _rings([
                        for (final b in MzBall.values)
                          _StatRing(
                            key: ValueKey('stats-ball-${b.name}'),
                            label: tr(b.label),
                            caught: balls[b]!.caught,
                            tries: balls[b]!.tries,
                            color: Gp.own,
                            extra: _open == b.name && ballTotal > 0
                                ? trf('나옴 {p}', {'p': _pct(balls[b]!.count / ballTotal)})
                                : '',
                            onTap: () => _tap(b.name),
                            child: SizedBox.square(dimension: 26, child: AppImage(b.icon, fit: BoxFit.contain)),
                          ),
                      ]),
                      SectionHeader(tr('상대'), padding: _pad),
                      _rings([
                        for (final g in const [6, 5]) _gradeRing(mzGradeRate(plays, g)),
                      ]),
                      ..._trades(plays, data),
                      ..._targets(plays, data),
                      SectionHeader(tr('날짜'), padding: _pad),
                      _DayBars(
                        days: mzByDay(plays).take(30).toList().reversed.toList(),
                        open: _open,
                        onTap: (d) => _tap(d),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _rings(List<Widget> rings) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: TileRow(columns: 4, gap: 12, children: rings),
  );

  Widget _gradeRing(MzGradeRate r) => _StatRing(
    key: ValueKey('stats-grade-${r.grade}'),
    label: '★${r.grade}',
    caught: r.caught,
    tries: r.tries,
    color: Gp.star,
    extra: _open == 'g${r.grade}' && r.appearRate != null ? trf('나옴 {p}', {'p': _pct(r.appearRate!)}) : '',
    onTap: () => _tap('g${r.grade}'),
    child: Text(
      '★${r.grade}',
      style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.star),
    ),
  );

  /// RS-7 교환 찬스 — 떴으면 따로 모아 본다
  List<Widget> _trades(List<MzPlay> plays, MzData? data) {
    final t = mzTrades(plays);
    if (t.chances == 0) return const [];
    Widget grade(int g, {required bool up}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        '★$g',
        style: TextStyle(
          fontSize: Gp.t14,
          fontWeight: up ? FontWeight.w700 : FontWeight.w400,
          color: up ? Gp.star : Gp.muted,
        ),
      ),
    );
    return [
      SectionHeader(
        tr('교환 찬스'),
        key: const Key('stats-trade'),
        padding: _pad,
        trailing: _Counts([
          if (t.up > 0) (Icons.arrow_upward, '${t.up}', tr('더 높은 등급'), Gp.star),
          if (t.same > 0) (Icons.drag_handle, '${t.same}', tr('같은 등급'), Gp.muted),
          (Icons.swap_horiz, '${t.seen}/${t.chances}', tr('뜬 비율'), Gp.muted),
        ]),
      ),
      for (final x in mzTradeList(plays).take(10))
        if ((data?.byTag[mzTagOf(x.gave)], data?.byTag[mzTagOf(x.got)]) case (final a?, final b?))
          Padding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(dimension: 72, child: TagTile(card: a, onTap: null)),
                grade(x.gaveGrade, up: false),
                Icon(Icons.arrow_forward, color: Gp.star),
                grade(x.gotGrade, up: x.gotGrade > x.gaveGrade),
                SizedBox.square(dimension: 72, child: TagTile(card: b, onTap: null)),
              ],
            ),
          ),
    ];
  }

  List<Widget> _targets(List<MzPlay> plays, MzData? data) {
    final rows = mzByTarget(plays);
    if (rows.isEmpty) return const [];
    return [
      SectionHeader(tr('노린 포켓몬'), padding: _pad),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: TileRow(
          columns: 4,
          children: [
            for (final r in rows)
              if (data?.byTag[r.tag] case final card?)
                Column(
                  key: ValueKey('stats-target-${r.tag}'),
                  children: [
                    TagTile(card: card, onTap: () => _tap(r.tag)),
                    const SizedBox(height: 6),
                    _RateText(r.tries - r.fails, r.tries, extra: _open == r.tag ? won(r.spend) : ''),
                  ],
                ),
          ],
        ),
      ),
    ];
  }
}

String _pct(double v) => '${(v * 100).round()}%';

/// RS-2 쓴 돈 + 시작 · 포획 두 색 막대
class _Spend extends StatelessWidget {
  const _Spend(this.t, {required this.store});
  final MzTotals t;
  final String? store;

  @override
  Widget build(BuildContext context) {
    Widget part(Color c, String label, int v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(
          '$label ',
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        Text(
          won(v),
          style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.ink),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 14, Gp.gutter, 0),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  key: const Key('stats-spend'),
                  won(t.spend),
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Gp.ink),
                ),
              ),
              Text(
                joinDot([
                  if (store != null) mzStoreShort(store!),
                  trf('{n}판', {'n': '${t.games}'}),
                ]),
                style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: t.spend == 0
                  ? ColoredBox(color: Gp.soft, child: const SizedBox.expand())
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (t.startSpend > 0)
                          Expanded(
                            flex: t.startSpend,
                            child: ColoredBox(color: Gp.accent),
                          ),
                        if (t.startSpend > 0 && t.captureSpend > 0) const SizedBox(width: 2),
                        if (t.captureSpend > 0)
                          Expanded(
                            flex: t.captureSpend,
                            child: ColoredBox(color: Gp.own),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 24,
            runSpacing: 4,
            children: [part(Gp.accent, tr('시작'), t.startSpend), part(Gp.own, tr('포획'), t.captureSpend)],
          ),
        ],
      ),
    );
  }
}

/// 섹션 머리 오른쪽 작은 아이콘 + 수 (길게 누르면 뜻)
class _Counts extends StatelessWidget {
  const _Counts(this.items);
  final List<(IconData, String, String, Color)> items;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (icon, value, tip, color) in items)
        Tooltip(
          message: tip,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 3),
                Text(
                  value,
                  style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// % · 잡음/도전 · (펼치면 한 줄 더)
class _RateText extends StatelessWidget {
  const _RateText(this.caught, this.tries, {this.extra = ''});
  final int caught, tries;
  final String extra;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        tries == 0 ? '–' : _pct(caught / tries),
        style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
      ),
      Text(
        '$caught/$tries',
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
      ),
      if (extra.isNotEmpty)
        Text(
          extra,
          maxLines: 1,
          style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w600, color: Gp.accent),
        ),
    ],
  );
}

/// RS-3 · RS-4 원 하나 — 채운 만큼 = 잡은 비율
class _StatRing extends StatelessWidget {
  const _StatRing({
    super.key,
    required this.child,
    required this.label,
    required this.caught,
    required this.tries,
    required this.color,
    required this.extra,
    required this.onTap,
  });
  final Widget child;
  final String label, extra;
  final int caught, tries;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Column(
        children: [
          SizedBox.square(
            dimension: 64,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: CircularProgressIndicator(
                      value: tries == 0 ? 0 : caught / tries,
                      strokeWidth: 5,
                      color: color,
                      backgroundColor: Gp.line,
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
          const SizedBox(height: 6),
          _RateText(caught, tries, extra: extra),
        ],
      ),
    ),
  );
}

/// RS-5 날짜마다 막대 (아래 파랑 = 시작, 위 초록 = 포획) — 최근 날짜가 오른쪽 끝
class _DayBars extends StatelessWidget {
  const _DayBars({required this.days, required this.open, required this.onTap});

  /// (날짜, 합계) — 오래된 날부터
  final List<(String, MzTotals)> days;
  final String open;
  final ValueChanged<String> onTap;

  static const _h = 84.0;

  @override
  Widget build(BuildContext context) {
    final top = days.fold(1, (a, d) => math.max(a, d.$2.spend));
    return SizedBox(
      height: _h + 62,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = math.max(64.0, math.min(96.0, (box.maxWidth - Gp.gutter * 2) / days.length));
          return ListView(
            scrollDirection: Axis.horizontal,
            reverse: w * days.length + Gp.gutter * 2 > box.maxWidth, // 넘치면 최근 날짜부터 보이게
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            children: [
              for (final (d, t) in w * days.length + Gp.gutter * 2 > box.maxWidth ? days.reversed : days)
                InkWell(
                  key: ValueKey('stats-day-$d'),
                  onTap: () => onTap(d),
                  child: SizedBox(
                    width: w,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _plain(t.spend),
                          maxLines: 1,
                          style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.ink),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: SizedBox(
                            width: 30,
                            child: Column(
                              children: [
                                Container(height: _h * t.captureSpend / top, color: Gp.own),
                                Container(height: math.max(2, _h * t.startSpend / top), color: Gp.accent),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          open == d ? trf('{n}판', {'n': '${t.games}'}) : _md(d),
                          style: TextStyle(
                            fontSize: Gp.t12,
                            fontWeight: open == d ? FontWeight.w600 : FontWeight.w400,
                            color: open == d ? Gp.accent : Gp.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// 2026-12-01 → 12.1
  static String _md(String day) {
    final p = day.split('-').map(int.tryParse).toList();
    return p.length == 3 ? '${p[1]}.${p[2]}' : day;
  }

  static String _plain(int v) => v.toString().replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');
}
