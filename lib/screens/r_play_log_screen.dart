// 화면 R-L: 메자스타 한 판 기록 — 판이 끝날 때 가게 · 시작 금액 · 만난 상대 · 포획(금액 · 노린 포켓몬 · 볼 · 잡았나 · 받은 태그)을 적는다.
// 받은 태그는 구매함에 바로 넣는다 (끌 수 있음). 기록은 내 기기들끼리 맞춘다 (UserStore mz_plays). 통계는 r_play_stats_screen.
//
// ┌──────── 디자인 가이드 대응표: R-L 한 판 기록 ─────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                        │ 비즈니스 명칭(한글)                    │ 원칙(P번호) │
// │ RL-1  │ ListView (날짜 머리 + 판 줄)            │ 지난 판: 날짜마다 판 수 · 쓴 돈, 줄 = 가게 · 금액 · 포획 결과 │ P06 · P01 │
// │ RL-2  │ FloatingActionButton                   │ 새 판 적기                              │ P07         │
// │ RL-3  │ PlayEditScreen (Form)                  │ 한 판 적기 · 고치기: 날짜 · 가게 · 시작 금액 · 상대 · 포획 │ P05 · P07 │
// │ RL-3a │ TextFormField (가게 · 금액) + 최근 가게 칩 │ 입력 검사: 가게 1–30자, 금액 숫자 0–100,000 원 │ P05 │
// │ RL-3b │ _CaptureCard (FormField<MzBall>)       │ 포획 한 번: 노린 포켓몬 · 공식 볼 아이콘 4개(꼭 고름) · 잡음/놓침 · 받은 태그 · 구매함에 넣기 │ P05 · P07 │
// │ RL-3c │ AppBar 휴지통                           │ 이 판 지우기 → 토스트(되돌리기)          │ P03         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_mezastar_tools.dart';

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
    final first = caps.firstOrNull;
    final target = first == null ? null : data?.byTag[mzTagOf(first.target)];
    return ListTile(
      key: ValueKey('play-row-${play.id}'),
      leading: SizedBox.square(
        dimension: 44,
        child: target == null
            ? Icon(Icons.sports_esports_outlined, color: Gp.muted)
            : ClipRRect(
                borderRadius: BorderRadius.circular(Gp.rSmall),
                child: AppImage(target.image, fit: BoxFit.contain),
              ),
      ),
      title: Text(play.store, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        joinDot([
          trf('시작 {won}', {'won': won(play.startPrice)}),
          if (caps.isNotEmpty) trf('포획 {won}', {'won': won(play.captureSpend)}),
          for (final c in caps) c.caught ? tr('잡음') : tr('놓침'),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: first?.ball == null
          ? null
          : SizedBox.square(dimension: 28, child: AppImage(first!.ball!.icon, fit: BoxFit.contain)),
      onTap: () => openPage(context, PlayEditScreen(play: play)),
    );
  }
}

// ── RL-3 한 판 적기 · 고치기 ───────────────────────────────────────────────────────

/// 적는 중인 포획 한 번
class _CapDraft {
  _CapDraft({required this.price});
  final TextEditingController price;
  TagCard? target;
  MzBall? ball;
  bool caught = false;
  TagCard? got;
  bool toOwned = true;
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
  late final TextEditingController _store = TextEditingController(text: widget.play?.store ?? '');
  late final TextEditingController _start;
  final List<TagCard?> _foes = [null, null, null];
  final List<_CapDraft> _caps = [];
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    final store = Marks.read(context).store;
    _start = TextEditingController(text: '${widget.play?.startPrice ?? store.mzStartPrice}');
    if (widget.play == null) {
      for (final (i, c) in widget.foes.take(3).indexed) {
        _foes[i] = c;
      }
      // 새 판: 가게는 지난번 가게로
      if (_store.text.isEmpty) _store.text = mzStores(store.mzPlays).firstOrNull ?? '';
    }
  }

  @override
  void dispose() {
    _store.dispose();
    _start.dispose();
    for (final c in _caps) {
      c.price.dispose();
    }
    super.dispose();
  }

  /// 고치는 판의 태그 id → 칸 (데이터를 받은 뒤 한 번)
  void _fill(MzData data) {
    if (_filled) return;
    _filled = true;
    final p = widget.play;
    if (p == null) return;
    for (final (i, id) in p.foes.take(3).indexed) {
      _foes[i] = data.byTag[id];
    }
    for (final c in p.captures) {
      _caps.add(
        _CapDraft(price: TextEditingController(text: '${c.price}'))
          ..target = data.byTag[mzTagOf(c.target)]
          ..ball = c.ball
          ..caught = c.caught
          ..got = data.byId[c.got] ?? data.byTag[mzTagOf(c.got)]
          ..toOwned = false, // 고칠 때는 다시 넣지 않는다
      );
    }
  }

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
        final store = Marks.of(context).store;
        final recentStores = mzStores(store.mzPlays).take(6).toList();
        return Form(
          key: _form,
          child: ListView(
            padding: EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, MediaQuery.paddingOf(context).bottom + 32),
            children: [
              ListTile(
                key: const Key('play-date'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(trf('{y}년 {m}월 {d}일', {'y': '${_at.year}', 'm': '${_at.month}', 'd': '${_at.day}'})),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickDate,
              ),
              TextFormField(
                key: const Key('play-store'),
                controller: _store,
                decoration: InputDecoration(labelText: tr('가게'), hintText: tr('예: 롯데마트 잠실점')),
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (v) => switch (mzStoreProblem(v ?? '')) {
                  MzStoreProblem.empty => tr('가게 이름을 적어 주세요'),
                  MzStoreProblem.tooLong => tr('30자까지 적을 수 있어요'),
                  null => null,
                },
              ),
              if (recentStores.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in recentStores)
                      ActionChip(
                        label: Text(s),
                        onPressed: () => setState(() => _store.text = s), // STATE: 최근 가게 고름
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _priceField(const Key('play-start'), _start, tr('시작 금액')),
              const SizedBox(height: 20),
              Text(
                tr('만난 상대'),
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _foes[i] == null
                          ? OutlinedButton(
                              key: ValueKey('play-foe-$i'),
                              onPressed: () => _pickFoe(data, i),
                              child: const Icon(Icons.add),
                            )
                          : MzTagChip(
                              key: ValueKey('play-foe-$i'),
                              card: _foes[i]!,
                              size: 64,
                              onTap: () => _pickFoe(data, i),
                            ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              for (final (i, c) in _caps.indexed)
                _CaptureCard(
                  key: ValueKey('play-cap-$i'),
                  index: i,
                  draft: c,
                  priceField: _priceField(ValueKey('play-cap-price-$i'), c.price, tr('포획 금액')),
                  onPickTarget: () => _pickCapture(data, c, target: true),
                  onPickGot: () => _pickCapture(data, c, target: false),
                  onChanged: () => setState(() {}), // STATE: 포획 칸 바뀜
                  onRemove: () => setState(() => _caps.removeAt(i).price.dispose()), // STATE: 포획 빼기
                  newPlay: widget.play == null,
                ),
              OutlinedButton.icon(
                key: const Key('play-add-capture'),
                icon: const Icon(Icons.catching_pokemon),
                label: Text(tr('포획 더하기')),
                onPressed: () => setState(
                  () => _caps.add(_CapDraft(price: TextEditingController(text: '${store.mzCapturePrice}'))),
                ), // STATE: 포획 칸 더함
              ),
              const SizedBox(height: 24),
              FilledButton(key: const Key('play-save'), onPressed: () => _save(data), child: Text(tr('저장'))),
            ],
          ),
        );
      },
    ),
  );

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
    final c = await pickMzTag(context, data.foePool, title: tr('만난 상대'));
    if (c != null && mounted) setState(() => _foes[i] = c); // STATE: 상대 칸
  }

  Future<void> _pickCapture(MzData data, _CapDraft d, {required bool target}) async {
    // 만난 상대를 앞에
    final foes = _foes.whereType<TagCard>().toList();
    final pool = [
      ...foes,
      for (final c in data.foePool)
        if (!foes.any((f) => f.tagId == c.tagId)) c,
    ];
    final c = await pickMzTag(context, pool, title: target ? tr('노린 포켓몬') : tr('받은 태그'));
    if (c == null || !mounted) return;
    setState(() {
      // STATE: 포획 칸
      if (target) {
        d.target = c;
        if (d.caught) d.got ??= c;
      } else {
        d.got = c;
      }
    });
  }

  void _save(MzData data) {
    final ok = _form.currentState?.validate() ?? false;
    if (!ok) return;
    final store = Marks.read(context).store;
    final foes = _foes.whereType<TagCard>().toList();
    final id = widget.play?.id ?? 'mz-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 20)}';
    final play = MzPlay(
      id: id,
      at: _at,
      store: _store.text.trim(),
      startPrice: mzParsePrice(_start.text),
      foes: [for (final f in foes) f.tagId],
      foeGrades: [for (final f in foes) f.grade ?? 0],
      captures: [
        for (final c in _caps)
          MzCapture(
            price: mzParsePrice(c.price.text),
            target: c.target?.tagId ?? '',
            targetGrade: c.target?.grade ?? 0,
            ball: c.ball,
            caught: c.caught,
            got: (c.got ?? (c.caught ? c.target : null))?.id ?? '',
            gotGrade: (c.got ?? (c.caught ? c.target : null))?.grade ?? 0,
          ),
      ],
    );
    final before = widget.play;
    store.saveMzPlay(play);
    // 다음 판에 미리 채울 금액 = 이번에 적은 금액 (가게마다 달라 이 기기에만)
    store.setMzPrices(start: play.startPrice, capture: play.captures.firstOrNull?.price);
    // 받은 태그 → 구매함 (되돌리기에 쓰려고 바뀐 것만 기억)
    final added = <String>[];
    for (final c in _caps) {
      final got = c.got ?? (c.caught ? c.target : null);
      if (!c.toOwned || got == null || store.tagOwned.contains(got.id)) continue;
      store.setTagMark(got.id, owned: true);
      added.add(got.id);
    }
    Navigator.pop(context);
    showToast(
      context,
      added.isEmpty ? tr('저장했어요') : trf('저장했어요 · 구매함에 {n}장', {'n': '${added.length}'}),
      onUndo: () {
        for (final id in added) {
          store.setTagMark(id, owned: false);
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

/// RL-3b 포획 한 번
class _CaptureCard extends StatelessWidget {
  const _CaptureCard({
    super.key,
    required this.index,
    required this.draft,
    required this.priceField,
    required this.onPickTarget,
    required this.onPickGot,
    required this.onChanged,
    required this.onRemove,
    required this.newPlay,
  });
  final int index;
  final _CapDraft draft;
  final Widget priceField;
  final VoidCallback onPickTarget, onPickGot, onChanged, onRemove;
  final bool newPlay;

  @override
  Widget build(BuildContext context) {
    final d = draft;
    final got = d.got ?? (d.caught ? d.target : null);
    // 칸 안 체크 줄(ListTile)이 누른 자국을 그리게 Material 로
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Gp.panel,
        borderRadius: BorderRadius.circular(Gp.radius),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trf('포획 {n}', {'n': '${index + 1}'}),
                      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.ink),
                    ),
                  ),
                  IconButton(
                    key: ValueKey('play-cap-remove-$index'),
                    tooltip: tr('빼기'),
                    icon: const Icon(Icons.close),
                    onPressed: onRemove,
                  ),
                ],
              ),
              Padding(padding: const EdgeInsets.only(right: 8), child: priceField),
              const SizedBox(height: 8),
              _pickRow(ValueKey('play-cap-target-$index'), tr('노린 포켓몬'), d.target, onPickTarget),
              const SizedBox(height: 8),
              FormField<MzBall>(
                key: ValueKey('play-cap-ball-$index'),
                initialValue: d.ball,
                validator: (_) => d.ball == null ? tr('나온 볼을 골라 주세요') : null,
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (final b in MzBall.values)
                          Expanded(
                            child: InkWell(
                              key: ValueKey('play-cap-$index-${b.name}'),
                              borderRadius: BorderRadius.circular(Gp.radius),
                              onTap: () {
                                d.ball = b;
                                field.didChange(b);
                                onChanged();
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(Gp.radius),
                                  border: Border.all(
                                    color: d.ball == b ? Gp.accent : Gp.line,
                                    width: d.ball == b ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    SizedBox.square(dimension: 30, child: AppImage(b.icon, fit: BoxFit.contain)),
                                    Text(
                                      tr(b.label),
                                      style: TextStyle(fontSize: Gp.t11, color: Gp.ink),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (field.errorText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          field.errorText!,
                          style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SquareSegments<bool>(
                  key: ValueKey('play-cap-caught-$index'),
                  values: const [true, false],
                  current: d.caught,
                  child: (v) => Text(v ? tr('잡았어요') : tr('놓쳤어요')),
                  onPick: (v) {
                    d.caught = v;
                    if (v) d.got ??= d.target;
                    onChanged();
                  },
                ),
              ),
              const SizedBox(height: 8),
              _pickRow(ValueKey('play-cap-got-$index'), tr('받은 태그'), got, onPickGot),
              if (got != null && newPlay)
                CheckboxListTile(
                  key: ValueKey('play-cap-owned-$index'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(tr('구매함에 넣기')),
                  value: d.toOwned,
                  onChanged: (v) {
                    d.toOwned = v ?? false;
                    onChanged();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickRow(Key key, String label, TagCard? card, VoidCallback onTap) => InkWell(
    key: key,
    onTap: onTap,
    borderRadius: BorderRadius.circular(Gp.radius),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 40,
            child: card == null
                ? Icon(Icons.add_circle_outline, color: Gp.muted)
                : AppImage(card.image, fit: BoxFit.contain),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              card == null ? label : '$label · ${card.name}',
              style: TextStyle(fontSize: Gp.t14, color: card == null ? Gp.muted : Gp.ink),
            ),
          ),
          const Icon(Icons.chevron_right),
          const SizedBox(width: 8),
        ],
      ),
    ),
  );
}
