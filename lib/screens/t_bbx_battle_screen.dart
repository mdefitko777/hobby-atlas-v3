// 화면 T-B: 베이 배틀 기록 · 통계 — 메자스타 배틀 기록 · 통계와 같은 자리 (2026-12-23 주인: 「mezastar 同款」).
// 기록: 위 = 저장한 조합 사진 줄에서 하나 고르고, 이김 · 짐 줄의 끝난 방법(스핀 1 · 오버 2 · 버스트 2 · 익스트림 3)을 한 번 누르면 한 판.
// 아래 = 날짜마다 판 목록 (지우기 → 되돌리기). 통계: 조합마다 승률 원 · 한 판 평균 점수 · 판 수, 이긴 방법 넷.
// 저장 = UserStore.bbxBattles (lib/bbx/battle.dart, 계정 기기끼리 맞춤).
//
// ┌──────── 디자인 가이드 대응표: T-B 베이 배틀 기록 · 통계 ─────────────────────────────┐
// │ 번호  │ Flutter 위젯명                │ 비즈니스 명칭(한글)                          │ 원칙(P번호) │
// │ TB-1  │ _ComboStrip                   │ 조합 고르기 (사진 + 이름, 마지막에 쓴 것 먼저) │ P07 · P06   │
// │ TB-2  │ _FinishRow ×2                 │ 이김 · 짐 × 스핀 · 오버 · 버스트 · 익스트림 (한 번에 기록) │ P03 │
// │ TB-3  │ _BattleRow + 토스트           │ 한 판 (조합 · 끝난 방법 · 이김/짐) · 지우기(되돌리기) │ P05     │
// │ TB-4  │ UnderlineTab ×3               │ 통계 기간 (전체 · 이번 달 · 최근 7일)          │ P04         │
// │ TB-5  │ _TallyCard                    │ 조합마다 승률 원 · 평균 점수 · 판 수 · 이긴 방법  │ P01 · P10   │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../api.dart';
import '../bbx/bbx.dart';
import '../data/bbx_builder_data.dart';
import '../detail_pane.dart' show openPage;
import '../l10n/l10n.dart';
import '../logic/bbx_builder.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';

/// 끝난 방법 이름 (공식 X 규칙의 말)
String bbxFinishLabel(BbxFinish f) => tr(switch (f) {
  BbxFinish.spin => '스핀',
  BbxFinish.over => '오버',
  BbxFinish.burst => '버스트',
  BbxFinish.xtreme => '익스트림',
});

/// 끝난 방법 색 — 점수가 클수록 짙게 (이김 줄에서만, 짐 줄은 흐리게) · 밤에는 보라를 밝게
Color _finishColor(BbxFinish f) => switch (f) {
  BbxFinish.spin => Gp.accent,
  BbxFinish.over || BbxFinish.burst => GpMode.isDark ? Gp.reserve : Gp.channelColor('beyblade'),
  BbxFinish.xtreme => Gp.danger,
};

// ── 배틀 기록 ──────────────────────────────────────────────────────────────────

/// T-14 배틀 기록 안내
CoachTour get bbxBattleTour => CoachTour('bbx-battle', tr('배틀 기록'), [
  CoachStep(Icons.edit_note_outlined, tr('배틀 기록'), tr('배틀 결과를 적으면 조합마다 승률을 볼 수 있어요.'), card: true),
  CoachStep(Icons.insights_outlined, tr('통계'), tr('통계를 누르면 기간마다 승률을 볼 수 있어요.')),
]);

class BbxBattleScreen extends StatefulWidget {
  const BbxBattleScreen({super.key, this.loaders = const Loaders()});
  final Loaders loaders;

  @override
  State<BbxBattleScreen> createState() => _BbxBattleScreenState();
}

class _BbxBattleScreenState extends State<BbxBattleScreen> {
  late Future<BbxBuilderData> _future = widget.loaders.bbxBuilder(); // STATE: 베이 부품 데이터
  String? _combo;

