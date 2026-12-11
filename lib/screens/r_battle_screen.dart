// 화면 R-B: 메자스타 배틀 추천 — 이번 상대 3마리를 고르면, 내 구매함 태그로 가장 많이 때리는 3장 · 턴마다 칠 태그 ·
// 기믹 쓸 턴 · 서포트 포켓몬을 보여 준다. 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식).
//
// ┌──────── 디자인 가이드 대응표: R-B 배틀 추천 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RB-1  │ _FoeSlots (그림 + 이름 3칸)          │ 상대 3마리 고르기 (최신 탄 먼저)            │ P06 · P07   │
// │ RB-2  │ SquareSegments ×3 · SwitchListTile │ 먼저 치는 상대 · 턴 수 3–5 · 선공(스피드 · 우리 · 상대) · 좋은 볼 노리기 │ P04 │
// │ RB-3  │ _SupportCard                       │ 서포트 포켓몬 추천 (타입 배율) · 누르면 QR / 다른 티켓 │ P07 │
// │ RB-4  │ _TeamRow ×3                        │ 고른 3장: 기술 · 상대마다 배율 · 기믹 · 누르면 계산 (RB-6) │ P06 · P08 │
// │ RB-5  │ _TurnList                          │ 턴 계획: 누가 무엇으로 → 상대 남은 HP · 상대 공격 → 우리 남은 HP · 기절 │ P01 · P10 │
// │ RB-6  │ showGpSheet (_StrikeSheet)          │ 계산 줄: 공격 + 룰렛 ÷ 방어 × 타입 × 같은 타입 × 기술 룰렛 × 기믹 │ P10 │
// │ RB-7  │ 다른 조합 줄                        │ 2 · 3위 조합으로 바꿔 보기                  │ P07         │
// │ RB-8  │ FilledButton                       │ 이 판 기록하기 → 한 판 기록 (상대 미리 채움) │ P07         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';

import '../data/mezastar_qr.dart';
import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';
import 'r_play_log_screen.dart' show PlayEditScreen;
import 'r_qr_wallet.dart' show addQrPhoto, openQrFull;

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

/// 계산 (다른 isolate) — 조합이 많으면 1초 가까이 걸려 화면이 멈추지 않게
List<MzPlan> _plan((List<MzFighter>, MzSetup) a) => bestPlans(a.$1, a.$2);

/// 계산 돌리기 — 테스트는 같은 isolate 에서 바로 돌린다
@visibleForTesting
Future<List<MzPlan>> Function(List<MzFighter> mine, MzSetup setup) battlePlanner = (m, s) => compute(_plan, (m, s));

