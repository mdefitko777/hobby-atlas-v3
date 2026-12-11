// 화면 R-B: 메자스타 배틀 추천 — 이번 상대 3마리를 고르면, 태그 도감 전체(또는 내 구매함)에서 가장 많이 때리는 3장 ·
// 턴마다 칠 태그 · 기믹 쓸 턴 · 서포트 포켓몬을 보여 준다. 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식).
// 화면 상태(상대 · 순서 · 서포트 · 설정)는 기기에 남겨 뒤로 갔다 와도 그대로 (UserStore.mzBattle).
//
// ┌──────── 디자인 가이드 대응표: R-B 배틀 추천 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RB-0  │ _QrStrip                           │ 내 트레이너 ID QR · 서포트 티켓(공식 그림, 펼쳐 고르기) — 누르면 크게 │ P07 · P02 │
// │ RB-1  │ _FoeSlots (그림 + 타입 아이콘 3칸)   │ 상대 3마리 고르기(필터) → 저장 → 칸을 눌러 치는 순서 1 · 2 · 3 │ P06 · P07 │
// │ RB-2  │ SquareSegments ×2 · SwitchListTile ×2 │ 선공 · 같은 포켓몬 최대 · 내 태그만 · 좋은 볼 노리기 (턴은 3) │ P04 │
// │ RB-3  │ (RB-0 안)                           │ 서포트 포켓몬 추천 (타입 배율 순, 첫째 = 추천) │ P07 │
// │ RB-4  │ _TeamRow ×3                        │ 추천 3장: 그림 · 기술 타입 · 기믹 공식 그림 · 상대마다 배율 · 끝난 뒤 HP 원 · 없는 태그 표시 │ P06 · P08 │
// │ RB-5  │ _TurnList · _HitLine               │ 턴 계획(그림): 친 태그 → 상대 HP 원(-%) · 상대 공격 → 우리 HP 원 │ P01 · P10 │
// │ RB-6  │ showGpSheet (_StrikeSheet)          │ 계산 줄: 공격 + 룰렛 ÷ 방어 × 타입 × 같은 타입 × 기술 룰렛 × 기믹 │ P10 │
// │ RB-7  │ _AltRow                             │ 다른 좋은 조합 (그림 3장) 으로 바꿔 보기     │ P07         │
// │ RB-8  │ FilledButton                       │ 저장하면 한 판 기록에 자동으로 · 포획 적으러 가기 │ P07     │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';

import '../data/mezastar_qr.dart';
import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';
import 'r_play_log_screen.dart' show PlayEditScreen;
import 'r_qr_wallet.dart' show addQrPhoto, openQrFull, openTicketFull;

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

/// 계산 (다른 isolate) — 조합이 많으면 1초 가까이 걸려 화면이 멈추지 않게
List<MzPlan> _plan((List<MzFighter>, MzSetup, int) a) => bestPlans(a.$1, a.$2, maxSame: a.$3);

/// 계산 돌리기 — 테스트는 같은 isolate 에서 바로 돌린다
@visibleForTesting
Future<List<MzPlan>> Function(List<MzFighter> pool, MzSetup setup, int maxSame) battlePlanner = (m, s, n) =>
    compute(_plan, (m, s, n));

class _BattleScreenState extends State<BattleScreen> {
  late Future<MzData> _data = loadMzData();
  final List<TagCard?> _foes = [null, null, null];

  /// 저장했나 — 저장 뒤 상대 칸을 누르면 치는 순서 (2026-12-12 주인)
  bool _saved = false;

  /// 치는 순서 (칸 번호, 누른 순서) — 안 누른 칸은 뒤에 칸 순서대로
  final List<int> _order = [];
  MzFirst _first = MzFirst.speed;
  bool _highBalls = false;
  bool _onlyMine = false;
  int _maxSame = 1;
  String? _supportId;

