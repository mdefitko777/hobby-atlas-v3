// 배틀 추천(r_battle_screen)과 순위(r_rank_screen)가 같이 쓰는 싸움 조건 — 같은 상대면 두 화면의 결과가 같아야 한다
// (2026-12-13 주인: 같은 상대인데 남은 HP 가 18 · 25 로 달랐다). 값은 UserStore.mzBattle 한 곳에 남긴다.
// 화면마다 다른 것(탄 로고 · 룰렛 · 찾기 · 리본)은 여기 넣지 않는다.

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../data/user_store.dart' show UserStore;
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter;
import 'r_mezastar_tools.dart';

/// 선공 · 없는 태그 등급 · 같은 포켓몬 수 · 상대와 같은 태그
class MzShared {
  const MzShared({this.first = MzFirst.speed, this.maxStar = 0, this.maxSame = 1, this.self = true});
  final MzFirst first;

  /// 없는 태그는 이 등급까지만 (0 = 전부). 가진 태그는 등급과 상관없이 나온다
  final int maxStar;
  final int maxSame;

  /// 상대와 같은 태그도 우리 팀에 넣을까 — 끄면 가진 태그여도 뺀다 (누른 대로 보이게)
  final bool self;

  bool get isDefault => first == MzFirst.speed && maxStar == 0 && maxSame == 1 && self;

  MzShared copyWith({MzFirst? first, int? maxStar, int? maxSame, bool? self}) => MzShared(
    first: first ?? this.first,
    maxStar: maxStar ?? this.maxStar,
    maxSame: maxSame ?? this.maxSame,
    self: self ?? this.self,
  );

  static MzShared of(Map<String, Object?> m) {
    final star = m['star'], same = m['same'];
    return MzShared(
      first: MzFirst.values.where((f) => f.name == m['first']).firstOrNull ?? MzFirst.speed,
      maxStar: star is int && star >= 3 && star <= 5 ? star : 0,
      maxSame: (same is int ? same : 1).clamp(1, 3),
      self: m['self'] != false,
    );
  }

  /// 처음 값은 적지 않는다
  Map<String, Object?> toJson() => {
    if (first != MzFirst.speed) 'first': first.name,
    if (maxStar > 0) 'star': maxStar,
    if (maxSame != 1) 'same': maxSame,
    if (!self) 'self': false,
  };

  /// [m](UserStore.mzBattle)에서 이 조건만 바꾼 것
  Map<String, Object?> into(Map<String, Object?> m) => {
    for (final e in m.entries)
      if (!const {'first', 'star', 'same', 'self'}.contains(e.key)) e.key: e.value,
    ...toJson(),
  };
}

/// 싸움에 낼 수 있는 태그 — [onlyMine] 이면 구매함, 아니면 한국 도감 전부. 등급 상한 · 거르기 · 숨긴 태그를 뺀다
List<TagCard> mzTeamPool(MzData data, UserStore store, MzShared rules, TagFilter filter, {required bool onlyMine}) {
  final mine = data.mine(store.tagOwned);
  if (onlyMine) {
    return [
      for (final c in mine)
        if (filter.hit(c, store.tagStatus(c.id))) c,
    ];
  }
  final has = {for (final c in mine) c.tagId};
  return [
    for (final c in data.krFighters)
      if (rules.maxStar == 0 || has.contains(c.tagId) || (c.grade ?? 6) <= rules.maxStar)
        if (!store.tagHidden(c.tagId) && filter.hit(c, store.tagStatus(c.id))) c,
  ];
}

