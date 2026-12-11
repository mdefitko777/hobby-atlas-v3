// 화면 R-S: 메자스타 통계 — 한 판 기록(UserStore mz_plays)을 모아 기간 · 가게마다 판 수 · 쓴 돈(시작 · 포획 따로),
// 나온 볼 · 볼마다 잡은 비율, ★5 · ★6 나온 비율 · 잡은 비율, 포켓몬마다 놓친 횟수를 보여 준다. 계산은 lib/logic/mezastar_play.dart.
//
// ┌──────── 디자인 가이드 대응표: R-S 메자스타 통계 ──────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                    │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RS-1  │ SquareSegments (기간) · 가게 칩     │ 기간(전체 · 이번 달 · 최근 7일) · 가게 고르기 │ P04         │
// │ RS-2  │ StatGroups                        │ 판 수 · 쓴 돈 · 시작 금액 · 포획 금액 · 잡은 비율 │ P01      │
// │ RS-3  │ _BallRow ×4 (공식 볼 아이콘)        │ 볼마다: 나온 횟수 · 잡은 횟수 · 잡은 비율     │ P06 · P10   │
// │ RS-4  │ _GradeRow ★5 · ★6                 │ 나온 비율(상대를 적은 판 기준) · 잡은 비율 — "n판 기준" │ P10 │
// │ RS-5  │ ListTile (가게 · 날짜)              │ 가게마다 · 날짜마다 판 수 · 쓴 돈            │ P06         │
// │ RS-6  │ ListTile (노린 포켓몬)              │ 포켓몬마다 도전 · 놓침 · 쓴 포획 금액 (많이 놓친 순) │ P06 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_tools.dart';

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

  String _pct(double? v) => v == null ? '–' : '${(v * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final all = Marks.of(context).store.mzPlays;
    final now = DateTime.now();
    final from = switch (_range) {
      MzRange.all => null,
      MzRange.month => DateTime(now.year, now.month),
      MzRange.week => DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
    };
    final plays = mzFilter(all, from: from, store: _store);
    final t = MzTotals.of(plays);
    final balls = mzBalls(plays);
    final stores = mzStores(all);
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('메자스타 통계'))),
      body: all.isEmpty
          ? EmptyView(message: tr('한 판 기록을 적으면 여기서 모아 볼 수 있어요'))
          : FutureBuilder<MzData>(
              future: _data,
              builder: (context, snap) {
                final data = snap.data;
                return ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
                  children: [
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
                      child: SquareSegments<MzRange>(
                        key: const Key('stats-range'),
                        values: MzRange.values,
                        current: _range,
                        child: (r) => Text(
                          tr(switch (r) {
                            MzRange.all => '전체',
                            MzRange.month => '이번 달',
                            MzRange.week => '최근 7일',
                          }),
                        ),
                        onPick: (r) => setState(() => _range = r), // STATE: 기간
                      ),
                    ),
                    if (stores.length > 1) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
                          children: [
                            for (final s in [null, ...stores])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  key: ValueKey('stats-store-${s ?? ''}'),
                                  label: Text(s ?? tr('모든 가게')),
                                  selected: _store == s,
                                  onSelected: (_) => setState(() => _store = s), // STATE: 가게
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (plays.isEmpty)
                      EmptyView(message: tr('이 기간 · 가게에는 기록이 없어요'))
                    else ...[
                      _Numbers([
                        (tr('판'), '${t.games}'),
                        (tr('쓴 돈'), won(t.spend)),
                        (tr('잡은 비율'), _pct(t.captures == 0 ? null : t.caught / t.captures)),
                        (tr('시작 금액'), won(t.startSpend)),
                        (tr('포획 금액'), won(t.captureSpend)),
                        (tr('포획'), '${t.caught}/${t.captures}'),
                      ]),
                      SectionHeader(tr('나온 볼')),
                      for (final b in MzBall.values)
                        _BallRow(
                          ball: b,
                          count: balls[b]!.count,
                          caught: balls[b]!.caught,
                          total: balls.values.fold(0, (a, v) => a + v.count),
                        ),
                      SectionHeader(tr('★5 · ★6 상대')),
                      for (final g in const [6, 5]) _gradeRow(mzGradeRate(plays, g)),
                      if (stores.length > 1 && _store == null) ...[
                        SectionHeader(tr('가게마다')),
                        for (final (s, st) in mzByStore(plays))
                          ListTile(
                            dense: true,
                            title: Text(s),
                            subtitle: Text(
                              trf('시작 {a} · 포획 {b}', {'a': won(st.startSpend), 'b': won(st.captureSpend)}),
                            ),
                            trailing: Text(trf('{n}판 · {won}', {'n': '${st.games}', 'won': won(st.spend)})),
                            onTap: () => setState(() => _store = s), // STATE: 가게
                          ),
                      ],
                      SectionHeader(tr('날짜마다')),
                      for (final (d, st) in mzByDay(plays).take(30))
                        ListTile(
                          dense: true,
                          title: Text(d.replaceAll('-', '.')),
                          subtitle: Text(trf('시작 {a} · 포획 {b}', {'a': won(st.startSpend), 'b': won(st.captureSpend)})),
                          trailing: Text(trf('{n}판 · {won}', {'n': '${st.games}', 'won': won(st.spend)})),
                        ),
                      if (mzByTarget(plays) case final rows when rows.isNotEmpty) ...[
                        SectionHeader(tr('노린 포켓몬')),
                        for (final r in rows)
                          if (data?.byTag[r.tag] case final card?)
                            ThumbRow(
                              key: ValueKey('stats-target-${r.tag}'),
                              image: card.image,
                              title: card.name,
                              size: 44,
                              subtitle: trf('도전 {n} · 놓침 {f} · 포획 {won}', {
                                'n': '${r.tries}',
                                'f': '${r.fails}',
                                'won': won(r.spend),
                              }),
                              onTap: () {},
                            ),
                      ],
                    ],
                  ],
                );
              },
            ),
    );
  }

  Widget _gradeRow(MzGradeRate r) => ListTile(
    key: ValueKey('stats-grade-${r.grade}'),
    leading: Text(
      '★${r.grade}',
      style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.star),
    ),
    title: Text(trf('나온 비율 {a} · 잡은 비율 {b}', {'a': _pct(r.appearRate), 'b': _pct(r.catchRate)})),
    subtitle: Text(
      trf('상대를 적은 {n}판 기준 · 포획 {c}/{t}', {'n': '${r.gamesWithFoes}', 'c': '${r.caught}', 't': '${r.tries}'}),
    ),
  );
}

class _BallRow extends StatelessWidget {
  const _BallRow({required this.ball, required this.count, required this.caught, required this.total});
  final MzBall ball;
  final int count, caught, total;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('stats-ball-${ball.name}'),
    leading: SizedBox.square(dimension: 32, child: AppImage(ball.icon, fit: BoxFit.contain)),
    title: Text(tr(ball.label)),
    subtitle: Text(
      trf('{n}번 나옴 ({p}) · {c}번 잡음', {
        'n': '$count',
        'p': total == 0 ? '–' : '${(count / total * 100).round()}%',
        'c': '$caught',
      }),
    ),
    trailing: Text(
      count == 0 ? '–' : '${(caught / count * 100).round()}%',
      style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
    ),
  );
}

/// RS-2 숫자 칸 (3칸씩)
class _Numbers extends StatelessWidget {
  const _Numbers(this.cells);
  final List<(String, String)> cells;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 16, Gp.gutter, 0),
    child: Wrap(
      runSpacing: 12,
      children: [
        for (final (label, value) in cells)
          FractionallySizedBox(
            widthFactor: 1 / 3,
            child: Column(
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
                ),
                Text(
                  label,
                  style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