  /// 이 판의 한 판 기록 id ('' = 아직 저장 안 함)
  String _playId = '';
  bool _restored = false;
  List<MzPlan>? _plans;
  int _shown = 0;
  bool _busy = false;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
  }

  // ── 상태 남기기 · 되살리기 ──

  void _restore(MzData data) {
    _restored = true;
    final m = Marks.read(context).store.mzBattle;
    final foes = m['foes'];
    if (foes is List) {
      for (var i = 0; i < 3 && i < foes.length; i++) {
        _foes[i] = data.byTag[foes[i]];
      }
    }
    _saved = m['saved'] == true && _foes.any((c) => c != null);
    final order = m['order'];
    _order
      ..clear()
      ..addAll([
        if (order is List)
          for (final v in order)
            if (v is int && v >= 0 && v < 3 && _foes[v] != null) v,
      ]);
    _first = MzFirst.values.where((f) => f.name == m['first']).firstOrNull ?? MzFirst.speed;
    _highBalls = m['high'] == true;
    _onlyMine = m['mine'] == true;
    final same = m['same'];
    _maxSame = (same is int ? same : 1).clamp(1, 3);
    final support = m['support'];
    _supportId = support is String ? support : null;
    final play = m['play'];
    _playId = play is String ? play : '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recalc(data);
    });
  }

  void _persist() => Marks.read(context).store.setMzBattle({
    'foes': [for (final c in _foes) c?.tagId ?? ''],
    if (_saved) 'saved': true,
    if (_order.isNotEmpty) 'order': [..._order],
    if (_first != MzFirst.speed) 'first': _first.name,
    if (_highBalls) 'high': true,
    if (_onlyMine) 'mine': true,
    if (_maxSame != 1) 'same': _maxSame,
    'support': ?_supportId,
    if (_playId.isNotEmpty) 'play': _playId,
  });

  /// 바꾸고 → 남기고 → 다시 계산
  void _change(MzData data, VoidCallback f, {bool recalc = true}) {
    setState(f);
    _persist();
    if (recalc) _recalc(data);
  }

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    return Scaffold(
      appBar: AppBar(
        title: BarTitle(tr('배틀 추천')),
        actions: [
          IconButton(
            key: const Key('battle-new'),
            tooltip: tr('새 판'),
            icon: const Icon(Icons.restart_alt),
            onPressed: () => _data.then((d) {
              if (!mounted) return;
              _change(d, () {
                _foes.fillRange(0, 3, null); // STATE: 새 판 — 상대 · 순서 · 기록 id 비움
                _order.clear();
                _saved = false;
                _playId = '';
              });
            }),
          ),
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
          if (!_restored) _restore(data);
          final picked = _foes.any((c) => c != null);
          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
            children: [
              _QrStrip(
                data: data,
                foes: _foeFighters(),
                supportId: _supportId,
                onSupport: (id) => _change(data, () => _supportId = id, recalc: false), // STATE: 서포트 고름
              ),
              SectionHeader(tr('이번 상대'), subtitle: _saved ? tr('칸을 눌러 치는 순서 1 · 2 · 3') : ''),
              _FoeSlots(
                foes: _foes,
                order: _saved ? _order : const [],
                onTap: (i) async {
                  if (_saved) {
                    if (_foes[i] == null) return;
                    // STATE: 치는 순서 — 누른 칸은 다음 번호, 다시 누르면 빠짐
                    _change(data, () => _order.contains(i) ? _order.remove(i) : _order.add(i));
                    return;
                  }
                  final c = await pickMzTag(context, data.foePool, title: tr('상대 고르기'));
                  if (c == null || !mounted) return;
                  _change(data, () => _foes[i] = c); // STATE: 상대 칸
                },
                onClear: _saved ? null : (i) => _change(data, () => _foes[i] = null), // STATE: 상대 칸 비우기
              ),
              if (picked)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
                  child: _saved
                      ? OutlinedButton(
                          key: const Key('battle-edit'),
                          onPressed: () => _change(data, () => _saved = false, recalc: false), // STATE: 상대 고치기
                          child: Text(tr('상대 고치기')),
                        )
                      : FilledButton(
                          key: const Key('battle-save'),
                          onPressed: () => _saveFoes(data),
                          child: Text(tr('저장')),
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
                  onPick: (f) => _change(data, () => _first = f), // STATE: 선공
                ),
              ),
              _label(tr('같은 포켓몬 최대')),
              _pad(
                SquareSegments<int>(
                  key: const Key('battle-max-same'),
                  values: const [1, 2, 3],
                  current: _maxSame,
                  child: (n) => Text(trf('{n}마리', {'n': '$n'})),
                  onPick: (n) => _change(data, () => _maxSame = n), // STATE: 같은 포켓몬 최대
                ),
              ),
              SwitchListTile(
                key: const Key('battle-only-mine'),
                title: Text(tr('내 태그만')),
                subtitle: Text(tr('끄면 도감 전체에서 고르고 없는 태그는 「없음」')),
                value: _onlyMine,
                onChanged: (v) => _change(data, () => _onlyMine = v), // STATE: 내 태그만
              ),
              SwitchListTile(
                key: const Key('battle-high-balls'),
                title: Text(tr('좋은 볼 노리기')),
                subtitle: Text(tr('★5 · ★6 태그를 자리에 남기는 쪽으로')),
                value: _highBalls,
                onChanged: (v) => _change(data, () => _highBalls = v), // STATE: 좋은 볼 노리기
              ),
              ..._result(data, store.tagOwned),
            ],
          );
        },
      ),
    );
  }

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 6),
    child: Text(
      s,
      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
    ),
  );

  Widget _pad(Widget w) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: w,
  );

  List<TagCard> _foeCards() => [
    for (final c in _foes)
      if (c != null && c.battle != null) c,
  ];

  List<MzFighter> _foeFighters() => [for (final c in _foeCards()) ?fighterOf(c)];

  List<int> _foeOrder() {
    final picked = [
      for (var i = 0; i < 3; i++)
        if (_foes[i] != null && _foes[i]!.battle != null) i,
    ];
    // 칸 번호 → 엔진 칸 번호 (빈 칸 · 수치 없는 칸은 빠진다)
    final idx = {for (final (k, i) in picked.indexed) i: k};
    final order = [..._order, for (var i = 0; i < 3; i++) i].where(idx.containsKey).toSet().toList();
    return [for (final i in order) idx[i]!];
  }

  /// 고를 수 있는 태그 — 내 태그만이면 구매함, 아니면 도감 전체 (배틀 수치가 있는 것)
  List<TagCard> _pool(MzData data, Set<String> owned) => _onlyMine
      ? data.mine(owned)
      : [
          for (final c in data.byTag.values)
            if (c.battle != null) c,
        ];

  Future<void> _recalc(MzData data) async {
    final foes = _foeFighters();
    final pool = [for (final c in _pool(data, Marks.read(context).store.tagOwned)) ?fighterOf(c)];
    if (foes.isEmpty || pool.isEmpty) {
      setState(() => _plans = null); // STATE: 계산 지움
      return;
    }
    final ask = ++_ask;
    setState(() => _busy = true); // STATE: 계산 중
    final setup = MzSetup(foes: foes, foeOrder: _foeOrder(), first: _first, highBalls: _highBalls);
    final plans = await battlePlanner(pool, setup, _maxSame);
    if (!mounted || ask != _ask) return;
    setState(() {
      _plans = plans; // STATE: 계산 결과
      _shown = 0;
      _busy = false;
    });
  }

  /// 저장 → 한 판 기록에 이 판 (처음이면 새로, 다음부터는 같은 판을 고침) — 2026-12-12 주인: 자동으로 기록에
  void _saveFoes(MzData data, {bool toast = true}) {
    final store = Marks.read(context).store;
    final foes = _foes.whereType<TagCard>().toList();
    if (foes.isEmpty) return;
    final old = _playId.isEmpty ? null : store.mzPlay(_playId);
    final id = old?.id ?? 'mz-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 20)}';
    store.saveMzPlay(
      MzPlay(
        id: id,
        at: old?.at ?? DateTime.now(),
        store: old?.store ?? (mzStores(store.mzPlays).firstOrNull ?? ''),
        startPrice: old?.startPrice ?? mzDefaultPrice,
        foes: [for (final f in foes) f.tagId],
        foeGrades: [for (final f in foes) f.grade ?? 0],
        captures: old?.captures ?? const [],
      ),
    );
    _change(data, () {
      _playId = id; // STATE: 이 판 기록 id
      _saved = true;
      _order.clear();
    }, recalc: false);
    if (toast) showToast(context, tr('한 판 기록에 저장했어요'));
  }

  List<Widget> _result(MzData data, Set<String> owned) {
    final foes = _foeFighters();
    final pool = _pool(data, owned);
    if (pool.isEmpty) {
      return [EmptyView(message: tr('구매함에 메자스타 태그를 넣으면 추천해 드려요'))];
    }
    if (foes.isEmpty) return const [];
    final mineTags = {for (final c in data.mine(owned)) c.tagId};
    final foeCards = _foeCards();
    final missing = _foes.where((c) => c != null && c.battle == null).length;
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
      SectionHeader(
        tr('추천 3장'),
        subtitle: _onlyMine ? trf('구매함 {n}장 중', {'n': '${pool.length}'}) : tr('도감 전체에서'),
        trailing: _busy ? MiniSpinner() : null,
      ),
      if (plan == null && !_busy) EmptyView(message: tr('계산할 수 없어요')),
      if (plan != null) ...[
        _FoeHeader(foeCards),
        for (final (i, f) in plan.team.indexed)
          _TeamRow(
            key: ValueKey('battle-team-$i'),
            card: cardOf(f),
            fighter: f,
            foes: [for (final c in foeCards) fighterOf(c)!],
            left: plan.teamLeft[i],
            missing: !mineTags.contains(f.id),
            onTap: () => _showStrikes(cardOf(f), f, foeCards),
          ),
        SectionHeader(tr('턴 계획')),
        _TurnList(plan: plan, foeCards: foeCards, teamCards: [for (final f in plan.team) cardOf(f)]),
        if (plans!.length > 1) ...[
          SectionHeader(tr('다른 좋은 조합')),
          for (final (i, p) in plans.indexed)
            if (i != _shown)
              _AltRow(
                key: ValueKey('battle-alt-$i'),
                cards: [for (final f in p.team) cardOf(f)],
                missing: [for (final f in p.team) !mineTags.contains(f.id)],
                foesDown: p.foesDown,
                foeCount: foeCards.length,
                onTap: () => setState(() => _shown = i), // STATE: 다른 조합 보기
              ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 20, Gp.gutter, 0),
          child: FilledButton.icon(
            key: const Key('battle-log'),
            icon: const Icon(Icons.edit_note_outlined),
            label: Text(tr('포획 적기')),
            onPressed: () {
              final store = Marks.read(context).store;
              if (_playId.isEmpty || store.mzPlay(_playId) == null) _saveFoes(data, toast: false);
              openPage(context, PlayEditScreen(play: store.mzPlay(_playId), foes: foeCards));
            },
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
    HelpItem(Icons.save_outlined, tr('저장하면 한 판 기록에 이 판이 들어가요')),
  ];
}

/// RB-0 QR 줄: 트레이너 ID · 서포트 티켓 (공식 그림) — 누르면 크게, 아래 펼침으로 다른 티켓
class _QrStrip extends StatelessWidget {
  const _QrStrip({required this.data, required this.foes, required this.supportId, required this.onSupport});
  final MzData data;
  final List<MzFighter> foes;
  final String? supportId;
  final ValueChanged<String> onSupport;

  @override
  Widget build(BuildContext context) {
    final supports = data.supports;
    final byId = {for (final s in supports) s.id: s};
    final ranked = [
      for (final (s, _) in rankSupports([
        for (final s in supports)
          if (s.types.isNotEmpty) MzSupport(id: s.id, type: s.types.first),
      ], foes))
        ?byId[s.id],
      for (final s in supports)
        if (s.types.isEmpty) s,
    ];
    final best = foes.isEmpty ? null : ranked.firstOrNull;
    final card = byId[supportId] ?? best ?? supports.firstOrNull;
    return ListenableBuilder(
      listenable: MzQrStore.instance,
      builder: (context, _) {
        final id = MzQrStore.instance[mzAccountQr];
        return Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _QrTile(
                  key: const Key('battle-id-qr'),
                  label: tr('내 트레이너 ID'),
                  onTap: () =>
                      id == null ? addQrPhoto(context, mzAccountQr) : openQrFull(context, mzAccountQr, tr('내 트레이너 ID')),
                  child: id == null
                      ? Center(
                          child: Text(
                            tr('사진으로 넣기'),
                            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                          ),
                        )
                      : ColoredBox(color: Colors.white, child: CroppedImage(id.bytes, id.box)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: card == null
                    ? const SizedBox.shrink()
                    : Column(
                        children: [
                          _QrTile(
                            key: const Key('battle-support'),
                            label: card.id == best?.id ? tr('추천 서포트') : tr('서포트'),
                            onTap: () => openTicketFull(context, card),
                            child: AppImage(card.image, fit: BoxFit.contain),
                          ),
                          const SizedBox(height: 4),
                          DropdownButton<String>(
                            key: const Key('battle-support-pick'),
                            isExpanded: true,
                            underline: const SizedBox.shrink(),
                            value: card.id,
                            items: [for (final s in ranked) DropdownMenuItem(value: s.id, child: _TicketItem(s))],
                            onChanged: (v) {
                              if (v == null) return;
                              // 같은 티켓을 다시 고르면 크게 (2026-12-12 주인: 다시 누르면 큰 그림)
                              v == card.id ? openTicketFull(context, card) : onSupport(v);
                            },
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TicketItem extends StatelessWidget {
  const _TicketItem(this.card);
  final TagCard card;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(dimension: 28, child: AppImage(card.image, fit: BoxFit.contain)),
      const SizedBox(width: 6),
      if (card.types.isNotEmpty) ...[typeIcon(card.types.first, size: 14), const SizedBox(width: 4)],
      Expanded(
        child: Text(
          card.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
        ),
      ),
    ],
  );
}

class _QrTile extends StatelessWidget {
  const _QrTile({super.key, required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.panel,
    borderRadius: BorderRadius.circular(Gp.radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            SizedBox(
              height: 96,
              child: Center(child: AspectRatio(aspectRatio: 1, child: child)),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 둥근 번호 (치는 순서 · 턴)
class _NumDot extends StatelessWidget {
  const _NumDot(this.n, {super.key, this.size = 24});
  final int n;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Gp.accent, shape: BoxShape.circle),
    child: Text(
      '$n',
      style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Colors.white),
    ),
  );
}

/// RB-1 상대 3칸 — 저장 뒤엔 누른 순서 번호
class _FoeSlots extends StatelessWidget {
  const _FoeSlots({required this.foes, required this.order, required this.onTap, required this.onClear});
  final List<TagCard?> foes;
  final List<int> order;
  final ValueChanged<int> onTap;
  final ValueChanged<int>? onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: foes[i] == null ? _empty(i) : _filled(i, foes[i]!)),
        ],
      ],
    ),
  );

  Widget _empty(int i) => InkWell(
    key: ValueKey('battle-foe-$i'),
    borderRadius: BorderRadius.circular(Gp.radius),
    onTap: () => onTap(i),
    child: Container(
      height: 112,
      decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
      child: Icon(Icons.add, color: Gp.muted),
    ),
  );

  Widget _filled(int i, TagCard c) {
    final n = order.indexOf(i);
    return Stack(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Gp.radius),
            border: Border.all(color: n >= 0 ? Gp.accent : Colors.transparent, width: 2),
          ),
          child: MzTagChip(key: ValueKey('battle-foe-$i'), card: c, size: 80, showTypes: true, onTap: () => onTap(i)),
        ),
        if (n >= 0) Positioned(left: 4, top: 4, child: _NumDot(n + 1, key: ValueKey('battle-foe-order-$i'))),
        if (onClear case final clear?)
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              key: ValueKey('battle-foe-clear-$i'),
              visualDensity: VisualDensity.compact,
              tooltip: tr('비우기'),
              icon: const Icon(Icons.close, size: Gp.iS),
              onPressed: () => clear(i),
            ),
          ),
      ],
    );
  }
}

