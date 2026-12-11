// 화면 R-B: 메자스타 배틀 추천 — 이번 상대를 고르면 태그 도감 전체(또는 내 구매함)에서 가장 빨리 이기고 많이 때리는 3장을
// 출력 순위로 보여 준다. 줄을 누르면 턴 계획(룰렛 · 서포트 확률), 두 줄을 A · B 로 골라 비교, 내가 고른 3장과 1위 차이.
// 판 종류: 3 대 3 (가장 높은 등급이 쓰러지면 끝) · 보스 · 둘이서 (같이 하는 사람 3장 · 서포트 없음 · 보스 HP 추정).
// 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식). 실제로 깎인 HP 를 적으면 계산이 그만큼 맞춰진다.
// 화면 상태(상대 · 순서 · 서포트 · 설정 · 내 3장 · 덱 · 기록)는 기기에 남겨 뒤로 갔다 와도 그대로 (UserStore.mzBattle).
// 조각(순위 줄 · 비교 화면 · 기록 시트 · 덱 · 사진)은 r_battle_parts.dart.
//
// ┌──────── 디자인 가이드 대응표: R-B 배틀 추천 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RB-0  │ _TopRow                            │ 한 줄: 내 트레이너 ID QR(누르면 크게) · 서포트 티켓(그림 누르면 크게 · ▾ 바꾸기) │ P07 · P02 │
// │ RB-1  │ SquareSegments ×2                  │ 판 종류 3 대 3 · 보스 · 둘이서 / 목표 다 쓰러뜨리기 · ★ 높은 쪽만 │ P04 │
// │ RB-2  │ _FoeSlots · 사진 버튼               │ 상대 고르기(필터) · 숫자 = 상대가 치는 순서 · 📷 화면 찍어 채우기 · 저장 → 한 판 기록 │ P06 · P07 │
// │ RB-3  │ _MateSlots                         │ 둘이서: 같이 하는 사람 3장 (같이 쓰는 도감 · 전체에서) │ P06 │
// │ RB-4  │ RankRow ×5 · 머리 버튼             │ 출력 순위: 빨리 이기는 순 → 피해 순 · 막대(룰렛 최소~최대) · 내 태그만 · 설정 · 필터 │ P01 · P04 │
// │ RB-5  │ _MyRow                             │ 내 3장: 점선 칸 → 고르기 · 1위와 차이 · 파란 금 = 1위 │ P06 │
// │ RB-6  │ FilledButton 「비교」              │ A · B 두 줄 비교 → BattleCompareScreen │ P07 │
// │ RB-7  │ _UpgradeRow                        │ 한 장만 더 있으면: 3턴 → 2턴 · 피해 +n%p · ♡ 좋아요 │ P07 │
// │ RB-8  │ _TeamRow ×3 · 「왜?」              │ 고른 줄의 3장: 그림 · 기술 타입 · 배율 · 끝난 뒤 HP · 왜 (누르면 시트) │ P06 · P10 │
// │ RB-9  │ _TurnList · _RouletteRow           │ 턴 계획: 친 태그 → HP 원 · 룰렛 칸 · 서포트 1/3 · 원 누르면 실제 결과 적기 │ P01 · P10 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/mezastar_qr.dart';
import '../data/net_image_files.dart';
import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../ml/visual_search.dart';
import '../models.dart' show CollectStatus;
import '../sync/account.dart' show AccountScope;
import '../sync/books_service.dart' show bookKindMezastar;
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_parts.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_play_log_screen.dart' show PlayEditScreen;
import 'r_qr_wallet.dart' show addQrPhoto, openQrFull, openTicketFull;
import 't_photo_screen.dart' show PhotoChoice, askPhotoSource, photoPicker;

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

/// 계산 (다른 isolate) — 조합이 많으면 1초 가까이 걸려 화면이 멈추지 않게
List<MzPlan> _plan((List<MzFighter>, MzSetup, int) a) => bestPlans(a.$1, a.$2, maxSame: a.$3, limit: 6);

List<MzUpgrade> _upgrade((List<MzFighter>, List<MzFighter>, MzSetup, int) a) =>
    upgrades(a.$1, a.$2, a.$3, maxSame: a.$4);

/// 계산 돌리기 — 테스트는 같은 isolate 에서 바로 돌린다
@visibleForTesting
Future<List<MzPlan>> Function(List<MzFighter> pool, MzSetup setup, int maxSame) battlePlanner = (m, s, n) =>
    compute(_plan, (m, s, n));

/// 한 장만 더 있으면 — (내 태그, 도감 태그, 조건, 같은 포켓몬 최대)
@visibleForTesting
Future<List<MzUpgrade>> Function(List<MzFighter> owned, List<MzFighter> all, MzSetup setup, int maxSame)
battleUpgrader = (o, a, s, n) => compute(_upgrade, (o, a, s, n));

/// 태그 그림 바이트 (앱 그림 캐시) — 사진 맞히기용
Future<Uint8List?> _imageBytes(String url) async {
  try {
    return await (await NetImageFiles.manager.getSingleFile(url)).readAsBytes();
  } on Object {
    return null;
  }
}

/// 실제 결과 기록 하나: 계산이 본 깎임(배율 1 · 둘이서 보스 기본 배수로 되돌린 값) · 실제 깎임 · 둘이서였나
typedef MzRecord = ({double predicted, double actual, bool duo});

class _BattleScreenState extends State<BattleScreen> {
  late Future<MzData> _data = loadMzData();
  MzMode _mode = MzMode.wild;
  MzGoal _goal = MzGoal.all;
  final List<TagCard?> _foes = [null, null, null];

  /// 상대가 치는 순서 (칸 번호, 고른 칸 전부) — 칸 옆 숫자로 바꾼다 (2026-12-12 주인)
  final List<int> _order = [];

