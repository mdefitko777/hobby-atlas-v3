// 화면 R-L: 메자스타 한 판 기록 — 게임 순서 그대로 적는다: 만난 상대 → 나온 볼 → 잡은 포켓몬(1~3마리) → 살지 말지 → 교환 찬스.
// 가게는 공식 설치 장소에서 고르거나(r_shop_sheet) 지금 있는 곳에서 가장 가까운 곳으로. 산 태그는 구매함에 한 장씩 더한다 (끌 수 있음).
// 기록은 내 기기들끼리 맞춘다 (UserStore mz_plays). 통계는 r_play_stats_screen.
//
// ┌──────── 디자인 가이드 대응표: R-L 한 판 기록 ─────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                        │ 비즈니스 명칭(한글)                    │ 원칙(P번호) │
// │ RL-1  │ ListView (날짜 머리 + 판 줄)            │ 지난 판: 날짜마다 판 수 · 쓴 돈, 줄 = 볼 · 가게 · 금액 · 잡은 그림(안 산 것은 흐리게) │ P06 · P01 │
// │ RL-2  │ FloatingActionButton                   │ 새 판 적기                              │ P07         │
// │ RL-3  │ PlayEditScreen (Form)                  │ 한 판 적기 · 고치기                      │ P05 · P07 │
// │ RL-3a │ ListTile 가게 + 위치 버튼                │ 가게 고르기 시트(RL-10~12) · 가장 가까운 가게로 │ P05 · P07 │
// │ RL-3b │ 상대 칸 3 + 과녁 버튼                    │ 만난 상대 · 노린 포켓몬(셋 중 하나)       │ P06 · P07 │
// │ RL-3c │ _BallBox ×4 (FormField<MzBall>)         │ 나온 볼 — 공식 그림, 다시 누르면 안 던짐   │ P05 · P07 │
// │ RL-3d │ 잡은 포켓몬 칸 + 「사기」                 │ 그림을 누르면 잡음 → 그 아래에서 살지 고름  │ P07 · P01 │
// │ RL-3e │ SwitchListTile 교환 찬스 + 그림 두 칸     │ 내준 태그 → 받은 태그 (같은 등급 이상만)   │ P05 · P07 │
// │ RL-3f │ TextFormField ×2 · FilledButton          │ 시작 · 한 마리 금액(0–100,000) · 저장 · 합계 │ P05 · P01 │
// │ RL-3g │ AppBar 휴지통                           │ 이 판 지우기 → 토스트(되돌리기)          │ P03         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/my_place.dart';
import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_play.dart';
import '../logic/mz_shops.dart';
import '../marks.dart';
import '../models.dart' show CollectStatus;
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_tools.dart';
import 'r_shop_sheet.dart';

class PlayLogScreen extends StatefulWidget {
  const PlayLogScreen({super.key});

  @override
  State<PlayLogScreen> createState() => _PlayLogScreenState();
}

class _PlayLogScreenState extends State<PlayLogScreen> {
  late final Future<MzData> _data = loadMzData();

