// 화면 R-HT: 하트 모음 — 메자스타 태그에 단 하트(호감도 1 ~ 3) 단계마다 몇 장인지, 그 단계의 태그 그림 · 이름.
// 2026-12-26 주인: 하트 3단계 · 하트 1개 · 2개 · 3개가 각각 몇 장인지 보는 화면. 배틀 추천 「하트」 가 같은 하트를 쓴다.
//
// ┌──────── 디자인 가이드 대응표: R-HT 하트 모음 ────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명            │ 비즈니스 명칭(한글)                     │ 원칙(P번호) │
// │ HT-1  │ _LevelTile × 3            │ 단계 칸: ♥♥♥ · ♥♥ · ♥ + 장 수 (누르면 그 단계) │ P02         │
// │ HT-2  │ SliverGrid TagCell        │ 그 단계 태그 그림 · 이름 (누르면 태그 상세)    │ P01         │
// └────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../data/user_store.dart' show maxTagHearts;
import '../l10n/l10n.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show TagCell, showTagSheet;
import 'r_mezastar_tools.dart' show MzData, loadMzData;

class HeartScreen extends StatefulWidget {
  const HeartScreen({super.key});

  @override
  State<HeartScreen> createState() => _HeartScreenState();
}

class _HeartScreenState extends State<HeartScreen> {
  late final Future<MzData> _data = loadMzData();

  /// 고른 단계 (3 · 2 · 1)
  int _level = maxTagHearts;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('하트 모음'))),
      body: FutureBuilder<MzData>(
        future: _data,
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) return Center(child: MiniSpinner());
          // 단계 → 태그 (한국 인쇄 먼저, 도감 번호 순)
          final byLevel = <int, List<TagCard>>{};
          for (final MapEntry(key: tag, value: n) in store.tagHearts.entries) {
            if (data.byTag[tag] case final c?) (byLevel[n] ??= []).add(c);
          }
          for (final l in byLevel.values) {
            l.sort((a, b) => a.number.compareTo(b.number));
          }
          if (byLevel.isEmpty) {
            return EmptyView(message: tr('태그 상세에서 하트를 달면 여기에 모여요'));
          }
          final cards = byLevel[_level] ?? const <TagCard>[];
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 14),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      for (var n = maxTagHearts; n >= 1; n--) ...[
                        if (n < maxTagHearts) const SizedBox(width: 8),
                        Expanded(
                          child: _LevelTile(
                            key: ValueKey('heart-level-$n'),
                            level: n,
                            count: byLevel[n]?.length ?? 0,
                            selected: _level == n,
                            onTap: () => setState(() => _level = n), // STATE: 고른 하트 단계
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (cards.isEmpty)
                SliverToBoxAdapter(child: EmptyView(message: tr('이 단계의 태그가 없어요')))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 118,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.66,
                    ),
                    itemCount: cards.length,
                    itemBuilder: (context, i) => TagCell(
                      key: ValueKey('heart-tag-${cards[i].tagId}'),
                      card: cards[i],
                      status: store.tagStatus(cards[i].id),
                      onTap: () => showTagSheet(context, cards[i], book: data.kr),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// HT-1 단계 칸 — 하트 그림 + 장 수
class _LevelTile extends StatelessWidget {
  const _LevelTile({super.key, required this.level, required this.count, required this.selected, required this.onTap});
  final int level, count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: trf('하트 {n}', {'n': '$level'}),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: selected ? Gp.accent : Gp.line, width: selected ? 2 : 1),
        ),
        child: ExcludeSemantics(
          child: Column(
            children: [
              HeartLevel(level, size: 16, compact: true),
              const SizedBox(height: 4),
              Text(
                '$count',
                style: TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w700, color: Gp.ink),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