class _BattleScreenState extends State<BattleScreen> {
  late Future<MzData> _data = loadMzData();
  final List<TagCard?> _foes = [null, null, null];
  int _firstFoe = 0;
  int _turns = 3;
  MzFirst _first = MzFirst.speed;
  bool _highBalls = false;
  String? _supportId;
  List<MzPlan>? _plans;
  int _shown = 0;
  bool _busy = false;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(tr('배틀 추천')),
        actions: [
          HelpButton(title: tr('배틀 추천'), items: _help()),
          const SizedBox(width: 6),
        ],
      ),
      body: FutureBuilder<MzData>(
        future: _data,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) {
            return ErrorView(message: '${snap.error}', onRetry: () => setState(() => _data = loadMzData()));
          }
          final data = snap.data!;
          final mine = data.mine(store.tagOwned);
          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
            children: [
              SectionHeader(tr('이번 상대')),
              _FoeSlots(
                foes: _foes,
                onPick: (i) async {
                  final c = await pickMzTag(context, data.foePool, title: tr('상대 고르기'));
                  if (c == null || !mounted) return;
                  setState(() => _foes[i] = c); // STATE: 상대 칸
                  _recalc(data, mine);
                },
                onClear: (i) {
                  setState(() => _foes[i] = null); // STATE: 상대 칸 비우기
                  _recalc(data, mine);
                },
              ),
              const SizedBox(height: 12),
              _label(tr('먼저 치는 상대')),
              _pad(
                SquareSegments<int>(
                  key: const Key('battle-first-foe'),
                  values: const [0, 1, 2],
                  current: _firstFoe,
                  child: (i) => Text(_foes[i]?.name ?? '${i + 1}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onPick: (i) {
                    setState(() => _firstFoe = i); // STATE: 먼저 치는 상대
                    _recalc(data, mine);
                  },
                ),
              ),
              _label(tr('턴 수')),
              _pad(
                SquareSegments<int>(
                  key: const Key('battle-turns'),
                  values: const [3, 4, 5],
                  current: _turns,
                  child: (n) => Text(trf('{n}턴', {'n': '$n'})),
                  onPick: (n) {
                    setState(() => _turns = n); // STATE: 턴 수
                    _recalc(data, mine);
                  },
                ),
              ),
              _label(tr('먼저 치는 쪽')),
              _pad(
                SquareSegments<MzFirst>(
                  key: const Key('battle-first-side'),
                  values: MzFirst.values,
                  current: _first,
                  child: (f) => Text(
                    tr(switch (f) {
                      MzFirst.speed => '스피드로',
                      MzFirst.us => '우리 먼저',
                      MzFirst.them => '상대 먼저',
                    }),
                  ),
                  onPick: (f) {
                    setState(() => _first = f); // STATE: 선공
                    _recalc(data, mine);
                  },
                ),
              ),
              SwitchListTile(
                key: const Key('battle-high-balls'),
                title: Text(tr('좋은 볼 노리기')),
                subtitle: Text(tr('★5 · ★6 태그를 자리에 남기는 쪽으로')),
                value: _highBalls,
                onChanged: (v) {
                  setState(() => _highBalls = v); // STATE: 좋은 볼 노리기
                  _recalc(data, mine);
                },
              ),
              ..._result(data, mine),
            ],
          );
        },
      ),
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 6),
    child: Text(
      s,
      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
    ),
  );

  Widget _pad(Widget w) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: w,
  );

  List<MzFighter> _foeFighters() => [
    for (final c in _foes)
      if (c != null) ?fighterOf(c),
  ];

  List<int> _foeOrder() {
    final picked = [
      for (var i = 0; i < 3; i++)
        if (_foes[i] != null && _foes[i]!.battle != null) i,
    ];
    // 칸 번호 → 엔진 칸 번호 (빈 칸 · 수치 없는 칸은 빠진다)
    final idx = {for (final (k, i) in picked.indexed) i: k};
    final order = [_firstFoe, for (var i = 0; i < 3; i++) i].where(idx.containsKey).toSet().toList();
    return [for (final i in order) idx[i]!];
  }

  Future<void> _recalc(MzData data, List<TagCard> mine) async {
    final foes = _foeFighters();
    final my = [for (final c in mine) ?fighterOf(c)];
    if (foes.isEmpty || my.isEmpty) {
      setState(() => _plans = null); // STATE: 계산 지움
      return;
    }
    final ask = ++_ask;
    setState(() => _busy = true); // STATE: 계산 중
    final setup = MzSetup(foes: foes, foeOrder: _foeOrder(), turns: _turns, first: _first, highBalls: _highBalls);
    final plans = await battlePlanner(my, setup);
    if (!mounted || ask != _ask) return;
    setState(() {
      _plans = plans; // STATE: 계산 결과
      _shown = 0;
      _busy = false;
    });
  }

  List<Widget> _result(MzData data, List<TagCard> mine) {
    final foes = _foeFighters();
    if (mine.isEmpty) {
      return [EmptyView(message: tr('구매함에 메자스타 태그를 넣으면 추천해 드려요'))];
    }
    if (foes.isEmpty) return const [];
    final foeCards = [
      for (final c in _foes)
        if (c != null && c.battle != null) c,
    ];
    final missing = _foes.where((c) => c != null && c.battle == null).length;
    final supports = data.supports;
    final ranked = rankSupports([
      for (final s in supports)
        if (s.types.isNotEmpty) MzSupport(id: s.id, type: s.types.first),
    ], foes);
    final supportCard =
        supports.where((s) => s.id == (_supportId ?? ranked.firstOrNull?.$1.id)).firstOrNull ?? supports.firstOrNull;
    final plans = _plans;
    final plan = plans == null || plans.isEmpty ? null : plans[_shown.clamp(0, plans.length - 1)];
    TagCard cardOf(MzFighter f) => data.byTag[f.id]!;
    return [
      if (missing > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
          child: Text(
            tr('능력치 정보가 없는 상대는 계산에서 뺐어요'),
            style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
          ),
        ),
      if (supportCard != null) ...[
        SectionHeader(tr('서포트 포켓몬')),
        _SupportCard(
          card: supportCard,
          foes: foeCards,
          recommended: supportCard.id == ranked.firstOrNull?.$1.id,
          onTap: () => MzQrStore.instance.has(supportCard.id)
              ? openQrFull(context, supportCard.id, supportCard.name)
              : addQrPhoto(context, supportCard.id),
          onChange: () async {
            final c = await pickMzTag(context, supports, title: tr('서포트 포켓몬'));
            if (c != null && mounted) setState(() => _supportId = c.id); // STATE: 서포트 고름
          },
        ),
      ],
      SectionHeader(
        tr('내 태그에서 고른 3장'),
        subtitle: trf('구매함 {n}장 중', {'n': '${mine.length}'}),
        trailing: _busy ? MiniSpinner() : null,
      ),
      if (plan == null && !_busy) EmptyView(message: tr('계산할 수 없어요')),
      if (plan != null) ...[
        for (final (i, f) in plan.team.indexed)
          _TeamRow(
            key: ValueKey('battle-team-$i'),
            card: cardOf(f),
            fighter: f,
            foes: [for (final c in foeCards) fighterOf(c)!],
            left: plan.teamLeft[i],
            onTap: () => _showStrikes(cardOf(f), f, foeCards),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 2, Gp.gutter, 0),
          child: Text(
            trf('칸 = {names} 순서 · 같은 타입 ×1.2 포함', {'names': foeCards.map((c) => c.name).join(' · ')}),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
        ),
        SectionHeader(tr('턴 계획')),
        _TurnList(plan: plan, foeCards: foeCards, teamCards: [for (final f in plan.team) cardOf(f)]),
        if (plans!.length > 1) ...[
          SectionHeader(tr('다른 조합')),
          for (final (i, p) in plans.indexed)
            if (i != _shown)
              ListTile(
                key: ValueKey('battle-alt-$i'),
                title: Text(p.team.map((f) => cardOf(f).name).join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _shown = i), // STATE: 다른 조합 보기
              ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 20, Gp.gutter, 0),
          child: FilledButton.icon(
            key: const Key('battle-log'),
            icon: const Icon(Icons.edit_note_outlined),
            label: Text(tr('이 판 기록하기')),
            onPressed: () => openPage(context, PlayEditScreen(foes: foeCards)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
          child: Text(
            tr('비공식 · 일본 플레이어 실측 배율과 커뮤니티 능력치로 어림한 값이에요'),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
        ),
      ],
    ];
  }

  void _showStrikes(TagCard card, MzFighter f, List<TagCard> foeCards) => showGpSheet<void>(
    context,
    tall: true,
    builder: (sheet) => _StrikeSheet(card: card, fighter: f, foeCards: foeCards),
  );

  List<HelpItem> _help() => [
    HelpItem(Icons.bolt_outlined, tr('친 태그는 다음 턴에 쉬고, 그다음 턴에 다시 칠 수 있어요')),
    HelpItem(Icons.groups_outlined, tr('기술은 상대 3마리를 모두 같은 피해로 쳐요')),
    HelpItem(Icons.heart_broken_outlined, tr('HP 가 0 이 되면 기절 — 우리 태그도 기절할 수 있어요')),
    HelpItem(Icons.auto_awesome_outlined, tr('메가진화 · 다이맥스 · Z기술은 한 판에 한 번')),
  ];
}

/// RB-1 상대 3칸
class _FoeSlots extends StatelessWidget {
  const _FoeSlots({required this.foes, required this.onPick, required this.onClear});
  final List<TagCard?> foes;
  final ValueChanged<int> onPick, onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: foes[i] == null
                ? InkWell(
                    key: ValueKey('battle-foe-$i'),
                    borderRadius: BorderRadius.circular(Gp.radius),
                    onTap: () => onPick(i),
                    child: Container(
                      height: 112,
                      decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
                      child: Icon(Icons.add, color: Gp.muted),
                    ),
                  )
                : Stack(
                    children: [
                      MzTagChip(
                        key: ValueKey('battle-foe-$i'),
                        card: foes[i]!,
                        size: 80,
                        caption: foes[i]!.types.map((t) => tr(typeLabels[t] ?? t)).join(' · '),
                        onTap: () => onPick(i),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          key: ValueKey('battle-foe-clear-$i'),
                          visualDensity: VisualDensity.compact,
                          tooltip: tr('비우기'),
                          icon: const Icon(Icons.close, size: Gp.iS),
                          onPressed: () => onClear(i),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ],
    ),
  );
}

/// 상대마다 배율 칸 (2.56 · 1.6 · 0.65)
class _MultCells extends StatelessWidget {
  const _MultCells(this.values);
  final List<double> values;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, m) in values.indexed) ...[
        if (i > 0) const SizedBox(width: 4),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: multColor(m).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Gp.rSmall),
            ),
            child: Text(
              multLabel(m),
              style: TextStyle(fontSize: Gp.t12, color: multColor(m), fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    ],
  );
}

