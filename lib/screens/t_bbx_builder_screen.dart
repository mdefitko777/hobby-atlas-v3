// 화면 T: 베이 조합 만들기 — 도감 › 베이블레이드 X 의 🔧 에서 연다.
// 블레이드(CX 는 락 칩 · 메인 · 어시스트) → 래칫 → 비트를 고르면 규칙 엔진(lib/bbx/, solarisken core.js 이식)이
// 맞는 조합인지 · 상자 이름 · 능력치 · 무게를 바로 보여 준다. 저장한 조합 3개로 3on3 덱을 짜면 겹치는 부품을 짚어 준다.
// 저장 = 기기에만 (UserStore.bbxCombos · bbxDecks → user.json local_state.bbx_combos · bbx_decks).
//
// ┌──────── 디자인 가이드 대응표: T 베이 조합 만들기 ──────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ T-1  │ AppBar + ToolIcon(책갈피)           │ 보유 부품만 보기 (고르기 시트에도 같은 값) │ P07 · P04     │
// │ T-2  │ UnderlineTab 3개                    │ 만들기 · 저장 n · 덱 n                  │ P06           │
// │ T-3  │ UnderlineTab (밑줄 없이)            │ BX·UX / CX / CX 확장 (구성 바꾸기)      │ P04 · P08     │
// │ T-4  │ 이름 판 + 규칙 줄                    │ 상자 이름(한 · 일 · 영) · 맞음 ✓ / 안 맞는 이유 │ P01 · P09 │
// │ T-5  │ 칸 줄(사진 · 이름 · 무게) → 아래 시트 │ 부품 칸 → 부품 고르기 (사진 · 종류 · 보유 책갈피) │ P07 · P01 │
// │ T-5a │ 시트의 GpSearchBar + ToolIcon        │ 부품 찾기 · 보유한 것만                 │ P07           │
// │ T-5b │ 시트 줄의 ⊘                         │ 지금 조합과 안 맞는 부품 (미리 알림)      │ P05           │
// │ T-6  │ AccentBar 5줄 + 무게 · 회전          │ 공격 · 방어 · 지구력 · 대시 · 버스트 저항 합 │ P01       │
// │ T-7  │ GradientButton → 이름 대화 상자      │ 조합 저장 (고친 조합은 그 자리에 다시)    │ P03           │
// │ T-8  │ 저장 목록 줄 + ✎ · 🗑 → 토스트       │ 조합 불러오기 · 이름 바꾸기 · 지우기(되돌리기) │ P03 · P05 │
// │ T-9  │ 덱 판: 세그먼트 + 3칸 + 규칙 줄       │ 3on3 덱 (TT · WBO · 자유) · 겹치는 부품 빨간 테두리 │ P05 · P09 │
// │ T-10 │ LoadingView / ErrorView / EmptyView │ 부품 받는 중 · 오류 · 저장 · 덱 없음      │ P09           │
// │ T-11 │ AppBar 오른쪽 ? (HelpButton)       │ 부품 · 규칙 · 저장 · 덱 아이콘 뜻 한 줄씩  │ P10           │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 도감(G-6) → 이 화면(쌓기) → 부품 고르기(아래에서 덮기). 저장 줄 → 만들기 탭(옆으로). 덱 칸 → 조합 고르기(덮기).
// 나눈 곳 (part): bbx_builder/name_panel · part_picker · stats_panel · saved_decks
library;

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/material.dart';

import '../api.dart';
import '../bbx/bbx.dart';
import '../data/bbx_builder_data.dart';
import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../logic/bbx_builder.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';

part 'bbx_builder/name_panel.dart';
part 'bbx_builder/part_picker.dart';
part 'bbx_builder/saved_decks.dart';
part 'bbx_builder/stats_panel.dart';

// ── 화면 ─────────────────────────────────────────────────────────────────────

class BbxBuilderScreen extends StatefulWidget {
  const BbxBuilderScreen({
    super.key,
    this.loaders = const Loaders(),
    this.initialTab = 0,
    this.initialParts = const {},
  });
  final Loaders loaders;

  /// 처음 탭 (0 만들기 · 1 저장 · 2 덱) — 도구 줄 · 홈 화면 위젯이 바로 연다
  final int initialTab;

  /// 처음 끼울 부품 (카메라로 맞힌 블레이드) — 있으면 열리자마자 다음 빈 칸 고르기를 띄운다
  final Map<Slot, String> initialParts;

