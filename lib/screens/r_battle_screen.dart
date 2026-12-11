// 화면 R-B: 메자스타 배틀 추천 — 이번 상대 3마리를 고르면, 태그 도감 전체(또는 내 구매함)에서 가장 많이 때리는 3장 ·
// 턴마다 칠 태그 · 기믹 쓸 턴 · 서포트 포켓몬을 보여 준다. 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식).
// 화면 상태(상대 · 순서 · 서포트 · 설정)는 기기에 남겨 뒤로 갔다 와도 그대로 (UserStore.mzBattle).
//
// ┌──────── 디자인 가이드 대응표: R-B 배틀 추천 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RB-0  │ _QrStrip                           │ 내 트레이너 ID QR · 서포트 티켓(공식 그림, 펼쳐 고르기) — 누르면 크게 │ P07 · P02 │
// │ RB-1  │ _FoeSlots (그림 + 타입 아이콘 3칸)   │ 상대 3마리 고르기(필터: 탄 · 세대 · 등급 · 타입) · 왼쪽 위 숫자 = 상대가 치는 순서 · 저장 → 한 판 기록 │ P06 · P07 │
// │ RB-2  │ _ToggleBox · 설정 시트 · FilterButton │ 추천 3장 줄 끝: 내 태그만 · 선공/같은 포켓몬 최대 · 추천 태그 필터(탄 · 세대) — 턴은 3 │ P04 │
// │ RB-3  │ (RB-0 안)                           │ 서포트 포켓몬 추천 (타입 배율 순, 첫째 = 추천) │ P07 │
// │ RB-4  │ _TeamRow ×3 · _Why                 │ 추천 3장: 그림 · 기술 타입 · 기믹 공식 그림 · 상대마다 배율 · 끝난 뒤 HP 원 · 「없음」 · 왜 이 조합 │ P06 · P08 │
// │ RB-5  │ _TurnList · _HitLine · _RouletteRow │ 턴 계획(그림): 친 태그 → 상대 HP 원(-%) · 상대 공격 → 우리 HP 원 · 나온 공격 룰렛 → 남은 턴 다시 짜기 │ P01 · P10 │
// │ RB-6  │ showGpSheet (_StrikeSheet)          │ 계산 줄: 공격 + 룰렛 ÷ 방어 × 타입 × 같은 타입 × 기술 룰렛 × 기믹 │ P10 │
// │ RB-7  │ _AltRow                             │ 다른 좋은 조합 (그림 3장 + 왜: 쓰러뜨림 · 기절 · 피해 차이 · 없는 태그) │ P07 │
// │ RB-8  │ FilledButton                       │ 포획 적기 → 한 판 기록 (이 판)               │ P07     │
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
import '../models.dart' show CollectStatus;
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter, typeIcon;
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

  /// 상대가 치는 순서 (칸 번호, 고른 칸 전부) — 칸 옆 숫자로 바꾼다 (2026-12-12 주인)
  final List<int> _order = [];
  MzFirst _first = MzFirst.speed;
  bool _onlyMine = false;
  int _maxSame = 1;

  /// 추천에 쓸 태그 거르기 (탄 · 세대 · 등급 · 타입) — 아직 안 나온 세대를 빼려고
  TagFilter _poolFilter = TagFilter();
  String? _supportId;

  /// 이 판의 한 판 기록 id ('' = 아직 저장 안 함)
  String _playId = '';
  bool _restored = false;
  List<MzPlan>? _plans;
  MzSetup? _setup;
  int _shown = 0;

  /// 판 중에 넣은 룰렛 (턴 0부터 → 나온 칸) · 그걸로 남은 턴을 다시 짠 계획
  final Map<int, int> _roulette = {};
  MzPlan? _live;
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
    final order = m['order'];
    _order
      ..clear()
      ..addAll([
        if (order is List)
          for (final v in order)
            if (v is int && v >= 0 && v < 3) v,
      ]);
    _normOrder();
    _first = MzFirst.values.where((f) => f.name == m['first']).firstOrNull ?? MzFirst.speed;
    _onlyMine = m['mine'] == true;
    final same = m['same'];
    _maxSame = (same is int ? same : 1).clamp(1, 3);
    _poolFilter = TagFilter.fromJson(m['pool']);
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
    if (_order.isNotEmpty) 'order': [..._order],
    if (_first != MzFirst.speed) 'first': _first.name,
    if (_onlyMine) 'mine': true,
    if (_maxSame != 1) 'same': _maxSame,
    if (_poolFilter.count > 0) 'pool': _poolFilter.toJson(),
    'support': ?_supportId,
    if (_playId.isNotEmpty) 'play': _playId,
  });

  /// 바꾸고 → 남기고 → 다시 계산
  void _change(MzData data, VoidCallback f, {bool recalc = true}) {
    setState(() {
      f();
      _normOrder();
    });
    _persist();
    if (recalc) _recalc(data);
  }

  /// 순서에서 빈 칸을 빼고, 새로 고른 칸은 끝에
  void _normOrder() {
    _order.removeWhere((i) => _foes[i] == null);
    for (var i = 0; i < 3; i++) {
      if (_foes[i] != null && !_order.contains(i)) _order.add(i);
    }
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
              SectionHeader(tr('이번 상대'), subtitle: picked ? tr('숫자 = 상대가 치는 순서 (누르면 바꿈)') : ''),
              _FoeSlots(
                foes: _foes,
                order: _order,
                onTap: (i) async {
                  final c = await pickMzTag(context, data.foePool, title: tr('상대 고르기'), sets: data.kr.sets);
                  if (c == null || !mounted) return;
                  _change(data, () => _foes[i] = c); // STATE: 상대 칸
                },
                onClear: (i) => _change(data, () => _foes[i] = null), // STATE: 상대 칸 비우기
                onOrder: (slot, n) => _change(data, () {
                  // STATE: 상대가 치는 순서 — 고른 번호 자리로 옮긴다 (나머지는 밀림)
                  _order
                    ..remove(slot)
                    ..insert((n - 1).clamp(0, _order.length), slot);
                }),
              ),
              if (picked)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
                  child: FilledButton(
                    key: const Key('battle-save'),
                    onPressed: () => _saveFoes(data),
                    child: Text(tr('저장')),
                  ),
                ),
              ..._result(data, store.tagOwned, store.tagStatus),
            ],
          );
        },
      ),
    );
  }

  List<TagCard> _foeCards() => _foes.whereType<TagCard>().toList();

  /// 엔진 칸 = 칸 번호 순서 (화면 칸과 같게)
  List<TagCard> _slotCards() => [
    for (final c in _foes)
      if (c != null && c.battle != null) c,
  ];

  List<MzFighter> _foeFighters() => [for (final c in _slotCards()) ?fighterOf(c)];

  List<int> _foeOrder() {
    final picked = [
      for (var i = 0; i < 3; i++)
        if (_foes[i] != null && _foes[i]!.battle != null) i,
    ];
    // 칸 번호 → 엔진 칸 번호 (빈 칸 · 수치 없는 칸은 빠진다)
    final idx = {for (final (k, i) in picked.indexed) i: k};
    return [for (final i in _order) ?idx[i]];
  }

  /// 고를 수 있는 태그 — 내 태그만이면 구매함, 아니면 한국 도감 (배틀 수치가 있는 것) · 필터
  List<TagCard> _pool(MzData data, Set<String> owned, CollectStatus Function(String) status) {
    final seen = <String>{};
    final base = _onlyMine
        ? data.mine(owned)
        : [
            for (final c in data.kr.cards)
              if (!c.isSupport && c.battle != null && seen.add(c.tagId)) c,
          ];
    return [
      for (final c in base)
        if (_poolFilter.hit(c, status(c.id))) c,
    ];
  }

  Future<void> _recalc(MzData data) async {
    final store = Marks.read(context).store;
    final foes = _foeFighters();
    final pool = [for (final c in _pool(data, store.tagOwned, store.tagStatus)) ?fighterOf(c)];
    if (foes.isEmpty || pool.isEmpty) {
      setState(() {
        _plans = null; // STATE: 계산 지움
        _live = null;
        _roulette.clear();
      });
      return;
    }
    final ask = ++_ask;
    setState(() => _busy = true); // STATE: 계산 중
    final setup = MzSetup(foes: foes, foeOrder: _foeOrder(), first: _first);
    final plans = await battlePlanner(pool, setup, _maxSame);
    if (!mounted || ask != _ask) return;
    setState(() {
      _plans = plans; // STATE: 계산 결과 · 룰렛은 새 계획이라 비움
      _setup = setup;
      _shown = 0;
      _roulette.clear();
      _live = null;
      _busy = false;
    });
  }

  /// 판 중에 나온 룰렛 → 그 턴까지는 그대로, 남은 턴만 다시 짠다. 같은 칸을 다시 누르면 뺀다
  void _setRoulette(int turn, int value) {
    final plans = _plans, setup = _setup;
    if (plans == null || plans.isEmpty || setup == null) return;
    setState(() {
      final cur = _live ?? plans[_shown];
      _roulette[turn] == value ? _roulette.remove(turn) : _roulette[turn] = value; // STATE: 룰렛 칸
      if (_roulette.isEmpty) {
        _live = null;
        return;
      }
      final last = _roulette.keys.reduce(math.max);
      _live = bestForTeam(
        cur.team,
        setup,
        fixed: cur.order.take(last + 1).toList(),
        fixedGimmick: {
          for (final e in cur.gimmickTurn.entries)
            if (e.value <= last) e.value: e.key,
        },
        roulette: {..._roulette},
      );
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
    _change(data, () => _playId = id, recalc: false); // STATE: 이 판 기록 id
    if (toast) showToast(context, tr('한 판 기록에 저장했어요'));
  }

  Future<void> _openSettings(MzData data) => showGpSheet<void>(
    context,
    builder: (sheet) => StatefulBuilder(
      builder: (context, setSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(tr('먼저 치는 쪽')),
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
                _change(data, () => _first = f); // STATE: 선공
                setSheet(() {});
              },
            ),
            _label(tr('같은 포켓몬 최대')),
            SquareSegments<int>(
              key: const Key('battle-max-same'),
              values: const [1, 2, 3],
              current: _maxSame,
              child: (n) => Text(trf('{n}마리', {'n': '$n'})),
              onPick: (n) {
                _change(data, () => _maxSame = n); // STATE: 같은 포켓몬 최대
                setSheet(() {});
              },
            ),
          ],
        ),
      ),
    ),
  );

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
    child: Text(
      s,
      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
    ),
  );

  List<Widget> _result(MzData data, Set<String> owned, CollectStatus Function(String) status) {
    final foes = _foeFighters();
    final pool = _pool(data, owned, status);
    final mineTags = {for (final c in data.mine(owned)) c.tagId};
    final slotCards = _slotCards();
    final missing = _foes.where((c) => c != null && c.battle == null).length;
    final plans = _plans;
    final base = plans == null || plans.isEmpty ? null : plans[_shown.clamp(0, plans.length - 1)];
    final plan = _live ?? base;
    TagCard cardOf(MzFighter f) => data.byTag[f.id]!;
    int missingIn(MzPlan p) => p.team.where((f) => !mineTags.contains(f.id)).length;
    final header = SectionHeader(
      tr('추천 3장'),
      subtitle: _onlyMine ? trf('구매함 {n}장 중', {'n': '${pool.length}'}) : trf('한국 도감 {n}장 중', {'n': '${pool.length}'}),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_busy) ...[MiniSpinner(), const SizedBox(width: 6)],
          _ToggleBox(
            key: const Key('battle-only-mine'),
            on: _onlyMine,
            label: tr('내 태그만'),
            onTap: () => _change(data, () => _onlyMine = !_onlyMine), // STATE: 내 태그만
          ),
          IconButton(
            key: const Key('battle-settings'),
            tooltip: tr('설정'),
            icon: const Icon(Icons.tune),
            onPressed: () => _openSettings(data),
          ),
          FilterButton(
            key: const Key('battle-pool-filter'),
            count: _poolFilter.count,
            onTap: () async {
              final f = await showTagFilter(
                context,
                cards: _onlyMine ? data.mine(owned) : _pool(data, owned, status).toList(),
                status: status,
                initial: _poolFilter,
                sets: data.kr.sets,
                gens: true,
              );
              if (f != null && mounted) _change(data, () => _poolFilter = f); // STATE: 추천 태그 거르기
            },
          ),
        ],
      ),
    );
    if (pool.isEmpty) {
      return [header, EmptyView(message: _onlyMine ? tr('구매함에 메자스타 태그를 넣으면 추천해 드려요') : tr('맞는 태그 없음'))];
    }
    if (foes.isEmpty) return [header];
    return [
      header,
      if (missing > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 4),
          child: Text(
            tr('능력치 정보가 없는 상대는 계산에서 뺐어요'),
            style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
          ),
        ),
      if (plan == null && !_busy) EmptyView(message: tr('계산할 수 없어요')),
      if (plan != null && base != null) ...[
        _FoeHeader(slotCards),
        for (final (i, f) in plan.team.indexed)
          _TeamRow(
            key: ValueKey('battle-team-$i'),
            card: cardOf(f),
            fighter: f,
            foes: foes,
            left: plan.teamLeft[i],
            missing: !mineTags.contains(f.id),
            onTap: () => _showStrikes(cardOf(f), f, slotCards),
          ),
        _Why(
          key: const Key('battle-why'),
          title: tr('왜 이 조합?'),
          lines: planReasons(plan, foes, missing: missingIn(plan)),
        ),
        SectionHeader(
          tr('턴 계획'),
          subtitle: _live != null ? tr('넣은 룰렛으로 남은 턴을 다시 짰어요') : tr('나온 룰렛을 누르면 남은 턴을 다시 짜요'),
          trailing: _roulette.isEmpty
              ? null
              : TextButton(
                  key: const Key('battle-roulette-clear'),
                  onPressed: () => setState(() {
                    _roulette.clear(); // STATE: 룰렛 지움 → 처음 계획
                    _live = null;
                  }),
                  child: Text(tr('룰렛 지우기')),
                ),
        ),
        _TurnList(
          plan: plan,
          foeCards: slotCards,
          teamCards: [for (final f in plan.team) cardOf(f)],
          roulette: _roulette,
          onRoulette: _setRoulette,
        ),
        if (plans!.length > 1) ...[
          SectionHeader(tr('다른 좋은 조합'), subtitle: tr('누르면 그 조합으로')),
          for (final (i, p) in plans.indexed)
            if (i != _shown)
              _AltRow(
                key: ValueKey('battle-alt-$i'),
                cards: [for (final f in p.team) cardOf(f)],
                missing: [for (final f in p.team) !mineTags.contains(f.id)],
                foesDown: p.foesDown,
                foeCount: slotCards.length,
                reasons: altReasons(p, base, foes, missing: missingIn(p), refMissing: missingIn(base)),
                onTap: () => setState(() {
                  _shown = i; // STATE: 다른 조합 보기 · 룰렛은 그 조합에 맞지 않아 비움
                  _roulette.clear();
                  _live = null;
                }),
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
              openPage(context, PlayEditScreen(play: store.mzPlay(_playId), foes: _foeCards()));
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
    HelpItem(Icons.account_tree_outlined, tr('누가 칠지는 3턴 순서를 모두 해 보고, 상대에게 준 피해 합 · 쓰러뜨린 수가 가장 크고 우리 기절이 적은 순서를 골라요')),
    HelpItem(Icons.casino_outlined, tr('판 중에 나온 룰렛 칸을 누르면 그 턴까지는 그대로 두고 남은 턴을 다시 짜요')),
    HelpItem(Icons.heart_broken_outlined, tr('HP 가 0 이 되면 기절 — 우리 태그도 기절할 수 있어요')),
    HelpItem(Icons.auto_awesome_outlined, tr('메가진화 · 다이맥스 · Z기술은 한 판에 한 번')),
    HelpItem(Icons.save_outlined, tr('저장하면 한 판 기록에 이 판이 들어가요')),
  ];
}

/// 계획 설명 줄 — 쓰러뜨린 수 · 평균 깎은 HP · 우리 기절 · 굉장한 타입 · 없는 태그 (화면 · 테스트)
List<String> planReasons(MzPlan p, List<MzFighter> foes, {int missing = 0}) {
  final avg = p.foeLeft.isEmpty ? 0 : p.foeLeft.fold(0.0, (a, l) => a + (1 - l)) / p.foeLeft.length * 100;
  final strong = p.team.where((f) => foes.any((foe) => typeMult(f.main.type, foe.types) > 1.05)).length;
  return [
    if (p.foesDown > 0)
      trf('상대 {n}마리 쓰러뜨림', {'n': '${p.foesDown}'})
    else
      trf('상대 HP 평균 {p}% 깎음', {'p': '${avg.round()}'}),
    if (p.oursDown > 0) trf('우리 {n}마리 기절', {'n': '${p.oursDown}'}) else tr('우리 기절 없음'),
    if (strong > 0) trf('상대에게 굉장한 타입 {n}장', {'n': '$strong'}),
    if (missing > 0) trf('없는 태그 {n}장', {'n': '$missing'}),
  ];
}

/// 다른 조합 설명 — 자기 숫자 + 지금 보는 조합과 다른 점 (피해 · 기절 · 없는 태그)
List<String> altReasons(MzPlan p, MzPlan ref, List<MzFighter> foes, {int missing = 0, int refMissing = 0}) {
  double avg(MzPlan x) => x.foeLeft.isEmpty ? 0 : x.foeLeft.fold(0.0, (a, l) => a + (1 - l)) / x.foeLeft.length * 100;
  final d = (avg(p) - avg(ref)).round();
  return [
    ...planReasons(p, foes, missing: missing),
    if (d < 0) trf('피해 {n}%p 적음', {'n': '${-d}'}) else if (d > 0) trf('피해 {n}%p 많음', {'n': '$d'}),
    if (p.oursDown < ref.oursDown) tr('기절이 더 적음'),
    if (missing < refMissing) tr('가진 태그가 더 많음'),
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
  const _NumDot(this.n, {this.size = 24});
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

/// RB-1 상대 3칸 — 칸 = 상대 고르기, 왼쪽 위 숫자 = 상대가 치는 순서 (누르면 1 · 2 · 3 중 고름)
class _FoeSlots extends StatelessWidget {
  const _FoeSlots({
    required this.foes,
    required this.order,
    required this.onTap,
    required this.onClear,
    required this.onOrder,
  });
  final List<TagCard?> foes;
  final List<int> order;
  final ValueChanged<int> onTap, onClear;

  /// (칸, 새 번호 1부터)
  final void Function(int slot, int n) onOrder;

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
        MzTagChip(key: ValueKey('battle-foe-$i'), card: c, size: 80, showTypes: true, onTap: () => onTap(i)),
        if (n >= 0)
          Positioned(
            left: 0,
            top: 0,
            child: PopupMenuButton<int>(
              key: ValueKey('battle-foe-order-$i'),
              tooltip: tr('상대가 치는 순서'),
              padding: EdgeInsets.zero,
              onSelected: (k) => onOrder(i, k),
              itemBuilder: (_) => [
                for (var k = 1; k <= order.length; k++)
                  PopupMenuItem(
                    key: ValueKey('battle-foe-order-$i-$k'),
                    value: k,
                    child: Row(
                      children: [
                        _NumDot(k),
                        const SizedBox(width: 8),
                        Text(trf('{n}번째', {'n': '$k'})),
                      ],
                    ),
                  ),
              ],
              child: Padding(padding: const EdgeInsets.all(2), child: _NumDot(n + 1, size: 28)),
            ),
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

/// 켜고 끄는 네모 버튼 (내 태그만)
class _ToggleBox extends StatelessWidget {
  const _ToggleBox({super.key, required this.on, required this.label, required this.onTap});
  final bool on;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: on ? Gp.accent.withValues(alpha: 0.12) : Gp.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Gp.rSmall),
      side: BorderSide(color: on ? Gp.accent : Gp.line),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.rSmall),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: Gp.t12,
            fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            color: on ? Gp.accent : Gp.ink,
          ),
        ),
      ),
    ),
  );
}