/// RB-3 서포트 포켓몬
class _SupportCard extends StatelessWidget {
  const _SupportCard({
    required this.card,
    required this.foes,
    required this.recommended,
    required this.onTap,
    required this.onChange,
  });
  final TagCard card;
  final List<TagCard> foes;
  final bool recommended;
  final VoidCallback onTap, onChange;

  @override
  Widget build(BuildContext context) {
    final type = card.types.firstOrNull ?? '';
    return ThumbRow(
      key: const Key('battle-support'),
      image: card.image,
      title: card.name,
      titleLead: type.isEmpty ? null : typeIcon(type, size: 16),
      subtitle: joinDot([
        card.local,
        if (recommended) tr('이번 상대에게 추천'),
        if (MzQrStore.instance.has(card.id)) tr('누르면 QR') else tr('누르면 QR 넣기'),
      ]),
      trailing: IconButton(
        key: const Key('battle-support-change'),
        tooltip: tr('다른 티켓'),
        icon: const Icon(Icons.swap_horiz),
        onPressed: onChange,
      ),
      onTap: onTap,
    );
  }
}

/// RB-4 고른 태그 한 줄
class _TeamRow extends StatelessWidget {
  const _TeamRow({
    super.key,
    required this.card,
    required this.fighter,
    required this.foes,
    required this.left,
    required this.onTap,
  });
  final TagCard card;
  final MzFighter fighter;
  final List<MzFighter> foes;
  final double left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final move = card.battle!.moves.first;
    final mults = [
      for (final f in foes) typeMult(move.type, f.types) * (fighter.types.contains(move.type) ? mzStab : 1),
    ];
    final gimmick = card.battle!.gimmick;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 6),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 56,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Gp.radius),
                child: AppImage(card.image, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${card.name} · ${move.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                        ),
                      ),
                      const SizedBox(width: 4),
                      typeIcon(move.type, size: 14),
                    ],
                  ),
                  if (gimmick.isNotEmpty)
                    Text(
                      gimmickLabel(gimmick),
                      style: TextStyle(fontSize: Gp.t11, color: Gp.accent),
                    ),
                  const SizedBox(height: 4),
                  _MultCells(mults),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              children: [
                Text(
                  left <= 0 ? tr('기절') : '${(left * 100).round()}%',
                  style: TextStyle(
                    fontSize: Gp.t14,
                    fontWeight: FontWeight.w700,
                    color: left <= 0 ? Gp.danger : Gp.ink,
                  ),
                ),
                Text(
                  tr('끝난 뒤 HP'),
                  style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// RB-5 턴 계획
class _TurnList extends StatelessWidget {
  const _TurnList({required this.plan, required this.foeCards, required this.teamCards});
  final MzPlan plan;
  final List<TagCard> foeCards, teamCards;

  String _hp(List<TagCard> cards, List<double> left) => [
    for (final (i, c) in cards.indexed) '${c.name} ${left[i] <= 0 ? tr('기절') : '${(left[i] * 100).round()}%'}',
  ].join(' · ');

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final t in plan.turns)
        Padding(
          key: ValueKey('battle-turn-${t.turn}'),
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  trf('{n}턴', {'n': '${t.turn}'}),
                  style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in [
                      if (t.usFirst) _ours(t) else _theirs(t),
                      if (t.usFirst) _theirs(t) else _ours(t),
                    ])
                      ?line,
                  ],
                ),
              ),
            ],
          ),
        ),
      if (plan.foesDown > 0 || plan.oursDown > 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: Text(
            trf('상대 {a}마리 쓰러뜨림 · 우리 {b}마리 기절', {'a': '${plan.foesDown}', 'b': '${plan.oursDown}'}),
            style: TextStyle(fontSize: Gp.t12, color: plan.oursDown > 0 ? Gp.danger : Gp.muted),
          ),
        ),
    ],
  );

  Widget? _ours(MzTurn t) {
    final h = t.ours;
    if (h == null) {
      return Text(
        tr('우리: 칠 수 있는 태그가 없어요'),
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
      );
    }
    final who = teamCards[h.attacker];
    final g = h.gimmick;
    final move = who.battle!.moves.where((m) => m.name == h.move.name).firstOrNull;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${who.name} · ${move?.label ?? h.move.name}',
            style: TextStyle(fontWeight: FontWeight.w600, color: Gp.ink),
          ),
          if (g != null)
            TextSpan(
              text: '  ${gimmickLabel(who.battle!.gimmick)}',
              style: TextStyle(color: Gp.accent),
            ),
          TextSpan(
            text: '\n→ ${_hp(foeCards, h.left)}',
            style: TextStyle(color: Gp.muted),
          ),
        ],
      ),
      style: const TextStyle(fontSize: Gp.t12),
    );
  }

  Widget? _theirs(MzTurn t) {
    final h = t.theirs;
    if (h == null) return null;
    final who = foeCards[h.attacker];
    final move = who.battle!.moves.where((m) => m.name == h.move.name).firstOrNull;
    final downs = [
      for (final (i, l) in h.left.indexed)
        if (l <= 0 && h.damage[i] > 0) teamCards[i].name,
    ];
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: trf('상대 {name}', {'name': who.name}),
            style: TextStyle(color: Gp.ink),
          ),
          TextSpan(
            text: ' · ${move?.label ?? h.move.name}',
            style: TextStyle(color: Gp.ink),
          ),
          TextSpan(
            text: '\n→ ${_hp(teamCards, h.left)}',
            style: TextStyle(color: downs.isEmpty ? Gp.muted : Gp.danger),
          ),
        ],
      ),
      style: const TextStyle(fontSize: Gp.t12),
    );
  }
}