  void _record(String comboId, bool win, BbxFinish f) {
    final store = Marks.read(context).store;
    final b = BbxBattle(id: bbxNewId('b'), at: DateTime.now().toUtc(), comboId: comboId, win: win, finish: f);
    store.saveBbxBattle(b);
    showToast(
      context,
      '${win ? tr('승리') : tr('패배')} · ${bbxFinishLabel(f)}',
      onUndo: () => store.deleteBbxBattle(b.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(tr('배틀 기록')),
        actions: [
          HelpButton(tour: bbxBattleTour),
          ToolIcon(
            icon: Icons.insights_outlined,
            tip: tr('통계'),
            onTap: () => openPage(context, BbxStatsScreen(loaders: widget.loaders)),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: FutureBuilder<BbxBuilderData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return LoadingView(label: tr('베이 부품 로딩 중…'));
          if (snap.hasError) {
            return ErrorView(
              message: '${snap.error}',
              onRetry: () => setState(() => _future = widget.loaders.bbxBuilder()),
            );
          }
          final cat = snap.data!.catalog;
          final combos = store.bbxCombos;
          if (combos.isEmpty) {
            return EmptyView(message: tr('저장한 조합이 없어요'), icon: Icons.bookmark_border);
          }
          // 마지막에 쓴 조합 먼저
          final last = store.bbxBattles.firstOrNull?.comboId;
          final ordered = [...combos.where((c) => c.id == last), ...combos.where((c) => c.id != last)];
          final pick = _combo != null && store.bbxCombo(_combo!) != null ? _combo! : ordered.first.id;
          final byId = {for (final c in combos) c.id: c};
          final rows = <Widget>[];
          String? day;
          // 날짜 머리 오른쪽: 그날 판 수 · 이김 · 짐 (베이_도구.png)
          final perDay = <String, (int, int)>{};
          for (final b in store.bbxBattles) {
            final (w, l) = perDay[dayKey(b.at.toLocal())] ?? (0, 0);
            perDay[dayKey(b.at.toLocal())] = b.win ? (w + 1, l) : (w, l + 1);
          }
          for (final b in store.bbxBattles) {
            final key = dayKey(b.at.toLocal());
            final d = key.replaceAll('-', '.');
            if (d != day) {
              day = d;
              final (w, l) = perDay[key]!;
              rows.add(
                SectionHeader(
                  d,
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 16, Gp.gutter, 4),
                  trailing: Text(
                    trf('{n}판 · {w}승 {l}패', {'n': w + l, 'w': w, 'l': l}),
                    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                  ),
                ),
              );
            }
            rows.add(
              _BattleRow(
                key: ValueKey('bbx-battle-${b.id}'),
                battle: b,
                combo: byId[b.comboId],
                catalog: cat,
                onDelete: () {
                  final gone = store.deleteBbxBattle(b.id);
                  if (gone != null) showToast(context, tr('지웠어요'), onUndo: () => store.saveBbxBattle(gone));
                },
              ),
            );
          }
          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
            children: [
              _ComboStrip(
                combos: ordered,
                catalog: cat,
                selected: pick,
                onPick: (id) => setState(() => _combo = id), // STATE: 기록할 조합
              ),
              _FinishRow(win: true, onTap: (f) => _record(pick, true, f)),
              _FinishRow(win: false, onTap: (f) => _record(pick, false, f)),
              ...rows,
            ],
          );
        },
      ),
    );
  }
}