/// 왜 이 조합? — 짧은 줄 몇 개
class _Why extends StatelessWidget {
  const _Why({super.key, required this.title, required this.lines});
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.ink),
        ),
        const SizedBox(height: 4),
        Text(
          joinDot(lines),
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
      ],
    ),
  );
}

/// RB-7 다른 좋은 조합 (그림 3장 + 쓰러뜨리는 상대 수 점 + 왜)
class _AltRow extends StatelessWidget {
  const _AltRow({
    super.key,
    required this.cards,
    required this.missing,
    required this.foesDown,
    required this.foeCount,
    required this.reasons,
    required this.onTap,
  });
  final List<TagCard> cards;
  final List<bool> missing;
  final int foesDown, foeCount;
  final List<String> reasons;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          const SizedBox(height: 4),
          Text(
            joinDot(reasons),
            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
          ),
        ],
      ),
    ),
  );
}

/// RB-5 턴 계획 — 그림: 친 태그(기술 타입 · 기믹) → 맞은 쪽 HP 원 (깎인 만큼 옅은 빨강 · -%) · 우리 공격 아래 룰렛 칸
class _TurnList extends StatelessWidget {
  const _TurnList({
    required this.plan,
    required this.foeCards,
    required this.teamCards,
    required this.roulette,
    required this.onRoulette,
  });
  final MzPlan plan;
  final List<TagCard> foeCards, teamCards;