/// RB-6 계산 줄
class _StrikeSheet extends StatelessWidget {
  const _StrikeSheet({required this.card, required this.fighter, required this.foeCards});
  final TagCard card;
  final MzFighter fighter;
  final List<TagCard> foeCards;

  @override
  Widget build(BuildContext context) {
    final b = card.battle!;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 24),
      children: [
        Text(
          card.name,
          style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
        ),
        const SizedBox(height: 6),
        Text(
          trf('HP {hp} · 공격 {atk} · 방어 {def} · 특공 {spa} · 특방 {spd} · 스피드 {spe}', {
            'hp': '${b.hp}',
            'atk': '${b.atk}',
            'def': '${b.def}',
            'spa': '${b.spa}',
            'spd': '${b.spd}',
            'spe': '${b.spe}',
          }),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        Text(
          trf('포켓몬 에너지 {e} · 공격 룰렛 최대 {r}', {'e': '${b.energy}', 'r': '${fighter.rouletteMax}'}),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        for (final m in b.moves) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              typeIcon(m.type, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  joinDot([
                    m.label,
                    if (m.gimmick) gimmickLabel(b.gimmick),
                    if (m.category == 'Physical') tr('물리') else if (m.category == 'Special') tr('특수'),
                  ]),
                  style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
                ),
              ),
            ],
          ),
          for (final foe in foeCards)
            if (fighterOf(foe) case final MzFighter f)
              _strikeLine(foe, strike(fighter, fighter.moves[b.moves.indexOf(m)], f), f),
        ],
        const SizedBox(height: 12),
        Text(
          tr('피해 = 40 × (공격 + 룰렛) ÷ 방어 × 타입 × 같은 타입 × 기술 룰렛 — 추정'),
          style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
        ),
      ],
    );
  }

  Widget _strikeLine(TagCard foe, MzStrike s, MzFighter f) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      trf('{foe}: ({off} + {r}) ÷ {def} × {type} × {stab} × {ar}% → HP {pct}%', {
        'foe': foe.name,
        'off': s.off.round().toString(),
        'r': '${s.roulette}',
        'def': s.defStat.round().toString(),
        'type': multLabel(s.type),
        'stab': multLabel(s.stab),
        'ar': s.ar.round().toString(),
        'pct': (s.damage / f.hp * 100).round().toString(),
      }),
      style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
    ),
  );
}