/// 배율 칸 위 상대 그림 줄 (칸 = 상대 순서)
class _FoeHeader extends StatelessWidget {
  const _FoeHeader(this.foes);
  final List<TagCard> foes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gp.gutter + 68, 0, Gp.gutter + 54, 2),
    child: Row(
      children: [
        for (final (i, c) in foes.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: SizedBox(height: 28, child: AppImage(c.image, fit: BoxFit.contain)),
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
              '×${multLabel(m)}',
              style: TextStyle(fontSize: Gp.t12, color: multColor(m), fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    ],
  );
}

/// 「없음」 표시 (도감 전체에서 고른 태그 중 구매함에 없는 것)
class _MissingMark extends StatelessWidget {
  const _MissingMark();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(color: Gp.danger, borderRadius: BorderRadius.circular(Gp.rSmall)),
    child: Text(
      tr('없음'),
      style: TextStyle(fontSize: Gp.t11, fontWeight: FontWeight.w700, color: Colors.white),
    ),
  );
}

/// 태그 그림 (없는 태그면 흐리게 + 「없음」)
class _TagPic extends StatelessWidget {
  const _TagPic(this.card, {required this.size, this.missing = false});
  final TagCard card;
  final double size;
  final bool missing;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: missing ? 0.55 : 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Gp.radius),
              child: AppImage(card.image, fit: BoxFit.contain),
            ),
          ),
        ),
        if (missing) const Positioned(left: 0, bottom: 0, child: _MissingMark()),
      ],
    ),
  );
}