  @override
  Widget build(BuildContext context) {
    final plays = Marks.of(context).store.mzPlays;
    final days = mzByDay(plays);
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('한 판 기록'))),
      floatingActionButton: FloatingActionButton(
        key: const Key('play-add'),
        tooltip: tr('새 판 적기'),
        onPressed: () => openPage(context, const PlayEditScreen()),
        child: const Icon(Icons.add),
      ),
      body: plays.isEmpty
          ? EmptyView(message: tr('판이 끝나면 여기에 적어 두세요'))
          : FutureBuilder<MzData>(
              future: _data,
              builder: (context, snap) {
                final data = snap.data;
                return ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 96),
                  children: [
                    for (final (day, t) in days) ...[
                      SectionHeader(
                        day.replaceAll('-', '.'),
                        subtitle: trf('{n}판 · {won}', {'n': '${t.games}', 'won': won(t.spend)}),
                      ),
                      for (final p in plays)
                        if (p.day == day) _PlayRow(play: p, data: data),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _PlayRow extends StatelessWidget {
  const _PlayRow({required this.play, required this.data});
  final MzPlay play;
  final MzData? data;

  @override
  Widget build(BuildContext context) {
    final caps = play.captures;
    final ball = caps.firstOrNull?.ball;
    // 잡은 포켓몬 (옛 기록은 받은 태그 하나) — 안 산 것은 흐리게
    final got = [
      for (final c in caps)
        if (c.catches case final list?)
          for (final x in list) (x.tag, x.bought)
        else if (c.got.isNotEmpty)
          (c.got, true),
      for (final c in caps)
        if (c.trade case final t? when t.done) (t.got, true),
    ];
    return ListTile(
      key: ValueKey('play-row-${play.id}'),
      leading: SizedBox.square(
        dimension: 36,
        child: ball == null
            ? Icon(Icons.sports_esports_outlined, color: Gp.muted)
            : AppImage(ball.icon, fit: BoxFit.contain),
      ),
      title: Text(play.store.isEmpty ? tr('가게 안 적음') : play.store, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(won(play.spend)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (id, bought) in got.take(4))
            if (data?.byTag[mzTagOf(id)] case final card?)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Opacity(
                  opacity: bought ? 1 : 0.4,
                  child: SizedBox.square(dimension: 38, child: AppImage(card.image, fit: BoxFit.contain)),
                ),
              ),
        ],
      ),
      onTap: () => openPage(context, PlayEditScreen(play: play)),
    );
  }
}

// ── RL-3 한 판 적기 · 고치기 ───────────────────────────────────────────────────────

/// 적는 중인 볼 던지기 한 번
class _CapDraft {
  _CapDraft({this.original});

  /// 고치는 기록 — 손대지 않으면([touched]) 그대로 다시 저장한다 (옛 기록 모양을 잃지 않게)
  final MzCapture? original;
  bool touched = false;
  MzBall? ball;

  /// 잡은 상대: 칸 번호 → 샀나
  final Map<int, bool> caught = {};

  /// 상대 칸에 없는 잡은 태그 (옛 기록) · 샀나
  final List<(TagCard, bool)> extra = [];

  /// 교환 찬스가 떴나 · 내준 칸 번호([extra] 는 100부터) · 받은 태그
  bool trade = false;
  int? gave;
  TagCard? got;
}

class PlayEditScreen extends StatefulWidget {
  const PlayEditScreen({super.key, this.play, this.foes = const []});

  /// 고칠 판 (null = 새 판)
  final MzPlay? play;

  /// 배틀 추천에서 넘어온 상대 (새 판일 때 미리 채움)
  final List<TagCard> foes;

  @override
  State<PlayEditScreen> createState() => _PlayEditScreenState();
}

class _PlayEditScreenState extends State<PlayEditScreen> {
  final _form = GlobalKey<FormState>();
  late Future<MzData> _data = loadMzData();
  late DateTime _at = widget.play?.at ?? DateTime.now();
  late String _store = widget.play?.store ?? '';
  late final TextEditingController _start, _each;
  final List<TagCard?> _foes = [null, null, null];

  /// 노린 포켓몬 (상대 칸 번호) — 만난 상대 중에서만 고른다
  int? _target;
  final List<_CapDraft> _caps = [];
  bool _filled = false, _toOwned = true, _locating = false;

  @override
  void initState() {
    super.initState();
    final store = Marks.read(context).store;
    final p = widget.play;
    _start = TextEditingController(text: '${p?.startPrice ?? store.mzStartPrice}')..addListener(_redraw);
    // 한 마리 금액 = 낸 돈 ÷ 산 마리 수
    final paid = p?.captures.where((c) => c.bought > 0).firstOrNull;
    _each = TextEditingController(text: '${paid == null ? store.mzCapturePrice : paid.price ~/ paid.bought}')
      ..addListener(_redraw);
    if (p == null) {
      for (final (i, c) in widget.foes.take(3).indexed) {
        _foes[i] = c;
      }
    }
    // 새 판 · 배틀 추천에서 저장만 한 판: 가게는 지난번 가게로
    if (_store.isEmpty) _store = mzStores(store.mzPlays).firstOrNull ?? '';
  }

  void _redraw() => setState(() {}); // STATE: 금액 → 저장 버튼의 합계

  @override
  void dispose() {
    _start.dispose();
    _each.dispose();
    super.dispose();
  }

  /// 고치는 판의 태그 id → 칸 (데이터를 받은 뒤 한 번)
  void _fill(MzData data) {
    if (_filled) return;
    _filled = true;
    for (final (i, id) in (widget.play?.foes ?? const <String>[]).take(3).indexed) {
      _foes[i] = data.byTag[id];
    }
    for (final c in widget.play?.captures ?? const <MzCapture>[]) {
      final d = _CapDraft(original: c)..ball = c.ball;
      final list =
          c.catches ??
          [
            if (c.got.isNotEmpty)
              MzCatch(tag: c.got, grade: c.gotGrade, bought: true)
            else if (c.caught && c.target.isNotEmpty)
              MzCatch(tag: c.target, grade: c.targetGrade, bought: true),
          ];
      final slotOf = <String, int>{};
      for (final x in list) {
        final i = [0, 1, 2].where((i) => _foes[i]?.tagId == mzTagOf(x.tag) && !d.caught.containsKey(i)).firstOrNull;
        if (i != null) {
          d.caught[i] = x.bought;
          slotOf[x.tag] = i;
        } else if (data.byId[x.tag] ?? data.byTag[mzTagOf(x.tag)] case final card?) {
          slotOf[x.tag] = 100 + d.extra.length;
          d.extra.add((card, x.bought));
        }
      }
      if (c.trade case final t?) {
        d
          ..trade = true
          ..gave = slotOf[t.gave]
          ..got = data.byId[t.got] ?? data.byTag[mzTagOf(t.got)];
      }
      _caps.add(d);
      _target ??= [0, 1, 2].where((i) => _foes[i] != null && _foes[i]!.tagId == mzTagOf(c.target)).firstOrNull;
    }
    if (_caps.isEmpty) _caps.add(_CapDraft());
  }

  /// 칸 번호 → 카드 ([extra] 는 100부터)
  TagCard? _cardAt(_CapDraft d, int i) => i >= 100 ? (i - 100 < d.extra.length ? d.extra[i - 100].$1 : null) : _foes[i];

  /// 잡은 칸 번호 → 샀나
  Map<int, bool> _caughtOf(_CapDraft d) => {
    for (final e in d.caught.entries)
      if (_foes[e.key] != null) e.key: e.value,
    for (final (k, (_, bought)) in d.extra.indexed) 100 + k: bought,
  };

  int _boughtOf(_CapDraft d) => _caughtOf(d).values.where((b) => b).length;

  bool _same(_CapDraft d) => d.original != null && !d.touched;

  int get _total =>
      mzParsePrice(_start.text) +
      _caps.fold(0, (a, d) => a + (_same(d) ? d.original!.price : mzParsePrice(_each.text) * _boughtOf(d)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: BarTitle(widget.play == null ? tr('새 판 적기') : tr('판 고치기')),
      actions: [
        if (widget.play != null)
          IconButton(
            key: const Key('play-delete'),
            tooltip: tr('지우기'),
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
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
        _fill(data);
        return Form(
          key: _form,
          child: ListView(
            padding: EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, MediaQuery.paddingOf(context).bottom + 32),
            children: [
              _storeRow(),
              ListTile(
                key: const Key('play-date'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(trf('{y}년 {m}월 {d}일', {'y': '${_at.year}', 'm': '${_at.month}', 'd': '${_at.day}'})),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickDate,
              ),
              _step(tr('만난 상대')),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _foeSlot(data, i)),
                  ],
                ],
              ),
              for (final (n, d) in _caps.indexed) ..._capture(data, n, d),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _priceField(const Key('play-start'), _start, tr('시작 금액'))),
                  const SizedBox(width: 12),
                  Expanded(child: _priceField(const Key('play-each'), _each, tr('한 마리 금액'))),
                ],
              ),
              if (_caps.any((d) => !_same(d) && _boughtOf(d) > 0))
                CheckboxListTile(
                  key: const Key('play-owned'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(tr('산 태그를 구매함에 넣기')),
                  value: _toOwned,
                  onChanged: (v) => setState(() => _toOwned = v ?? false), // STATE: 구매함에 넣기
                ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('play-save'),
                onPressed: () => _save(data),
                child: Text(trf('저장 · {won}', {'won': won(_total)})),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _step(String label) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      label,
      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
    ),
  );

  Widget _error(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      text,
      style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
    ),
  );

  // ── 가게 ──

  Widget _storeRow() => FormField<String>(
    key: const ValueKey('play-store-field'),
    validator: (_) => switch (mzStoreProblem(_store)) {
      MzStoreProblem.empty => tr('가게를 골라 주세요'),
      MzStoreProblem.tooLong => tr('30자까지 적을 수 있어요'),
      null => null,
    },
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          key: const Key('play-store'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.storefront_outlined),
          title: Text(
            _store.isEmpty ? tr('가게 고르기') : _store,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _store.isEmpty ? Gp.muted : Gp.ink),
          ),
          trailing: IconButton(
            key: const Key('play-near'),
            tooltip: tr('가장 가까운 가게로'),
            icon: _locating ? MiniSpinner() : Icon(Icons.my_location, color: Gp.accent),
            onPressed: _locating ? null : () => _nearest(field),
          ),
          onTap: () async {
            final recent = mzStores(Marks.read(context).store.mzPlays).take(8).toList();
            final s = await showShopSheet(context, recent: recent);
            if (s == null || !mounted) return;
            setState(() => _store = s); // STATE: 가게
            field.validate();
          },
        ),
        if (field.errorText != null) _error(field.errorText!),
      ],
    ),
  );

  Future<void> _nearest(FormFieldState<String> field) async {
    setState(() => _locating = true); // STATE: 위치 찾는 중
    final (at, problem) = await findMyPlace();
    if (!mounted) return;
    final near = at == null ? null : mzNearest(at.lat, at.lng, limit: 1).firstOrNull;
    setState(() {
      _locating = false; // STATE: 가장 가까운 가게로
      if (near != null) _store = near.$1.name;
    });
    if (near == null) return showToast(context, placeProblemText(problem ?? PlaceProblem.failed));
    field.validate();
    showToast(context, joinDot([near.$1.name, mzDistanceLabel(near.$2)]));
  }

  // ── 만난 상대 · 노린 포켓몬 ──

  Widget _foeSlot(MzData data, int i) {
    final c = _foes[i];
    if (c == null) {
      return InkWell(
        key: ValueKey('play-foe-$i'),
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: () => _pickFoe(data, i),
        child: Container(
          height: 96,
          decoration: BoxDecoration(color: Gp.panel, borderRadius: BorderRadius.circular(Gp.radius)),
          child: Icon(Icons.add, color: Gp.muted),
        ),
      );
    }
    final on = _target == i;
    return Stack(
      children: [
        Center(
          child: MzTagChip(
            key: ValueKey('play-foe-$i'),
            card: c,
            size: 88,
            showTypes: true,
            onTap: () => _pickFoe(data, i),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: Tooltip(
            message: tr('노린 포켓몬'),
            child: Material(
              color: on ? Gp.danger : Gp.bg,
              shape: CircleBorder(side: BorderSide(color: on ? Gp.danger : Gp.line)),
              child: InkWell(
                key: ValueKey('play-target-$i'),
                customBorder: const CircleBorder(),
                onTap: () => setState(() {
                  _target = on ? null : i; // STATE: 노린 포켓몬
                  for (final d in _caps) {
                    d.touched = true;
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.gps_fixed, size: Gp.iM, color: on ? Colors.white : Gp.muted),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── 볼 → 잡은 것 → 살지 → 교환 ──

  List<Widget> _capture(MzData data, int n, _CapDraft d) {
    final picks = [
      for (var i = 0; i < 3; i++)
        if (_foes[i] != null) i,
      for (var k = 0; k < d.extra.length; k++) 100 + k,
    ];
    final caught = _caughtOf(d);
    final bought = [
      for (final e in caught.entries)
        if (e.value) e.key,
    ];
    return [
      _step(_caps.length > 1 ? trf('나온 볼 {n}', {'n': '${n + 1}'}) : tr('나온 볼')),
      FormField<MzBall>(
        key: ValueKey('play-cap-ball-$n'),
        validator: (_) => d.ball == null && caught.isNotEmpty ? tr('나온 볼을 골라 주세요') : null,
        builder: (field) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final b in MzBall.values)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: b == MzBall.master ? 0 : 6),
                      child: _BallBox(
                        key: ValueKey('play-cap-$n-${b.name}'),
                        ball: b,
                        on: d.ball == b,
                        onTap: () {
                          setState(() {
                            d
                              ..ball = d.ball == b
                                  ? null
                                  : b // STATE: 나온 볼 (다시 누르면 안 던짐)
                              ..touched = true;
                          });
                          field.didChange(d.ball);
                          field.validate();
                        },
                      ),
                    ),
                  ),
              ],
            ),
            if (field.errorText != null) _error(field.errorText!),
          ],
        ),
      ),
      if (picks.isNotEmpty && (d.ball != null || caught.isNotEmpty)) ...[
        _step(tr('잡은 포켓몬을 누르세요')),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var k = 0; k < math.max(3, picks.length); k++) ...[
              if (k > 0) const SizedBox(width: 8),
              Expanded(
                child: k >= picks.length
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 190), // 태블릿
                          child: _catchSlot(n, d, picks[k], caught),
                        ),
                      ),
              ),
            ],
          ],
        ),
      ],
      if (caught.isNotEmpty) ..._tradeRow(data, n, d, bought),
    ];
  }

  Widget _catchSlot(int n, _CapDraft d, int i, Map<int, bool> caught) {
    final card = _cardAt(d, i)!;
    final got = caught.containsKey(i), paid = caught[i] ?? false;
    void change(VoidCallback f) => setState(() {
      f(); // STATE: 잡은 것 · 산 것
      d.touched = true;
      if (d.gave == i && !(_caughtOf(d)[i] ?? false)) d.gave = null;
    });
    return Column(
      children: [
        InkWell(
          key: ValueKey('play-cap-$n-catch-$i'),
          borderRadius: BorderRadius.circular(Gp.radius),
          onTap: i >= 100 ? null : () => change(() => got ? d.caught.remove(i) : d.caught[i] = false),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Gp.radius),
              border: Border.all(color: got ? Gp.own : Gp.line, width: got ? 2 : 1),
            ),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: got ? 1 : 0.4,
                      child: AppImage(card.image, fit: BoxFit.contain),
                    ),
                  ),
                  if (got) Positioned(right: 0, top: 0, child: Icon(Icons.check_circle, color: Gp.own)),
                ],
              ),
            ),
          ),
        ),
        if (got) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Material(
              color: paid ? Gp.own : Gp.panel,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Gp.rSmall),
                side: BorderSide(color: paid ? Gp.own : Gp.line),
              ),
              child: InkWell(
                key: ValueKey('play-cap-$n-buy-$i'),
                borderRadius: BorderRadius.circular(Gp.rSmall),
                onTap: i >= 100 ? null : () => change(() => d.caught[i] = !paid),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        paid ? Icons.check : Icons.payments_outlined,
                        size: Gp.iS,
                        color: paid ? Colors.white : Gp.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        paid ? tr('샀어요') : tr('사기'),
                        style: TextStyle(
                          fontSize: Gp.t12,
                          fontWeight: FontWeight.w700,
                          color: paid ? Colors.white : Gp.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 교환 찬스 — 뜨면 켠다. 산 태그 하나를 내주고 같은 등급 · 더 높은 등급을 받는다
  List<Widget> _tradeRow(MzData data, int n, _CapDraft d, List<int> bought) {
    final gave = d.gave ?? (bought.length == 1 ? bought.single : null);
    Widget pic(TagCard? c, {required Key key, VoidCallback? onTap, bool on = false}) => InkWell(
      key: key,
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Container(
        width: 72,
        height: 72,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c == null ? Gp.panel : null,
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: on ? Gp.star : Gp.line, width: on ? 2 : 1),
        ),
        child: c == null ? Icon(Icons.add, color: Gp.muted) : AppImage(c.image, fit: BoxFit.contain),
      ),
    );
    return [
      const SizedBox(height: 12),
      SwitchListTile(
        key: ValueKey('play-cap-$n-trade'),
        contentPadding: EdgeInsets.zero,
        secondary: Icon(Icons.swap_horiz, color: d.trade ? Gp.star : Gp.muted),
        title: Text(tr('교환 찬스가 떴어요')),
        value: d.trade,
        onChanged: (v) => setState(() {
          d
            ..trade =
                v // STATE: 교환 찬스
            ..touched = true;
          if (!v) d.got = d.gave = null;
        }),
      ),
      if (d.trade && bought.isNotEmpty)
        Row(
          children: [
            for (final i in bought)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: pic(
                  _cardAt(d, i),
                  key: ValueKey('play-cap-$n-gave-$i'),
                  on: gave == i,
                  onTap: () => setState(() {
                    d
                      ..gave =
                          i // STATE: 내준 태그
                      ..touched = true;
                  }),
                ),
              ),
            Icon(Icons.arrow_forward, color: Gp.muted),
            const SizedBox(width: 6),
            pic(
              d.got,
              key: ValueKey('play-cap-$n-got'),
              on: d.got != null,
              onTap: gave == null ? null : () => _pickTrade(data, d, gave),
            ),
          ],
        ),
    ];
  }

  Future<void> _pickTrade(MzData data, _CapDraft d, int gave) async {
    final min = _cardAt(d, gave)?.grade ?? 0;
    final c = await pickMzTag(context, [
      for (final c in data.foePool)
        if ((c.grade ?? 0) >= min) c,
    ], title: tr('교환으로 받은 태그'));
    if (c == null || !mounted) return;
    setState(() {
      d
        ..gave = gave
        ..got =
            c // STATE: 받은 태그
        ..touched = true;
    });
  }

  Widget _priceField(Key key, TextEditingController c, String label) => TextFormField(
    key: key,
    controller: c,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(labelText: label, suffixText: tr('원')),
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (v) => switch (mzPriceProblem(v ?? '')) {
      MzPriceProblem.empty => tr('금액을 적어 주세요 (무료면 0)'),
      MzPriceProblem.notNumber => tr('숫자만 적어 주세요'),
      MzPriceProblem.tooBig => tr('100,000원까지 적을 수 있어요'),
      null => null,
    },
  );

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute)); // STATE: 날짜
  }

  Future<void> _pickFoe(MzData data, int i) async {
    final c = await pickMzTag(context, data.foePool, title: tr('만난 상대'), sets: data.kr.sets);
    if (c == null || !mounted) return;
    setState(() {
      if (_foes[i]?.tagId != c.tagId) {
        for (final d in _caps) {
          if (d.caught.remove(i) != null) d.touched = true;
          if (d.gave == i) d.gave = null;
        }
      }
      _foes[i] = c; // STATE: 상대 칸
    });
  }

  MzCapture? _captureOf(_CapDraft d) {
    if (_same(d)) return d.original;
    final caught = _caughtOf(d);
    if (d.ball == null && caught.isEmpty) return null; // 볼을 안 던진 판
    final t = _target == null ? null : _foes[_target!];
    final bought = [
      for (final e in caught.entries)
        if (e.value) e.key,
    ];
    final gaveAt = d.gave ?? (bought.length == 1 ? bought.single : null);
    final gave = d.trade && d.got != null && gaveAt != null ? _cardAt(d, gaveAt) : null;
    return MzCapture(
      price: mzParsePrice(_each.text) * bought.length,
      target: t?.tagId ?? '',
      targetGrade: t?.grade ?? 0,
      ball: d.ball,
      catches: [
        for (final e in caught.entries)
          if (_cardAt(d, e.key) case final c?) MzCatch(tag: c.id, grade: c.grade ?? 0, bought: e.value),
      ],
      trade: !d.trade
          ? null
          : gave == null
          ? const MzTrade()
          : MzTrade(gave: gave.id, gaveGrade: gave.grade ?? 0, got: d.got!.id, gotGrade: d.got!.grade ?? 0),
    );
  }

  /// 그 던지기로 손에 남은 태그 (산 것 − 내준 것 + 받은 것)
  static List<String> _kept(Iterable<MzCapture> caps) {
    final out = <String>[];
    for (final c in caps) {
      if (c.catches == null) {
        if (c.got.isNotEmpty) out.add(c.got);
        continue;
      }
      out.addAll([
        for (final x in c.catches!)
          if (x.bought) x.tag,
      ]);
      if (c.trade case final t? when t.done) {
        out
          ..remove(t.gave)
          ..add(t.got);
      }
    }
    return out;
  }

  void _save(MzData data) {
    final ok = _form.currentState?.validate() ?? false;
    if (!ok) return;
    final store = Marks.read(context).store;
    final foes = _foes.whereType<TagCard>().toList();
    final before = widget.play;
    final id = before?.id ?? 'mz-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 20)}';
    final play = MzPlay(
      id: id,
      at: _at,
      store: _store.trim(),
      startPrice: mzParsePrice(_start.text),
      foes: [for (final f in foes) f.tagId],
      foeGrades: [for (final f in foes) f.grade ?? 0],
      captures: [for (final d in _caps) ?_captureOf(d)],
    );
    store.saveMzPlay(play);
    // 다음 판에 미리 채울 금액 = 이번에 적은 금액 (가게마다 달라 이 기기에만)
    store.setMzPrices(start: play.startPrice, capture: mzParsePrice(_each.text));
    // 새로 생긴 태그만 구매함에 한 장씩 더한다 (고칠 때 전에 넣은 것은 다시 넣지 않는다)
    final fresh = _kept(play.captures);
    for (final had in _kept(before?.captures ?? const [])) {
      fresh.remove(had);
    }
    final undo = <String, (CollectStatus, int)>{};
    var added = 0;
    if (_toOwned) {
      for (final tag in fresh) {
        undo.putIfAbsent(tag, () => (store.tagStatus(tag), store.tagCount(tag)));
        store.setTagCount(tag, store.tagCount(tag) + 1);
        added++;
      }
    }
    Navigator.pop(context);
    showToast(
      context,
      added == 0 ? tr('저장했어요') : trf('저장했어요 · 구매함에 {n}장', {'n': '$added'}),
      onUndo: () {
        for (final e in undo.entries) {
          final (status, count) = e.value;
          count > 0 ? store.setTagCount(e.key, count) : store.setTagStatus(e.key, status);
        }
        if (before == null) {
          store.deleteMzPlay(play.id);
        } else {
          store.saveMzPlay(before);
        }
      },
    );
  }

  void _delete() {
    final store = Marks.read(context).store;
    final old = store.deleteMzPlay(widget.play!.id);
    Navigator.pop(context);
    if (old != null) showToast(context, tr('판을 지웠어요'), onUndo: () => store.saveMzPlay(old));
  }
}

/// RL-3b 볼 한 칸 (공식 그림)
class _BallBox extends StatelessWidget {
  const _BallBox({super.key, required this.ball, required this.on, required this.onTap});
  final MzBall ball;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Gp.radius),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gp.radius),
        border: Border.all(color: on ? Gp.accent : Gp.line, width: on ? 2 : 1),
      ),
      child: Column(
        children: [
          SizedBox.square(dimension: 36, child: AppImage(ball.icon, fit: BoxFit.contain)),
          const SizedBox(height: 2),
          Text(
            tr(ball.label),
            maxLines: 1,
            style: TextStyle(fontSize: Gp.t11, color: Gp.ink),
          ),
        ],
      ),
    ),
  );
}