  /// 턴(0부터) → 넣은 룰렛 칸
  final Map<int, int> roulette;
  final void Function(int turn, int value) onRoulette;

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
        lines.add(
          _RouletteRow(
            turn: t.turn,
            values: plan.team[h.attacker].wheelValues,
            picked: roulette[t.turn - 1],
            onPick: (v) => onRoulette(t.turn - 1, v),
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

/// 우리 공격 아래: 공격 룰렛 칸 (+10 · +20 · +35) — 판에서 나온 칸을 누른다
class _RouletteRow extends StatelessWidget {
  const _RouletteRow({required this.turn, required this.values, required this.picked, required this.onPick});
  final int turn;
  final List<int> values;
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 60, bottom: 6),
    child: Row(
      children: [
        Text(
          tr('공격 룰렛'),
          style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
        ),
        const SizedBox(width: 6),
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Material(
              color: picked == v ? Gp.accent : Gp.soft,
              borderRadius: BorderRadius.circular(Gp.rSmall),
              child: InkWell(
                key: ValueKey('battle-roulette-$turn-$v'),
                borderRadius: BorderRadius.circular(Gp.rSmall),
                onTap: () => onPick(v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  child: Text(
                    '+$v',
                    style: TextStyle(
                      fontSize: Gp.t12,
                      fontWeight: FontWeight.w600,
                      color: picked == v ? Colors.white : Gp.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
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