/// RB-4 추천 태그 한 줄
class _TeamRow extends StatelessWidget {
  const _TeamRow({
    super.key,
    required this.card,
    required this.fighter,
    required this.foes,
    required this.left,
    required this.missing,
    required this.onTap,
  });
  final TagCard card;
  final MzFighter fighter;
  final List<MzFighter> foes;
  final double left;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final move = card.battle!.moves.first;
    final mults = [
      for (final f in foes) typeMult(move.type, f.types) * (fighter.types.contains(move.type) ? mzStab : 1),
    ];
    final gimmick = gimmickIcon(card.battle!.gimmick, size: 18);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 6),
        child: Row(
          children: [
            _TagPic(card, size: 56, missing: missing),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      typeIcon(move.type, size: 16),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          card.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                        ),
                      ),
                      if (gimmick != null) ...[const SizedBox(width: 4), gimmick],
                    ],
                  ),
                  const SizedBox(height: 4),
                  _MultCells(mults),
                ],
              ),
            ),
            const SizedBox(width: 10),
            HpRing(image: card.image, after: left, size: 44, label: false),
          ],
        ),
      ),
    );
  }
}

/// RB-7 다른 좋은 조합 (그림 3장 + 쓰러뜨리는 상대 수 점)
class _AltRow extends StatelessWidget {
  const _AltRow({
    super.key,
    required this.cards,
    required this.missing,
    required this.foesDown,
    required this.foeCount,
    required this.onTap,
  });
  final List<TagCard> cards;
  final List<bool> missing;
  final int foesDown, foeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 6),
      child: Row(
        children: [
          for (final (i, c) in cards.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            _TagPic(c, size: 48, missing: missing[i]),
          ],
          const Spacer(),
          // 쓰러뜨리는 상대 수 = 빨간 점
          for (var i = 0; i < foeCount; i++)
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: i < foesDown ? Gp.danger : Gp.line),
              ),
            ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, color: Gp.muted),
        ],
      ),
    ),
  );
}