  @override
  State<BbxBuilderScreen> createState() => _BbxBuilderScreenState();
}

class _BbxBuilderScreenState extends State<BbxBuilderScreen> {
  late Future<BbxBuilderData> _future = widget.loaders.bbxBuilder(); // STATE: 베이 조합 데이터
  late int _tab = widget.initialTab;

  /// T-1 보유 부품만
  bool _ownedOnly = false;

  // 만들기 — 구성을 바꿔도 고른 부품은 칸마다 남겨 둔다 (다시 돌아오면 그대로)
  late BbxFrame _frame = widget.initialParts.containsKey(Slot.mainBlade) ? BbxFrame.cx : BbxFrame.bx;
  late final Map<Slot, String> _parts = {...widget.initialParts};

  /// 카메라에서 왔을 때 한 번만 다음 칸 고르기
  bool _autoPicked = false;

  /// 저장 목록에서 불러온 조합 (저장하면 그 자리에서 고친다)
  String? _editingId;

  UserStore get _store => Marks.read(context).store;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store; // 저장 · 덱이 바뀌면 다시 그린다
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('베이 조합')),
        actions: [
          ToolIcon(
            // T-1 P07
            icon: _ownedOnly ? Icons.bookmark : Icons.bookmark_border,
            tip: tr('보유 부품만'),
            on: _ownedOnly,
            color: _ownedOnly ? Gp.own : null,
            onTap: () => setState(() => _ownedOnly = !_ownedOnly),
          ),
          HelpButton(tour: bbxBuilderTour()), // T-11
          const SizedBox(width: 6),
        ],
      ),
      body: FutureBuilder<BbxBuilderData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return LoadingView(label: tr('베이 부품 불러오는 중…'));
          if (snap.hasError) {
            return ErrorView(
              message: '${snap.error}',
              onRetry: () => setState(() => _future = widget.loaders.bbxBuilder()),
            );
          }
          final data = snap.data!;
          final inv = data.inventory(store);
          if (!_autoPicked && widget.initialParts.isNotEmpty) {
            _autoPicked = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final next = _nextEmpty(null, data.catalog);
              if (mounted && next != null) _pick(next, data, inv);
            });
          }
          return Column(
            children: [
              SizedBox(
                // T-2 P06
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    for (final (i, (label, count)) in [
                      (tr('만들기'), null), // 베이_도구.png: 만들기 · 저장 n · 덱 n
                      (tr('저장'), store.bbxCombos.length),
                      (tr('덱'), store.bbxDecks.length),
                    ].indexed)
                      UnderlineTab(
                        label: label,
                        count: count,
                        selected: _tab == i,
                        onTap: () => setState(() => _tab = i),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: switch (_tab) {
                  1 => _savedTab(data, inv, store),
                  2 => _DeckTab(data: data, inventory: inv, store: store),
                  _ => _buildTab(data, inv),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  // ── 만들기 ──
  Combo _draft(BbxCatalog cat) => bbxComboFor(_editingId ?? 'draft', _frame, _parts, cat);

  Widget _buildTab(BbxBuilderData data, BbxInventory inv) {
    final cat = data.catalog;
    final combo = _draft(cat);
    final stats = comboStats(combo, cat);
    final bitMold = cat.moldOf(_parts[Slot.bit] ?? '');
    final integratedBit = combo.arch.slots.contains(Slot.bit) && (bitMold?.integratedBit ?? false);
    final editing = _editingId == null ? null : _store.bbxCombo(_editingId!);
    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Row(
            children: [
              Expanded(
                // T-3 P04 — 맨 윗줄 탭에 이미 밑줄이 있어 여기는 글자만 (네모 세그먼트는 필터 시트에서만, 2026-12-12)
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in BbxFrame.values)
                        UnderlineTab(
                          label: f.label,
                          fontSize: Gp.t14,
                          underline: false,
                          selected: _frame == f,
                          onTap: () => setState(() => _frame = f), // STATE: 구성
                        ),
                    ],
                  ),
                ),
              ),
              ToolIcon(
                icon: Icons.restart_alt,
                tip: tr('새 조합'),
                on: _parts.isNotEmpty || _editingId != null,
                onTap: () => setState(() {
                  _parts.clear();
                  _editingId = null;
                }),
              ),
            ],
          ),
        ),
        _NamePanel(combo: combo, catalog: cat, inventory: inv, editingName: editing?.nickname),
        SectionPanel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final slot in combo.arch.slots) ...[
                if (slot == Slot.ratchet && integratedBit && _parts[Slot.ratchet] == null)
                  _FixedRow(label: tr('래칫'), text: tr('비트에 붙어 있어요'))
                else
                  _SlotRow(
                    // T-5 P07
                    key: Key('bbx-slot-${slot.json}'),
                    slot: slot,
                    partId: _parts[slot],
                    catalog: cat,
                    inventory: inv,
                    onTap: () => _pick(slot, data, inv),
                    onClear: () => setState(() => _parts.remove(slot)),
                  ),
                if (slot == Slot.blade && combo.arch == Arch.integrated)
                  _FixedRow(label: tr('래칫'), text: tr('블레이드에 붙어 있어요')),
              ],
            ],
          ),
        ),
        if (_parts.isNotEmpty) _StatsPanel(stats: stats, catalog: cat),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GradientButton(
            // T-7 P03
            key: const Key('bbx-save'),
            label: editing != null ? tr('수정 저장') : tr('저장'),
            onPressed: combo.parts.isEmpty ? null : () => _save(cat),
          ),
        ),
      ],
    );
  }

  /// [after] 다음의 빈 칸 (붙어 있는 래칫은 건너뜀). [after] 가 null 이면 처음부터
  Slot? _nextEmpty(Slot? after, BbxCatalog cat) {
    final combo = _draft(cat);
    final integratedBit =
        combo.arch.slots.contains(Slot.bit) && (cat.moldOf(_parts[Slot.bit] ?? '')?.integratedBit ?? false);
    final slots = combo.arch.slots;
    final from = after == null ? 0 : slots.indexOf(after) + 1;
    for (final s in slots.skip(from)) {
      if (s == Slot.ratchet && integratedBit) continue;
      if (_parts[s] == null) return s;
    }
    return null;
  }

  /// 블레이드와 같이 나온 래칫 · 비트 (공식 상품 조합에서 많이 쓴 순) — 고르기 격자 맨 앞에
  List<String> _common(Slot slot, BbxCatalog cat) {
    if (slot != Slot.ratchet && slot != Slot.bit) return const [];
    final blade = cat.moldOf(_parts[Slot.blade] ?? _parts[Slot.mainBlade] ?? _parts[Slot.metalBlade] ?? '')?.key;
    final with_ = <String, int>{}, all = <String, int>{};
    for (final c in cat.stockCombos) {
      final m = cat.moldOf(c.parts[slot] ?? '')?.key;
      if (m == null) continue;
      all[m] = (all[m] ?? 0) + 1;
      final b = cat.moldOf(c.parts[Slot.blade] ?? c.parts[Slot.mainBlade] ?? c.parts[Slot.metalBlade] ?? '')?.key;
      if (blade != null && b == blade) with_[m] = (with_[m] ?? 0) + 1;
    }
    final keys = all.keys.toList()
      ..sort((a, b) {
        final w = (with_[b] ?? 0).compareTo(with_[a] ?? 0);
        return w != 0 ? w : all[b]!.compareTo(all[a]!);
      });
    return keys.take(8).toList();
  }

  Future<void> _pick(Slot slot, BbxBuilderData data, BbxInventory inv) async {
    final wasEmpty = _parts[slot] == null;
    final picked = await showGpSheet<PartMold>(
      context,
      tall: true,
      builder: (_) => _PartPickerSheet(
        slot: slot,
        catalog: data.catalog,
        inventory: inv,
        selectedMold: data.catalog.moldOf(_parts[slot] ?? '')?.key,
        ownedOnly: _ownedOnly,
        onOwnedOnly: (v) => setState(() => _ownedOnly = v),
        common: _common(slot, data.catalog),
        breaks: (m) {
          final cat = data.catalog;
          final now = bbxRuleErrors(_draft(cat), cat).length;
          final trial = bbxComboFor('trial', _frame, {..._parts, slot: m.key}, cat);
          return bbxRuleErrors(trial, cat).length > now;
        },
      ),
    );
    if (picked == null || !mounted) return;
    // 보유한 색이 있으면 그 색(무게 · 사진이 내 것), 없으면 대표 색
    final id = picked.variantIds.where((v) => inv.variantCount(v) > 0).firstOrNull ?? picked.representativeId;
    setState(() => _parts[slot] = id);
    // 처음 채운 칸이면 다음 빈 칸 고르기를 바로 (블레이드 → 래칫 → 비트)
    if (!wasEmpty) return;
    final next = _nextEmpty(slot, data.catalog);
    if (next != null && mounted) await _pick(next, data, inv);
  }

  Future<void> _save(BbxCatalog cat) async {
    final store = _store;
    final now = DateTime.now().toUtc();
    final editing = _editingId == null ? null : store.bbxCombo(_editingId!);
    if (editing != null) {
      final c = bbxComboFor(editing.id, _frame, _parts, cat);
      store.saveBbxCombo(editing.copyWith(arch: c.arch, parts: c.parts, updatedAt: now));
      showToast(context, tr('수정했어요'));
      return;
    }
    final name = await _askName(
      context,
      title: tr('조합 저장'),
      initial: boxName(_draft(cat), cat, lang: bbxNameLang),
    );
    if (name == null || !mounted) return;
    final c = bbxComboFor(bbxNewId('c'), _frame, _parts, cat);
    store.saveBbxCombo(
      Combo(
        id: c.id,
        arch: c.arch,
        parts: c.parts,
        nickname: name.isEmpty ? null : name,
        createdAt: now,
        updatedAt: now,
      ),
    );
    setState(() => _editingId = c.id);
    showToast(context, tr('저장했어요'));
  }

  void _load(Combo c) => setState(() {
    _frame = bbxFrameOf(c.arch);
    _parts
      ..clear()
      ..addAll(c.parts);
    _editingId = c.id;
    _tab = 0;
  });

  // ── 저장 ──
  Widget _savedTab(BbxBuilderData data, BbxInventory inv, UserStore store) {
    final cat = data.catalog;
    if (store.bbxCombos.isEmpty) {
      return EmptyView(message: tr('저장한 조합이 없어요'), detail: tr('만들기에서 부품을 고르고 저장해 보세요'), icon: Icons.bookmark_border);
    }
    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
      children: [
        for (final c in store.bbxCombos)
          _SavedRow(
            // T-8 P03 · P05
            key: Key('bbx-saved-${c.id}'),
            combo: c,
            catalog: cat,
            inventory: inv,
            current: c.id == _editingId,
            onTap: () => _load(c),
            onRename: () async {
              final name = await _askName(context, title: tr('이름 변경'), initial: bbxComboTitle(c, cat));
              if (name != null) store.renameBbxCombo(c.id, name);
            },
            onDelete: () {
              final combos = List.of(store.bbxCombos), decks = List.of(store.bbxDecks);
              store.deleteBbxCombo(c.id);
              if (_editingId == c.id) setState(() => _editingId = null);
              showToast(
                context,
                trf('「{name}」 지웠어요', {'name': bbxComboTitle(c, cat)}),
                onUndo: () => store.restoreBbx(combos, decks),
              );
            },
          ),
      ],
    );
  }
}