/// TB-1 조합 사진 줄
class _ComboStrip extends StatelessWidget {
  const _ComboStrip({required this.combos, required this.catalog, required this.selected, required this.onPick});
  final List<Combo> combos;
  final BbxCatalog catalog;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 118,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(Gp.gutter - 4, 10, Gp.gutter - 4, 6),
      children: [
        for (final c in combos)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              key: ValueKey('bbx-battle-combo-${c.id}'),
              borderRadius: BorderRadius.circular(Gp.radius),
              onTap: () => onPick(c.id),
              child: SizedBox(
                width: 78,
                child: Column(
                  children: [
                    Container(
                      width: 70,
                      height: 70,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Gp.soft,
                        borderRadius: BorderRadius.circular(Gp.radius),
                        border: Border.all(color: c.id == selected ? Gp.accent : Colors.transparent, width: 2),
                      ),
                      child: AppImage(bbxTopImage(c, catalog), fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bbxComboTitle(c, catalog),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Gp.t11,
                        color: c.id == selected ? Gp.accent : Gp.muted,
                        fontWeight: c.id == selected ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// TB-2 이김 · 짐 줄 — 끝난 방법 넷
class _FinishRow extends StatelessWidget {
  const _FinishRow({required this.win, required this.onTap});
  final bool win;
  final ValueChanged<BbxFinish> onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
    child: Row(
      children: [
        SizedBox(
          width: 36,
          child: Text(
            win ? tr('승리') : tr('패배'),
            style: TextStyle(fontWeight: FontWeight.w700, color: win ? Gp.ink : Gp.muted),
          ),
        ),
        for (final f in BbxFinish.values) ...[
          const SizedBox(width: 6),
          Expanded(
            child: Material(
              color: win ? _finishColor(f).withValues(alpha: 0.12) : Gp.soft,
              borderRadius: BorderRadius.circular(Gp.rSmall),
              child: InkWell(
                key: Key('bbx-finish-${win ? 'win' : 'lose'}-${f.json}'),
                borderRadius: BorderRadius.circular(Gp.rSmall),
                onTap: () => onTap(f),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    children: [
                      Text(
                        bbxFinishLabel(f),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: Gp.t12,
                          fontWeight: FontWeight.w600,
                          color: win ? _finishColor(f) : Gp.muted,
                        ),
                      ),
                      Text(
                        '${f.points}',
                        style: TextStyle(fontSize: Gp.t11, color: win ? Gp.muted : Gp.faint),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// TB-3 한 판
class _BattleRow extends StatelessWidget {
  const _BattleRow({
    super.key,
    required this.battle,
    required this.combo,
    required this.catalog,
    required this.onDelete,
  });
  final BbxBattle battle;
  final Combo? combo;
  final BbxCatalog catalog;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = combo;
    final b = battle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 2, 4, 2),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 40,
            child: c == null
                ? Icon(Icons.help_outline, color: Gp.faint)
                : AppImage(bbxTopImage(c, catalog), fit: BoxFit.contain),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              c == null ? tr('삭제 조합') : bbxComboTitle(c, catalog),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c == null ? Gp.faint : Gp.ink),
            ),
          ),
          Text(
            bbxFinishLabel(b.finish),
            style: TextStyle(fontSize: Gp.t12, color: b.win ? _finishColor(b.finish) : Gp.muted),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 28,
            child: Text(
              b.win ? tr('승리') : tr('패배'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: b.win ? Gp.own : Gp.faint),
            ),
          ),
          IconButton(
            tooltip: tr('삭제'),
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline, size: Gp.iM, color: Gp.faint),
          ),
        ],
      ),
    );
  }
}

// ── 통계 ───────────────────────────────────────────────────────────────────────

enum _Range { all, month, week }

class BbxStatsScreen extends StatefulWidget {
  const BbxStatsScreen({super.key, this.loaders = const Loaders()});
  final Loaders loaders;

  @override
  State<BbxStatsScreen> createState() => _BbxStatsScreenState();
}

class _BbxStatsScreenState extends State<BbxStatsScreen> {
  late final Future<BbxBuilderData> _future = widget.loaders.bbxBuilder();
  _Range _range = _Range.all;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final now = DateTime.now();
    final from = switch (_range) {
      _Range.all => null,
      _Range.month => DateTime(now.year, now.month),
      _Range.week => DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
    };
    final battles = [
      for (final b in store.bbxBattles)
        if (from == null || !b.at.toLocal().isBefore(from)) b,
    ];
    final tally = bbxTally(battles);
    final byId = {for (final c in store.bbxCombos) c.id: c};
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('베이 통계'))),
      body: store.bbxBattles.isEmpty
          ? EmptyView(message: tr('아직 배틀 기록이 없어요'))
          : FutureBuilder<BbxBuilderData>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return LoadingView(label: tr('베이 부품 로딩 중…'));
                final cat = snap.data?.catalog;
                return ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
                  children: [
                    Padding(
                      key: const Key('bbx-stats-range'),
                      padding: const EdgeInsets.fromLTRB(8, 0, 4, 4),
                      child: Row(
                        children: [
                          for (final r in _Range.values)
                            UnderlineTab(
                              label: tr(switch (r) {
                                _Range.all => '전체',
                                _Range.month => '이번 달',
                                _Range.week => '최근 7일',
                              }),
                              selected: _range == r,
                              onTap: () => setState(() => _range = r), // STATE: 기간
                            ),
                        ],
                      ),
                    ),
                    if (tally.isEmpty) EmptyView(message: tr('이 기간에는 기록이 없어요')),
                    for (final t in tally)
                      _TallyCard(
                        key: ValueKey('bbx-tally-${t.comboId}'),
                        tally: t,
                        combo: byId[t.comboId],
                        catalog: cat,
                      ),
                  ],
                );
              },
            ),
    );
  }
}