/// RB-5 턴 계획 — 그림: 친 태그(기술 타입 · 기믹) → 맞은 쪽 HP 원 (깎인 만큼 옅은 빨강 · -%)
class _TurnList extends StatelessWidget {
  const _TurnList({required this.plan, required this.foeCards, required this.teamCards});
  final MzPlan plan;
  final List<TagCard> foeCards, teamCards;

  @override
  Widget build(BuildContext context) {
    var foeHp = [for (final _ in foeCards) 1.0];
    var teamHp = [for (final _ in teamCards) 1.0];
    final rows = <Widget>[];
    for (final t in plan.turns) {
      final lines = <Widget>[];
      void ours() {
        final h = t.ours;
        if (h == null) return;
        final who = teamCards[h.attacker];
        lines.add(
          _HitLine(
            key: ValueKey('battle-turn-${t.turn}-ours'),
            attacker: who,
            moveType: h.move.type,
            gimmick: h.gimmick == null ? null : who.battle!.gimmick,
            targets: foeCards,
            before: foeHp,
            after: h.left,
          ),
        );
        foeHp = h.left;
      }

      void theirs() {
        final h = t.theirs;
        if (h == null) return;
        lines.add(
          _HitLine(
            key: ValueKey('battle-turn-${t.turn}-theirs'),
            attacker: foeCards[h.attacker],
            moveType: h.move.type,
            foe: true,
            targets: teamCards,
            before: teamHp,
            after: h.left,
          ),
        );
        teamHp = h.left;
      }

      if (t.usFirst) {
        ours();
        theirs();
      } else {
        theirs();
        ours();
      }
      rows.add(
        Container(
          key: ValueKey('battle-turn-${t.turn}'),
          margin: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
          child: Row(
            children: [
              _NumDot(t.turn, size: 26),
              const SizedBox(width: 8),
              Expanded(child: Column(children: lines)),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// 한 번 치기: [attacker] 그림(+ 기술 타입 · 기믹) → [targets] HP 원
class _HitLine extends StatelessWidget {
  const _HitLine({
    super.key,
    required this.attacker,
    required this.moveType,
    required this.targets,
    required this.before,
    required this.after,
    this.gimmick,
    this.foe = false,
  });
  final TagCard attacker;
  final String moveType;
  final String? gimmick;
  final bool foe;
  final List<TagCard> targets;
  final List<double> before, after;

  @override
  Widget build(BuildContext context) {
    final g = gimmick == null ? null : gimmickIcon(gimmick!, size: 18);
    final tint = foe ? Gp.danger : Gp.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 52,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: tint.withValues(alpha: 0.10)),
                    child: ClipOval(child: AppImage(attacker.image, fit: BoxFit.contain)),
                  ),
                ),
                Positioned(right: 0, bottom: 0, child: typeIcon(moveType, size: 18)),
                if (g != null) Positioned(left: 0, top: 0, child: g),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: tint),
          for (final (i, c) in targets.indexed)
            Expanded(
              child: Center(
                child: HpRing(image: c.image, before: before[i], after: after[i], size: 42),
              ),
            ),
        ],
      ),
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