  /// 둘이서: 같이 하는 사람 3장 · 내 3장 (직접 골라 1위와 비교)
  final List<TagCard?> _mate = [null, null, null];
  final List<TagCard?> _my = [null, null, null];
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
  MzPlan? _myPlan;
  List<MzUpgrade> _ups = const [];
  MzSetup? _setup;

  /// 고른 줄 ('r0'… · 'my') · 비교에 고른 줄 [A, B]
  String _sel = 'r0';
  final List<String> _cmp = [];

  /// 판 중에 넣은 룰렛 (턴 0부터 → 나온 칸) · 그걸로 남은 턴을 다시 짠 계획
  final Map<int, int> _roulette = {};
  MzPlan? _live;
  final List<MzRecord> _records = [];
  final List<MzDeck> _decks = [];
  bool _busy = false;
  int _ask = 0;

  int get _slots => _mode == MzMode.wild ? 3 : 1;

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
  }

  // ── 상태 남기기 · 되살리기 ──

  void _restore(MzData data) {
    _restored = true;
    final m = Marks.read(context).store.mzBattle;
    void slots(List<TagCard?> into, Object? raw) {
      if (raw is! List) return;
      for (var i = 0; i < 3 && i < raw.length; i++) {
        into[i] = data.byTag[raw[i]];
      }
    }

    slots(_foes, m['foes']);
    slots(_mate, m['mate']);
    slots(_my, m['my']);
    _mode = MzMode.values.where((x) => x.name == m['mode']).firstOrNull ?? MzMode.wild;
    _goal = MzGoal.values.where((x) => x.name == m['goal']).firstOrNull ?? MzGoal.all;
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
    final rec = m['calib'];
    _records
      ..clear()
      ..addAll([
        if (rec is List)
          for (final r in rec)
            if (r is List && r.length >= 2 && r[0] is num && r[1] is num)
              (predicted: (r[0] as num).toDouble(), actual: (r[1] as num).toDouble(), duo: r.length > 2 && r[2] == 1),
      ]);
    final decks = m['decks'];
    _decks
      ..clear()
      ..addAll([
        if (decks is List)
          for (final d in decks) ?MzDeck.fromJson(d),
      ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recalc(data);
    });
  }

  void _persist() => Marks.read(context).store.setMzBattle({
    'foes': [for (final c in _foes) c?.tagId ?? ''],
    if (_mate.any((c) => c != null)) 'mate': [for (final c in _mate) c?.tagId ?? ''],
    if (_my.any((c) => c != null)) 'my': [for (final c in _my) c?.tagId ?? ''],
    if (_mode != MzMode.wild) 'mode': _mode.name,
    if (_goal != MzGoal.all) 'goal': _goal.name,
    if (_order.isNotEmpty) 'order': [..._order],
    if (_first != MzFirst.speed) 'first': _first.name,
    if (_onlyMine) 'mine': true,
    if (_maxSame != 1) 'same': _maxSame,
    if (_poolFilter.count > 0) 'pool': _poolFilter.toJson(),
    'support': ?_supportId,
    if (_playId.isNotEmpty) 'play': _playId,
    if (_records.isNotEmpty)
      'calib': [
        for (final r in _records) [r.predicted, r.actual, if (r.duo) 1],
      ],
    if (_decks.isNotEmpty) 'decks': [for (final d in _decks) d.toJson()],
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

  /// 순서에서 빈 칸 · 안 쓰는 칸(보스 · 둘이서는 1칸)을 빼고, 새로 고른 칸은 끝에
  void _normOrder() {
    _order.removeWhere((i) => i >= _slots || _foes[i] == null);
    for (var i = 0; i < _slots; i++) {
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
            key: const Key('battle-decks'),
            tooltip: tr('내 덱'),
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => _data.then((d) {
              if (mounted) _openDecks(d);
            }),
          ),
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
          final picked = _foes.take(_slots).any((c) => c != null);
          final canPhoto =
              VisualSearch.instance.state != VisualState.unsupported || VisualSearch.instance.debugEmbed != null;
          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
            children: [
              _TopRow(
                data: data,
                foes: _foeFighters(),
                supportId: _supportId,
                showSupport: _mode != MzMode.duo,
                onSupport: (id) => _change(data, () => _supportId = id, recalc: false), // STATE: 서포트 고름
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gp.gutter, 12, Gp.gutter, 0),
                child: SquareSegments<MzMode>(
                  key: const Key('battle-mode'),
                  values: MzMode.values,
                  current: _mode,
                  child: (m) => Text(
                    tr(switch (m) {
                      MzMode.wild => '3 대 3',
                      MzMode.boss => '보스',
                      MzMode.duo => '둘이서',
                    }),
                  ),
                  onPick: (m) => _change(data, () => _mode = m), // STATE: 판 종류
                ),
              ),
              if (_mode == MzMode.wild)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
                  child: SquareSegments<MzGoal>(
                    key: const Key('battle-goal'),
                    values: MzGoal.values,
                    current: _goal,
                    height: 30,
                    child: (g) => Text(
                      tr(switch (g) {
                        MzGoal.all => '다 쓰러뜨리기',
                        MzGoal.top => '★ 높은 쪽만',
                      }),
                    ),
                    onPick: (g) => _change(data, () => _goal = g), // STATE: 목표
                  ),
                ),
              SectionHeader(
                _mode == MzMode.wild ? tr('이번 상대') : tr('보스'),
                subtitle: _mode == MzMode.duo ? tr('HP 추정') : '',
                trailing: canPhoto
                    ? IconButton(
                        key: const Key('battle-photo'),
                        tooltip: tr('화면 찍어 채우기'),
                        icon: Icon(Icons.photo_camera_outlined, color: Gp.accent),
                        onPressed: () => _fromPhoto(data),
                      )
                    : null,
              ),
              _FoeSlots(
                count: _slots,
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
              if (_mode == MzMode.duo) ...[
                SectionHeader(tr('같이 하는 사람')),
                _PickSlots(
                  keyPrefix: 'battle-mate',
                  cards: _mate,
                  onTap: (i) => _pickMate(data, i),
                  onClear: (i) => _change(data, () => _mate[i] = null), // STATE: 같이 하는 사람 칸 비우기
                ),
              ],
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

  List<TagCard> _foeCards() => _foes.take(_slots).whereType<TagCard>().toList();

  /// 엔진 칸 = 칸 번호 순서 (화면 칸과 같게)
  List<TagCard> _slotCards() => [
    for (final c in _foes.take(_slots))
      if (c != null && c.battle != null) c,
  ];

  List<MzFighter> _foeFighters() => [for (final c in _slotCards()) ?fighterOf(c)];

  List<int> _foeOrder() {
    final picked = [
      for (var i = 0; i < _slots; i++)
        if (_foes[i] != null && _foes[i]!.battle != null) i,
    ];
    // 칸 번호 → 엔진 칸 번호 (빈 칸 · 수치 없는 칸은 빠진다)
    final idx = {for (final (k, i) in picked.indexed) i: k};
    return [for (final i in _order) ?idx[i]];
  }

  /// 한국 도감 (배틀 수치가 있는 것, 한 태그 한 번)
  List<TagCard> _krCards(MzData data) {
    final seen = <String>{};
    return [
      for (final c in data.kr.cards)
        if (!c.isSupport && c.battle != null && seen.add(c.tagId)) c,
    ];
  }

  /// 고를 수 있는 태그 — 내 태그만이면 구매함, 아니면 한국 도감 · 필터
  List<TagCard> _pool(MzData data, Set<String> owned, CollectStatus Function(String) status, {bool? onlyMine}) {
    final base = (onlyMine ?? _onlyMine) ? data.mine(owned) : _krCards(data);
    return [
      for (final c in base)
        if (_poolFilter.hit(c, status(c.id))) c,
    ];
  }

  /// 기록으로 맞춘 우리 피해 배율 · 둘이서 보스 HP 배수
  ({double scale, double bossHp}) _calib() {
    final scale = calibScale([
      for (final r in _records)
        if (!r.duo) (r.predicted, r.actual),
    ]);
    final duo = calibScale([
      for (final r in _records)
        if (r.duo) (r.predicted * scale, r.actual),
    ]);
    return (scale: scale, bossHp: (mzDuoBossHp / duo).clamp(1.0, 4.0));
  }

  MzSetup _makeSetup() {
    final c = _calib();
    return MzSetup(
      foes: _foeFighters(),
      foeOrder: _foeOrder(),
      first: _first,
      mode: _mode,
      goal: _goal,
      partner: _mode == MzMode.duo ? [for (final m in _mate) ?(m == null ? null : fighterOf(m))] : const [],
      scale: c.scale,
      bossHp: c.bossHp,
    );
  }

  Future<void> _recalc(MzData data) async {
    final store = Marks.read(context).store;
    final foes = _foeFighters();
    final pool = [for (final c in _pool(data, store.tagOwned, store.tagStatus)) ?fighterOf(c)];
    if (foes.isEmpty || pool.isEmpty) {
      setState(() {
        _plans = null; // STATE: 계산 지움
        _myPlan = null;
        _ups = const [];
        _live = null;
        _roulette.clear();
      });
      return;
    }
    final ask = ++_ask;
    setState(() => _busy = true); // STATE: 계산 중
    final setup = _makeSetup();
    final plans = await battlePlanner(pool, setup, _maxSame);
    if (!mounted || ask != _ask) return;
    setState(() {
      _plans = plans; // STATE: 계산 결과 · 룰렛은 새 계획이라 비움
      _setup = setup;
      _myPlan = _calcMy(setup);
      if (!_sel.startsWith('r') || (int.tryParse(_sel.substring(1)) ?? 0) >= plans.length) _sel = 'r0';
      if (_sel == 'my' && _myPlan == null) _sel = 'r0';
      _cmp.removeWhere((k) => k == 'my' ? _myPlan == null : (int.tryParse(k.substring(1)) ?? 99) >= plans.length);
      _roulette.clear();
      _live = null;
    });
    // 한 장만 더 있으면 — 내 태그가 있을 때만
    final owned = [for (final c in _pool(data, store.tagOwned, store.tagStatus, onlyMine: true)) ?fighterOf(c)];
    final all = [for (final c in _pool(data, store.tagOwned, store.tagStatus, onlyMine: false)) ?fighterOf(c)];
    final ups = owned.isEmpty ? const <MzUpgrade>[] : await battleUpgrader(owned, all, setup, _maxSame);
    if (!mounted || ask != _ask) return;
    setState(() {
      _ups = ups; // STATE: 한 장만 더 있으면
      _busy = false;
    });
  }

  MzPlan? _calcMy(MzSetup setup) {
    final team = [for (final c in _my) ?(c == null ? null : fighterOf(c))];
    if (team.isEmpty || setup.foes.isEmpty) return null;
    return bestForTeam(team, setup);
  }

  MzPlan? _planOf(String key) {
    if (key == 'my') return _myPlan;
    final plans = _plans;
    final i = int.tryParse(key.substring(1)) ?? 0;
    return plans == null || i >= plans.length ? null : plans[i];
  }

  /// 판 중에 나온 룰렛 → 그 턴까지는 그대로, 남은 턴만 다시 짠다. 같은 칸을 다시 누르면 뺀다
  void _setRoulette(int turn, int value) {
    final base = _planOf(_sel), setup = _setup;
    if (base == null || setup == null) return;
    setState(() {
      final cur = _live ?? base;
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
        fixedMate: cur.mateOrder.take(last + 1).toList(),
        roulette: {..._roulette},
      );
    });
  }

  /// 실제 결과 적기 — 턴 계획의 상대 HP 원을 누르면
  Future<void> _record(MzData data, TagCard foe, double before, double after) async {
    final setup = _setup;
    if (setup == null) return;
    final predicted = (before - after).clamp(0.0, 1.0);
    final actual = await showRecordSheet(
      context,
      foe: foe,
      before: before,
      predicted: predicted,
      count: _records.length,
    );
    if (actual == null || !mounted || predicted <= 0.005) return;
    final duo = setup.mode == MzMode.duo;
    // 배율 1 · 기본 보스 배수로 되돌려 남긴다 (다음 계산이 다시 곱한다)
    final raw = predicted / setup.scale * (duo ? setup.bossHp / mzDuoBossHp : 1);
    _change(data, () {
      _records.add((predicted: raw, actual: actual, duo: duo)); // STATE: 실제 결과 기록 (최근 60개)
      if (_records.length > 60) _records.removeAt(0);
    });
    if (mounted) showToast(context, trf('기록 {n}번', {'n': '${_records.length}'}));
  }

  Future<void> _pickMate(MzData data, int i) async {
    final kr = _krCards(data);
    List<TagCard> shared = const [];
    try {
      final book = AccountScope.read(context).books.activeOf(bookKindMezastar);
      if (book != null) {
        final ids = {
          for (final e in book.items.entries)
            if (e.value.status == CollectStatus.owned) e.key,
        };
        final byId = data.byId;
        final seen = <String>{};
        shared = [
          for (final id in ids)
            if (byId[id] case final c? when c.battle != null && !c.isSupport && seen.add(c.tagId)) c,
        ];
      }
    } on Object {
      shared = const []; // 계정 · 같이 쓰는 도감이 아직 없음 (테스트 · 로그인 전)
    }
    final c = await pickMzTag(
      context,
      kr,
      title: tr('같이 하는 사람'),
      sets: data.kr.sets,
      first: shared.isEmpty ? null : (label: tr('같이 쓰는 도감'), pool: shared),
    );
    if (c == null || !mounted) return;
    _change(data, () => _mate[i] = c); // STATE: 같이 하는 사람 칸
  }

  Future<void> _pickMy(MzData data, int i) async {
    final c = await pickMzTag(context, _krCards(data), title: tr('내 3장'), sets: data.kr.sets);
    if (c == null || !mounted) return;
    _change(data, () {
      _my[i] = c; // STATE: 내 3장 칸
      _sel = 'my';
    });
  }

  /// 화면 찍어 상대 채우기 (기기 안 생김새 모델 — 없으면 먼저 받기)
  Future<void> _fromPhoto(MzData data) async {
    final vs = VisualSearch.instance;
    if (vs.debugEmbed == null && vs.state != VisualState.ready) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          content: Text(
            trf('생김새 모델 받기 ({size}, 와이파이 권장)', {
              'size': trf('약 {mb} MB', {'mb': 105}),
            }),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('취소'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('받기'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      showToast(context, tr('받는 중…'));
      await vs.install();
      if (!mounted || vs.state != VisualState.ready) return;
    }
    final choice = await askPhotoSource(context);
    if (choice == null || choice == PhotoChoice.remove || !mounted) return;
    final photo = await photoPicker(choice == PhotoChoice.camera ? ImageSource.camera : ImageSource.gallery);
    if (photo == null || !mounted) return;
    // 지금 탄 (가장 새 탄 둘) 상대만 견준다 — 처음 한 번 그림 벡터를 만든다
    final recent = {for (final s in data.kr.sets.reversed.take(2)) s.id};
    final pool = [
      for (final c in data.foePool)
        if (c.setIds.any(recent.contains)) c,
    ];
    final got = await showGpSheet<List<TagCard?>>(
      context,
      tall: true,
      builder: (_) =>
          PhotoFoeSheet(photo: photo, slots: _slots, pool: pool.isEmpty ? data.foePool : pool, bytesOf: _imageBytes),
    );
    if (got == null || !mounted) return;
    _change(data, () {
      for (var i = 0; i < got.length && i < 3; i++) {
        if (got[i] != null) _foes[i] = got[i]; // STATE: 사진으로 맞힌 상대
      }
    });
  }

  /// 저장 → 한 판 기록에 이 판 (처음이면 새로, 다음부터는 같은 판을 고침) — 2026-12-12 주인: 자동으로 기록에
  void _saveFoes(MzData data, {bool toast = true}) {
    final store = Marks.read(context).store;
    final foes = _foeCards();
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

  // ── 덱 ──

  bool _hasDeck(List<MzFighter> team) {
    final key = ([for (final f in team) f.id]..sort()).join('|');
    return _decks.any((d) => ([...d.tags]..sort()).join('|') == key);
  }

  void _saveDeck(MzData data, MzPlan p) {
    if (_hasDeck(p.team)) {
      final key = ([for (final f in p.team) f.id]..sort()).join('|');
      _change(
        data,
        () => _decks.removeWhere((d) => ([...d.tags]..sort()).join('|') == key),
        recalc: false,
      ); // STATE: 덱 빼기
      return;
    }
    // 이름: 기술 타입이 가장 많은 것 + 덱
    final count = <String, int>{};
    for (final f in p.team) {
      count[f.main.type] = (count[f.main.type] ?? 0) + 1;
    }
    final type = (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    final deck = MzDeck(
      id: 'deck-${DateTime.now().microsecondsSinceEpoch}',
      name: trf('{type} 덱', {'type': tr(typeLabels[type] ?? type)}),
      tags: [for (final f in p.team) f.id],
      foes: [for (final c in _foeCards()) c.tagId],
      mode: _mode,
      at: DateTime.now(),
    );
    _change(data, () => _decks.insert(0, deck), recalc: false); // STATE: 덱 저장
    showToast(context, tr('덱에 저장했어요'));
  }

  Future<void> _openDecks(MzData data) => showDeckSheet(
    context,
    decks: _decks,
    card: (id) => data.byTag[id],
    onUse: (d) => _change(data, () {
      for (var i = 0; i < 3; i++) {
        _my[i] = i < d.tags.length ? data.byTag[d.tags[i]] : null; // STATE: 덱 → 내 3장
      }
      _sel = 'my';
    }),
    onFoes: (d) => _change(data, () {
      _mode = d.mode; // STATE: 덱의 그때 상대로
      _foes.fillRange(0, 3, null);
      for (var i = 0; i < 3 && i < d.foes.length; i++) {
        _foes[i] = data.byTag[d.foes[i]];
      }
      _order.clear();
      for (var i = 0; i < 3; i++) {
        _my[i] = i < d.tags.length ? data.byTag[d.tags[i]] : null;
      }
      _sel = 'my';
    }),
    onRename: (d, n) => _change(data, () {
      final i = _decks.indexOf(d);
      if (i >= 0) _decks[i] = d.renamed(n); // STATE: 덱 이름
    }, recalc: false),
    onDelete: (d) => _change(data, () => _decks.remove(d), recalc: false), // STATE: 덱 지우기
  );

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
            if (_records.isNotEmpty) ...[
              _label(trf('기록 {n}번', {'n': '${_records.length}'})),
              TextButton.icon(
                key: const Key('battle-calib-clear'),
                icon: const Icon(Icons.delete_outline),
                label: Text(tr('기록 지우기')),
                onPressed: () {
                  _change(data, _records.clear); // STATE: 실제 결과 기록 지움
                  setSheet(() {});
                },
              ),
            ],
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

  void _toggleCmp(String key) => setState(() {
    // STATE: 비교 칸 — 처음 = A, 다음 = B, 셋째를 누르면 B 를 바꾼다
    if (_cmp.remove(key)) return;
    if (_cmp.length >= 2) _cmp.removeLast();
    _cmp.add(key);
  });

  void _select(String key) => setState(() {
    _sel = key; // STATE: 고른 줄 · 룰렛은 그 조합에 맞지 않아 비움
    _roulette.clear();
    _live = null;
  });

  List<Widget> _result(MzData data, Set<String> owned, CollectStatus Function(String) status) {
    final foes = _foeFighters();
    final pool = _pool(data, owned, status);
    final mineTags = {for (final c in data.mine(owned)) c.tagId};
    final slotCards = _slotCards();
    final missing = _foeCards().where((c) => c.battle == null).length;
    final plans = _plans;
    final base = _planOf(_sel);
    final plan = _live ?? base;
    final top = plans?.firstOrNull;
    TagCard cardOf(MzFighter f) => data.byTag[f.id]!;
    int missingIn(MzPlan p) => p.team.where((f) => !mineTags.contains(f.id)).length;
    final header = SectionHeader(
      tr('출력 순위'),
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
                cards: _onlyMine ? data.mine(owned) : _krCards(data),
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
    int? cmpOf(String k) => _cmp.contains(k) ? _cmp.indexOf(k) : null;
    final my = _myPlan;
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
      if ((plans == null || plans.isEmpty) && !_busy) EmptyView(message: tr('계산할 수 없어요')),
      if (plans != null)
        for (final (i, p) in plans.indexed)
          RankRow(
            key: ValueKey('battle-row-r$i'),
            id: 'r$i',
            lead: RankNum(i + 1),
            cards: [for (final f in p.team) cardOf(f)],
            missing: [for (final f in p.team) !mineTags.contains(f.id)],
            plan: p,
            selected: _sel == 'r$i',
            cmp: cmpOf('r$i'),
            saved: _hasDeck(p.team),
            onTap: () => _select('r$i'),
            onCheck: () => _toggleCmp('r$i'),
            onSave: () => _saveDeck(data, p),
          ),
      _MyRow(
        cards: _my,
        plan: my,
        top: top,
        selected: _sel == 'my',
        cmp: cmpOf('my'),
        saved: my != null && _hasDeck(my.team),
        missing: [for (final c in _my) c != null && !mineTags.contains(c.tagId)],
        onSlot: (i) => _pickMy(data, i),
        onClear: (i) => _change(data, () => _my[i] = null), // STATE: 내 3장 칸 비우기
        onTap: () => _select('my'),
        onCheck: () => _toggleCmp('my'),
        onSave: my == null ? null : () => _saveDeck(data, my),
      ),
      if (_cmp.length == 2)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
          child: FilledButton.icon(
            key: const Key('battle-compare'),
            icon: const Icon(Icons.compare_arrows),
            label: Text(tr('비교')),
            onPressed: () {
              final ps = [for (final k in _cmp) _planOf(k)];
              if (ps.any((p) => p == null)) return;
              openPage(
                context,
                BattleCompareScreen(
                  plans: [for (final p in ps) p!],
                  teams: [
                    for (final p in ps) [for (final f in p!.team) cardOf(f)],
                  ],
                  foeCards: slotCards,
                  foes: foes,
                ),
              );
            },
          ),
        ),
      if (_ups.isNotEmpty) ...[
        SectionHeader(tr('한 장만 더 있으면')),
        for (final u in _ups)
          _UpgradeRow(
            key: ValueKey('battle-up-${u.tag.id}'),
            card: cardOf(u.tag),
            up: u,
            liked: status(cardOf(u.tag).id) == CollectStatus.wanted,
            onLike: () {
              final store = Marks.read(context).store;
              final c = cardOf(u.tag);
              store.setTagStatus(
                c.id,
                store.tagStatus(c.id) == CollectStatus.wanted ? CollectStatus.none : CollectStatus.wanted,
              ); // 좋아요 ↔ 없음 (가진 태그는 여기 안 나온다)
            },
          ),
      ],
      if (plan != null && base != null) ...[
        SectionHeader(
          _sel == 'my' ? tr('내 3장') : trf('{n}위', {'n': '${(int.tryParse(_sel.substring(1)) ?? 0) + 1}'}),
          trailing: TextButton(
            key: const Key('battle-why'),
            onPressed: () => showWhySheet(context, planReasons(plan, foes, missing: missingIn(plan))),
            child: Text(tr('왜?')),
          ),
        ),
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
        SectionHeader(
          tr('턴 계획'),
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
          mateCards: [for (final f in _setup?.partner ?? const <MzFighter>[]) cardOf(f)],
          roulette: _roulette,
          onRoulette: _setRoulette,
          onRecord: (foe, before, after) => _record(data, foe, before, after),
        ),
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
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
          child: Text(
            tr('비공식 · 추정'),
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
    HelpItem(Icons.flag_outlined, tr('3 대 3 은 가장 높은 등급 상대가 쓰러지면 끝나요 — 빨리 이기는 조합이 위')),
    HelpItem(Icons.bar_chart, tr('막대: 진한 칸 = 룰렛이 가장 작게 나올 때, 옅은 칸 = 가장 크게 나올 때')),
    HelpItem(Icons.bolt_outlined, tr('친 태그는 다음 턴에 쉬고, 그다음 턴에 다시 칠 수 있어요')),
    HelpItem(Icons.support_outlined, tr('서포트는 처음 1/3, 상대를 쓰러뜨릴 때마다 2/4 · 3/5 — 실패하면 공격 +10 (계획은 +10 으로)')),
    HelpItem(Icons.people_outline, tr('둘이서: 턴마다 두 사람이 한 번씩 · 서포트 없음 · 보스 HP 는 추정')),
    HelpItem(Icons.casino_outlined, tr('판 중에 나온 룰렛 칸을 누르면 그 턴까지는 그대로 두고 남은 턴을 다시 짜요')),
    HelpItem(Icons.track_changes, tr('턴 계획의 상대 HP 원을 누르고 실제로 깎인 만큼 적으면 계산이 맞춰져요')),
    HelpItem(Icons.check_box_outlined, tr('네모 두 개를 고르면 A · B 비교')),
    HelpItem(Icons.auto_awesome_outlined, tr('메가진화 · 다이맥스 · Z기술은 한 판에 한 번')),
  ];
}

/// 계획 설명 줄 — 이긴 턴 · 쓰러뜨린 수 · 평균 깎은 HP · 우리 기절 · 굉장한 타입 · 없는 태그 (왜? 시트 · 테스트)
List<String> planReasons(MzPlan p, List<MzFighter> foes, {int missing = 0}) {
  final avg = p.dealt * 100;
  final strong = p.team.where((f) => foes.any((foe) => typeMult(f.main.type, foe.types) > 1.05)).length;
  return [
    if (p.winTurn > 0) trf('{n}턴에 끝남', {'n': '${p.winTurn}'}),
    if (p.foesDown > 0)
      trf('상대 {n}마리 쓰러뜨림', {'n': '${p.foesDown}'})
    else
      trf('상대 HP 평균 {p}% 깎음', {'p': '${avg.round()}'}),
    if (p.oursDown > 0) trf('우리 {n}마리 기절', {'n': '${p.oursDown}'}) else tr('우리 기절 없음'),
    if (strong > 0) trf('상대에게 굉장한 타입 {n}장', {'n': '$strong'}),
    if (missing > 0) trf('없는 태그 {n}장', {'n': '$missing'}),
  ];
}

/// RB-0 한 줄: 트레이너 ID (누르면 크게) · 서포트 티켓 그림(누르면 크게) + 이름 + ▾(바꾸기)
class _TopRow extends StatelessWidget {
  const _TopRow({
    required this.data,
    required this.foes,
    required this.supportId,
    required this.showSupport,
    required this.onSupport,
  });
  final MzData data;
  final List<MzFighter> foes;
  final String? supportId;
  final bool showSupport;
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
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 0),
          child: Row(
            children: [
              _Tile(
                key: const Key('battle-id-qr'),
                tooltip: tr('내 트레이너 ID'),
                onTap: () =>
                    id == null ? addQrPhoto(context, mzAccountQr) : openQrFull(context, mzAccountQr, tr('내 트레이너 ID')),
                child: id == null
                    ? Icon(Icons.qr_code_2, color: Gp.muted, size: 34)
                    : ColoredBox(color: Colors.white, child: CroppedImage(id.bytes, id.box)),
              ),
              const SizedBox(width: 10),
              if (showSupport && card != null)
                Expanded(
                  child: Material(
                    color: Gp.panel,
                    borderRadius: BorderRadius.circular(Gp.radius),
                    child: Row(
                      children: [
                        _Tile(
                          key: const Key('battle-support'),
                          tooltip: card.id == best?.id ? tr('추천 서포트') : tr('서포트'),
                          onTap: () => openTicketFull(context, card),
                          child: AppImage(card.image, fit: BoxFit.contain),
                        ),
                        Expanded(
                          child: PopupMenuButton<String>(
                            key: const Key('battle-support-pick'),
                            tooltip: tr('서포트 바꾸기'),
                            onSelected: onSupport,
                            itemBuilder: (_) => [
                              for (final s in ranked)
                                PopupMenuItem(
                                  key: ValueKey('battle-support-${s.id}'),
                                  value: s.id,
                                  child: _TicketItem(s, best: s.id == best?.id),
                                ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                              child: Row(
                                children: [
                                  if (card.types.isNotEmpty) ...[
                                    typeIcon(card.types.first, size: 16),
                                    const SizedBox(width: 4),
                                  ],
                                  Expanded(
                                    child: Text(
                                      card.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
                                    ),
                                  ),
                                  if (card.id == best?.id)
                                    Icon(Icons.thumb_up_alt_outlined, size: 14, color: Gp.accent),
                                  Icon(Icons.arrow_drop_down, color: Gp.muted),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const Spacer(),
            ],
          ),
        );
      },
    );
  }
}

class _TicketItem extends StatelessWidget {
  const _TicketItem(this.card, {this.best = false});
  final TagCard card;
  final bool best;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(dimension: 32, child: AppImage(card.image, fit: BoxFit.contain)),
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
      if (best) Icon(Icons.thumb_up_alt_outlined, size: 14, color: Gp.accent),
    ],
  );
}

/// 작은 네모 그림 칸 (ID · 서포트)
class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.tooltip, required this.onTap, required this.child});
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Gp.panel,
      borderRadius: BorderRadius.circular(Gp.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: SizedBox.square(dimension: 64, child: Center(child: child)),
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

/// RB-2 상대 칸 ([count] 칸) — 칸 = 상대 고르기, 왼쪽 위 숫자 = 상대가 치는 순서 (누르면 1 · 2 · 3 중 고름)
class _FoeSlots extends StatelessWidget {
  const _FoeSlots({
    required this.count,
    required this.foes,
    required this.order,
    required this.onTap,
    required this.onClear,
    required this.onOrder,
  });
  final int count;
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
          Expanded(
            child: i >= count
                ? const SizedBox.shrink()
                : foes[i] == null
                ? _empty(i)
                : _filled(i, foes[i]!),
          ),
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
        if (n >= 0 && count > 1)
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

/// 점선 + 칸 (고르기)
class _DashSlot extends StatelessWidget {
  const _DashSlot({super.key, required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(Gp.rSmall),
    child: CustomPaint(
      painter: _DashPainter(Gp.faint),
      child: SizedBox.square(
        dimension: size,
        child: Icon(Icons.add, color: Gp.muted, size: Gp.iM),
      ),
    ),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(Gp.rSmall)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// RB-3 고르는 3칸 (같이 하는 사람)
class _PickSlots extends StatelessWidget {
  const _PickSlots({required this.keyPrefix, required this.cards, required this.onTap, required this.onClear});
  final String keyPrefix;
  final List<TagCard?> cards;
  final ValueChanged<int> onTap, onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          if (cards[i] case final c?)
            GestureDetector(
              key: ValueKey('$keyPrefix-$i'),
              onTap: () => onTap(i),
              onLongPress: () => onClear(i),
              child: BattlePic(c, size: 56),
            )
          else
            _DashSlot(key: ValueKey('$keyPrefix-$i'), size: 56, onTap: () => onTap(i)),
        ],
      ],
    ),
  );
}

/// RB-5 내 3장 — 비었으면 점선 칸, 고르면 순위 줄과 같은 모양 + 1위와 차이 (길게 누르면 칸 비우기)
class _MyRow extends StatelessWidget {
  const _MyRow({
    required this.cards,
    required this.plan,
    required this.top,
    required this.selected,
    required this.cmp,
    required this.saved,
    required this.missing,
    required this.onSlot,
    required this.onClear,
    required this.onTap,
    required this.onCheck,
    required this.onSave,
  });
  final List<TagCard?> cards;
  final MzPlan? plan, top;
  final bool selected, saved;
  final int? cmp;
  final List<bool> missing;
  final ValueChanged<int> onSlot, onClear;
  final VoidCallback onTap, onCheck;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final t = top;
    final gap = p == null || t == null ? '' : joinDot(planGap(p, t));
    return Container(
      key: const Key('battle-my'),
      margin: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 3),
      decoration: BoxDecoration(
        color: Gp.panel,
        borderRadius: BorderRadius.circular(Gp.radius),
        border: Border.all(color: selected ? Gp.accent : Gp.line, width: selected ? 1.5 : 0.5),
      ),
      child: InkWell(
        key: const ValueKey('battle-rank-my'),
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: p == null ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 2, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.person_outline, size: Gp.iM, color: Gp.accent),
                  const SizedBox(width: 6),
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    if (cards[i] case final c?)
                      GestureDetector(
                        key: ValueKey('battle-my-$i'),
                        onTap: () => onSlot(i),
                        onLongPress: () => onClear(i),
                        child: BattlePic(c, size: 40, missing: missing[i]),
                      )
                    else
                      _DashSlot(key: ValueKey('battle-my-$i'), size: 40, onTap: () => onSlot(i)),
                  ],
                  const SizedBox(width: 6),
                  if (p != null) WinTag(p),
                  const Spacer(),
                  if (p != null) ...[
                    CmpBox(key: const ValueKey('battle-cmp-my'), slot: cmp, onTap: onCheck),
                    IconButton(
                      key: const ValueKey('battle-deck-save-my'),
                      visualDensity: VisualDensity.compact,
                      tooltip: tr('덱에 저장'),
                      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, size: Gp.iM),
                      onPressed: onSave,
                    ),
                  ] else
                    const SizedBox(height: 48),
                ],
              ),
              if (p != null) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: DamageBar(low: p.low, high: p.high, marker: t?.dealt),
                ),
                if (gap.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      key: const Key('battle-my-gap'),
                      trf('1위보다 {gap}', {'gap': gap}),
                      style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// RB-7 한 장만 더 있으면 — 그림 · 이름 · 3턴 → 2턴 · 피해 +n%p · ♡
class _UpgradeRow extends StatelessWidget {
  const _UpgradeRow({super.key, required this.card, required this.up, required this.liked, required this.onLike});
  final TagCard card;
  final MzUpgrade up;
  final bool liked;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final b = up.base, p = up.plan;
    final faster = p.winTurn > 0 && (b.winTurn == 0 || p.winTurn < b.winTurn);
    final dd = ((p.dealt - b.dealt) * 100).round();
    return Container(
      margin: const EdgeInsets.fromLTRB(Gp.gutter, 3, Gp.gutter, 3),
      padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gp.radius),
        border: Border.all(color: faster ? Gp.star : Gp.line),
      ),
      child: Row(
        children: [
          BattlePic(card, size: 44, missing: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (faster) ...[
                      Text(
                        b.winTurn > 0 ? trf('{n}턴', {'n': '${b.winTurn}'}) : '—',
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                      Icon(Icons.arrow_right_alt, size: Gp.iS, color: Gp.muted),
                      WinTag(p),
                      const SizedBox(width: 6),
                    ],
                    if (dd > 0)
                      Text(
                        trf('피해 +{n}%p', {'n': '$dd'}),
                        style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('battle-up-like-${card.tagId}'),
            tooltip: tr('좋아요'),
            icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Gp.danger : Gp.muted),
            onPressed: onLike,
          ),
        ],
      ),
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

/// RB-8 고른 줄의 태그 한 줄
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
            BattlePic(card, size: 56, missing: missing),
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

/// 서포트 확률 글자 (1/3 · 2/4 · 3/5)
String supportLabel(double chance) {
  if (chance <= 0) return '';
  final k = ((3 * chance - 1) / (1 - chance)).round();
  return '${1 + k}/${3 + k}';
}

/// RB-9 턴 계획 — 그림: 친 태그(기술 타입 · 기믹) → 맞은 쪽 HP 원 (깎인 만큼 옅은 빨강 · -%) · 우리 공격 아래 룰렛 · 서포트 확률.
/// 상대 HP 원을 누르면 실제 결과 적기
class _TurnList extends StatelessWidget {
  const _TurnList({
    required this.plan,
    required this.foeCards,
    required this.teamCards,
    required this.mateCards,
    required this.roulette,
    required this.onRoulette,
    required this.onRecord,
  });
  final MzPlan plan;
  final List<TagCard> foeCards, teamCards, mateCards;

  /// 턴(0부터) → 넣은 룰렛 칸
  final Map<int, int> roulette;
  final void Function(int turn, int value) onRoulette;
  final void Function(TagCard foe, double before, double after) onRecord;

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
        final before = foeHp;
        lines.add(
          _HitLine(
            key: ValueKey('battle-turn-${t.turn}-ours'),
            attacker: who,
            moveType: h.move.type,
            gimmick: h.gimmick == null ? null : who.battle!.gimmick,
            targets: foeCards,
            before: before,
            after: h.left,
            onTarget: (i) => onRecord(foeCards[i], before[i], h.left[i]),
          ),
        );
        lines.add(
          _RouletteRow(
            turn: t.turn,
            values: plan.team[h.attacker].wheelValues,
            picked: roulette[t.turn - 1],
            support: supportLabel(h.chance),
            onPick: (v) => onRoulette(t.turn - 1, v),
          ),
        );
        foeHp = h.left;
      }

      void mate() {
        final h = t.mate;
        if (h == null || h.attacker >= mateCards.length) return;
        final before = foeHp;
        lines.add(
          _HitLine(
            key: ValueKey('battle-turn-${t.turn}-mate'),
            attacker: mateCards[h.attacker],
            moveType: h.move.type,
            mate: true,
            targets: foeCards,
            before: before,
            after: h.left,
            onTarget: (i) => onRecord(foeCards[i], before[i], h.left[i]),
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
        mate();
        theirs();
      } else {
        theirs();
        ours();
        mate();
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

/// 우리 공격 아래: 공격 룰렛 칸 (+10 · +20 · +35) — 판에서 나온 칸을 누른다 · 오른쪽 끝 서포트 확률
class _RouletteRow extends StatelessWidget {
  const _RouletteRow({
    required this.turn,
    required this.values,
    required this.picked,
    required this.support,
    required this.onPick,
  });
  final int turn;
  final List<int> values;
  final int? picked;
  final String support;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 60, bottom: 6),
    child: Row(
      children: [
        Icon(Icons.casino_outlined, size: Gp.iS, color: Gp.muted),
        const SizedBox(width: 4),
        Expanded(
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final v in values)
                Material(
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
            ],
          ),
        ),
        if (support.isNotEmpty)
          Text(
            key: ValueKey('battle-support-chance-$turn'),
            trf('서포트 {p}', {'p': support}),
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
      ],
    ),
  );
}

/// 한 번 치기: [attacker] 그림(+ 기술 타입 · 기믹) → [targets] HP 원 (누르면 [onTarget])
class _HitLine extends StatelessWidget {
  const _HitLine({
    required ValueKey<String> super.key,
    required this.attacker,
    required this.moveType,
    required this.targets,
    required this.before,
    required this.after,
    this.gimmick,
    this.foe = false,
    this.mate = false,
    this.onTarget,
  });
  final TagCard attacker;
  final String moveType;
  final String? gimmick;
  final bool foe, mate;
  final List<TagCard> targets;
  final List<double> before, after;
  final ValueChanged<int>? onTarget;

  @override
  Widget build(BuildContext context) {
    final g = gimmick == null ? null : gimmickIcon(gimmick!, size: 18);
    final tint = foe ? Gp.danger : (mate ? Gp.star : Gp.accent);
    final name = (key! as ValueKey<String>).value;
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
                child: InkWell(
                  key: ValueKey('$name-hit-$i'),
                  customBorder: const CircleBorder(),
                  onTap: onTarget == null ? null : () => onTarget!(i),
                  child: HpRing(image: c.image, before: before[i], after: after[i], size: 42),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 계산 줄 (태그를 누르면)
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
          tr('피해 = 20 × 위력/100 × (공격 + 룰렛) ÷ 방어 × 타입 × 같은 타입 — 한국 플레이어 실측으로 맞춘 추정'),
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