/// T-11 베이 조합 안내
CoachTour bbxBuilderTour() => CoachTour('bbx-builder', tr('베이 조합'), [
  CoachStep(Icons.build_outlined, tr('조합'), tr('블레이드와 라쳇 그리고 비트를 골라 나만의 조합을 만들어 보세요.'), card: true),
  CoachStep(Icons.bookmark_border, tr('보유 부품만'), tr('켜면 가진 부품만 고를 수 있어요.')),
  CoachStep(Icons.restart_alt, tr('새 조합'), tr('빈 조합을 새로 만들 수 있어요.')),
  CoachStep(Icons.link, tr('붙어 있는 칸'), tr('한 몸으로 나온 부품은 따로 고를 수 없어요.'), card: true),
  CoachStep(Icons.block, tr('안 맞음'), tr('지금 조합과 맞지 않는 부품은 흐리게 보여요.'), color: Gp.danger, card: true),
  CoachStep(Icons.check_circle, tr('규칙에 맞음'), tr('공식 규칙에 맞는 조합에는 이 표시가 붙어요.'), color: Gp.own, card: true),
  CoachStep(Icons.bookmark, tr('내 부품으로'), tr('가진 부품만으로 만들 수 있는 조합에는 이 표시가 붙어요.'), color: Gp.own, card: true),
  CoachStep(Icons.edit_outlined, tr('이름 변경'), tr('조합 이름을 바꿀 수 있어요.')),
  CoachStep(Icons.delete_outline, tr('삭제'), tr('지운 조합은 바로 되돌릴 수 있어요.')),
  CoachStep(Icons.add, tr('덱'), tr('조합 세 개를 묶어 3on3 덱을 만들 수 있어요.')),
]);