/// 조건 줄들 — 두 화면의 설정 시트가 같은 것을 쓴다
class MzRuleRows extends StatelessWidget {
  const MzRuleRows({super.key, required this.rules, required this.onChange});
  final MzShared rules;
  final ValueChanged<MzShared> onChange;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ruleLabel(tr('먼저 치는 쪽')),
        SquareSegments<MzFirst>(
          key: const Key('battle-first-side'),
          values: MzFirst.values,
          current: rules.first,
          child: (f) => Text(
            tr(switch (f) {
              MzFirst.speed => '스피드로',
              MzFirst.us => '우리 먼저',
              MzFirst.them => '상대 먼저',
            }),
          ),
          onPick: (f) => onChange(rules.copyWith(first: f)), // STATE: 선공
        ),
        ruleLabel(tr('없는 태그는 이 등급까지')),
        SquareSegments<int>(
          key: const Key('battle-max-star'),
          values: const [0, 5, 4, 3],
          current: rules.maxStar,
          child: (n) => Text(n == 0 ? tr('전부') : '★$n'),
          onPick: (n) => onChange(rules.copyWith(maxStar: n)), // STATE: 없는 태그 등급 (가진 태그는 그대로)
        ),
        ruleLabel(tr('같은 포켓몬 최대')),
        SquareSegments<int>(
          key: const Key('battle-max-same'),
          values: const [1, 2, 3],
          current: rules.maxSame,
          child: (n) => Text(trf('{n}마리', {'n': '$n'})),
          onPick: (n) => onChange(rules.copyWith(maxSame: n)), // STATE: 같은 포켓몬 최대
        ),
        ruleLabel(tr('상대와 같은 태그')),
        SquareSegments<bool>(
          key: const Key('battle-self'),
          values: const [true, false],
          current: rules.self,
          child: (on) => Text(on ? tr('보기') : tr('숨기기')),
          onPick: (on) => onChange(rules.copyWith(self: on)), // STATE: 상대와 같은 태그를 쓸까
        ),
        ruleLabel(tr('지금 못 구하는 태그')),
        SquareSegments<bool>(
          key: const Key('battle-gone'),
          values: const [true, false],
          current: !store.tagGoneHidden,
          child: (on) => Text(on ? tr('보기') : tr('숨기기')),
          onPick: (on) => store.setTagGoneHidden(!on), // STATE: 못 구하는 태그 숨기기 (도감 · 배틀 추천 · 순위가 같이)
        ),
      ],
    );
  }
}

Widget ruleLabel(String s) => Padding(
  padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
  child: Text(
    s,
    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
  ),
);

/// 순위 화면의 설정 시트 — 바꾸면 바로 [UserStore.mzBattle] 에 적혀 배틀 추천도 같이 바뀐다
Future<void> openSharedRules(BuildContext context, MzData data) => showGpSheet<void>(
  context,
  builder: (context) {
    final store = Marks.of(context).store;
    final rules = MzShared.of(store.mzBattle), filter = TagFilter.fromJson(store.mzBattle['pool']);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MzRuleRows(rules: rules, onChange: (r) => store.setMzBattle(r.into(store.mzBattle))),
          Row(
            children: [
              Expanded(child: ruleLabel(tr('추천에 쓸 태그'))),
              SharedPoolFilter(data: data, filter: filter, onlyMine: false),
            ],
          ),
        ],
      ),
    );
  },
);

/// 배틀 추천과 같이 쓰는 태그 거르기 단추 — 여기서 바꾸면 거기서도 바뀐다
class SharedPoolFilter extends StatelessWidget {
  const SharedPoolFilter({super.key, required this.data, required this.filter, required this.onlyMine});
  final MzData data;
  final TagFilter filter;
  final bool onlyMine;

  @override
  Widget build(BuildContext context) {
    final store = Marks.read(context).store;
    return FilterButton(
      count: filter.count,
      onTap: () async {
        final f = await showTagFilter(
          context,
          cards: onlyMine ? data.mine(store.tagOwned) : data.krFighters,
          status: store.tagStatus,
          initial: filter,
          sets: data.kr.sets,
          gens: true,
        );
        if (f != null) store.setMzBattle({...store.mzBattle}..['pool'] = f.count > 0 ? f.toJson() : null);
      },
    );
  }
}