/// TB-5 조합 하나
class _TallyCard extends StatelessWidget {
  const _TallyCard({super.key, required this.tally, required this.combo, required this.catalog});
  final BbxComboTally tally;
  final Combo? combo;
  final BbxCatalog? catalog;

  @override
  Widget build(BuildContext context) {
    final t = tally, c = combo, cat = catalog;
    final pct = (t.winRate * 100).round();
    final most = BbxFinish.values.map((f) => t.winsBy[f] ?? 0).fold(1, (a, b) => b > a ? b : a);
    Widget big(String value, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w800, color: Gp.ink),
        ),
        Text(
          label,
          style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
        ),
      ],
    );
    Widget finish(BbxFinish f) {
      final n = t.winsBy[f] ?? 0;
      return Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              bbxFinishLabel(f),
              style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: n == 0 ? 4 : box.maxWidth * 0.8 * n / most,
                  height: 6,
                  decoration: BoxDecoration(
                    color: n == 0 ? Gp.line : Gp.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 18,
            child: Text(
              '$n',
              style: TextStyle(fontSize: Gp.t11, color: Gp.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    }

    // 베이_도구.png 통계: 테두리 카드 — 조합 사진 · 이름 · 승률 원(가운데 %) / 한 판 평균 · 이긴 판 / 이긴 방법 넷 막대
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: Gp.panel,
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: Gp.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox.square(
                  dimension: 40,
                  child: c != null && cat != null ? AppImage(bbxTopImage(c, cat), fit: BoxFit.contain) : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c == null || cat == null ? tr('삭제 조합') : bbxComboTitle(c, cat),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: Gp.t14,
                      fontWeight: FontWeight.w700,
                      color: c == null ? Gp.faint : Gp.ink,
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: 54,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: t.winRate,
                          strokeWidth: 5,
                          color: Gp.accent,
                          backgroundColor: Gp.line,
                        ),
                      ),
                      Text(
                        '$pct%',
                        style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w800, color: Gp.ink),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                big(t.avgPoints.toStringAsFixed(1), tr('한 판 평균')),
                const SizedBox(width: 28),
                big('${t.wins}/${t.games}', tr('승리 판')),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: finish(BbxFinish.spin)),
                const SizedBox(width: 16),
                Expanded(child: finish(BbxFinish.over)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: finish(BbxFinish.burst)),
                const SizedBox(width: 16),
                Expanded(child: finish(BbxFinish.xtreme)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
