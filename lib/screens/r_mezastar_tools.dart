// 메자스타 도구 공통 — 배틀 추천(r_battle_screen) · 배틀 기록(r_play_log_screen) · 통계(r_play_stats_screen) ·
// QR 지갑(r_qr_wallet) 이 같이 쓰는 것: 데이터 불러오기, 태그 → 배틀 수치, 태그 고르기 시트, 잘라 보이는 사진, 입구 줄.
//
// ┌──────── 디자인 가이드 대응표: R 메자스타 도구 입구 ───────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                │ 비즈니스 명칭(한글)                          │ 원칙(P번호) │
// │ R-13  │ MzToolRow (아이콘 + 이름 5칸)  │ 태그 도감 KR 위 · 손잡이 판: 배틀 추천 · 순위 · 배틀 기록 · 통계 · QR │ P07 · P06 │
// │ R-13a │ pickMzTag (시트: 찾기 · 필터 + 격자) │ 상대 · 노린 포켓몬 · 받은 태그 고르기 — 필터는 태그 도감과 같은 시트(등급 · 타입 · ♡ · 리본) │ P06 · P07 │
// │ R-13c │ gimmickIcon · HpRing           │ 기믹 = 게임 공식 도구 그림(키스톤 · 다이맥스 밴드 · Z링 · 테라스탈 오브), HP 원 = 남은 HP · 깎인 만큼 │ P01 · P08 │
// │ R-13b │ CroppedImage                 │ 사진에서 고른 틀만 그리기 (QR)               │ P02         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../data/user_store.dart' show UserStore;
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_play.dart' show mzTagOf;
import '../logic/photo_crop.dart';
import '../marks.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_heart_screen.dart' show HeartScreen;
import 'r_battle_screen.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter;
import 'r_play_log_screen.dart';
import 'r_play_stats_screen.dart';
import 'r_qr_wallet.dart';
import 'r_rank_screen.dart';

/// 메자스타 도구가 쓰는 데이터 — 한국 도감(상대 · 서포트) + 국제판 세 지역 인쇄(구매함 찾기)
class MzData {
  MzData(this.kr, this.others);
  final TagBook kr;
  final List<TagBook> others;

  /// 인쇄 id → 칸 (한국 · 홍콩 · 대만)
  late final Map<String, TagCard> byId = {
    for (final b in [kr, ...others])
      for (final c in b.cards) c.id: c,
  };

  /// 태그 id → 대표 칸 (한국 인쇄 먼저)
  late final Map<String, TagCard> byTag = () {
    final m = <String, TagCard>{};
    for (final b in [kr, ...others]) {
      for (final c in b.cards) {
        if (!c.isSupport) m.putIfAbsent(c.tagId, () => c);
      }
    }
    return m;
  }();

  /// 한국 도감에서 싸울 수 있는 태그 (배틀 수치가 있는 것, 한 태그 한 번)
  late final List<TagCard> krFighters = () {
    final seen = <String>{};
    return [
      for (final c in kr.cards)
        if (!c.isSupport && c.battle != null && seen.add(c.tagId)) c,
    ];
  }();

  /// 상대로 고를 수 있는 태그 가운데 배틀 수치가 있는 것 (최신 탄 먼저)
  late final List<TagCard> battleFoes = [
    for (final c in foePool)
      if (c.battle != null) c,
  ];

  /// 한국 지금 서포트 포켓몬 티켓 (공식 사이트 목록 순서)
  List<TagCard> get supports => [
    for (final c in kr.cards)
      if (c.isSupport && c.setIds.contains('mz-support:current')) c,
  ];

  /// 상대로 고를 수 있는 태그 (한 태그 한 칸, 최신 탄 먼저)
  late final List<TagCard> foePool = () {
    final order = {for (final (i, s) in kr.sets.indexed) s.id: i};
    int newest(TagCard c) => c.setIds.map((s) => order[s] ?? -1).fold(-1, (a, b) => a > b ? a : b);
    final seen = <String>{};
    final out = [
      for (final c in kr.cards)
        if (!c.isSupport && seen.add(c.tagId)) c,
    ];
    out.sort((a, b) {
      final n = newest(b).compareTo(newest(a));
      return n != 0 ? n : a.number.compareTo(b.number);
    });
    return out;
  }();

  /// 인쇄 id 들(구매함 · 좋아요 · 같이 쓰는 도감)의 메자스타 태그 (국제판, 배틀 수치가 있는 것) — 한 태그 한 번
  List<TagCard> mine(Iterable<String> ids) {
    final seen = <String>{};
    return [
      for (final id in ids)
        if (byId[id] case final TagCard c when !c.isSupport && c.battle != null && seen.add(c.tagId)) c,
    ];
  }
}

/// 마지막으로 만든 것 — 도감 파일이 같으면 다시 만들지 않는다 (화면마다 열 때 목록 · 색인을 새로 짜던 것, 2026-12-15)
MzData? _lastData;

/// 불러오기 (테스트는 TagAtlas.source 를 바꿔 끼운다)
Future<MzData> loadMzData() async {
  final kr = await TagAtlas.book(TagGame.mezastar, mezastarRegions.first);
  final others = <TagBook>[];
  for (final r in mezastarRegions.skip(1)) {
    if (r.file != mezastarIntlFile) continue; // 일본판은 다른 게임 (태그가 다르다)
    try {
      others.add(await TagAtlas.book(TagGame.mezastar, r));
    } on Object {
      // 그 지역만 건너뛴다
    }
  }
  final last = _lastData;
  if (last != null &&
      identical(last.kr, kr) &&
      last.others.length == others.length &&
      [for (var i = 0; i < others.length; i++) identical(last.others[i], others[i])].every((x) => x)) {
    return last;
  }
  return _lastData = MzData(kr, others);
}

/// 같은 칸은 한 번만 바꾼다 — 순위는 화면을 그릴 때마다 수백 장을 바꿨다
final _fighters = Expando<MzFighter>('fighterOf');

/// 기다리는 중 · 못 받음 화면 (받았으면 null) — 배틀 추천 · 배틀 기록이 같이 쓴다
Widget? mzWaiting(AsyncSnapshot<MzData> snap, VoidCallback onRetry) {
  if (snap.connectionState != ConnectionState.done) return const LoadingView();
  if (snap.hasError) return ErrorView(message: '${snap.error}', onRetry: onRetry);
  return null;
}

/// 태그 → 엔진이 쓰는 모양 (배틀 수치가 없으면 null)
MzFighter? fighterOf(TagCard c) {
  final b = c.battle;
  if (b == null) return null;
  return _fighters[c] ??= _makeFighter(c, b);
}

MzFighter _makeFighter(TagCard c, TagBattle b) {
  final base = b.moves.where((m) => !m.gimmick).firstOrNull;
  return MzFighter(
    id: c.tagId,
    types: c.types,
    hp: b.hp,
    atk: b.atk,
    def: b.def,
    spa: b.spa,
    spd: b.spd,
    spe: b.spe,
    energy: b.energy,
    grade: c.grade ?? 0,
    gimmick: gimmickOf(b.gimmick),
    wheel: b.wheel,
    mega: b.mega,
    species: c.name,
    moves: [
      for (final m in b.moves)
        // 다이 · Z 기술은 위력 · 물리/특수 자료가 없다 → 바탕 기술 것 (본편도 바탕 기술로 정한다)
        if (m.gimmick && m.arGuess && base != null)
          MzMove(name: m.name, type: m.type, category: base.category, ar: base.ar, guess: true, gimmick: true)
        else
          MzMove(name: m.name, type: m.type, category: m.category, ar: m.ar, guess: m.arGuess, gimmick: m.gimmick),
    ],
  );
}

/// 태그마다 가진 장 수 (지역 인쇄를 더함) — 2장이면 같은 태그를 두 번 쓸 수 있다
Map<String, int> mzCopiesOf(UserStore store) {
  final out = <String, int>{};
  for (final id in store.tagOwned) {
    final t = mzTagOf(id);
    out[t] = (out[t] ?? 0) + store.tagCount(id);
  }
  return out;
}

/// 기믹 이름 (화면)
String gimmickLabel(String g) => tr(switch (g) {
  'Mega Evolution' => '메가진화',
  'Dynamax' => '다이맥스',
  'Gigantamax' => '거다이맥스',
  'Z-Move' || 'Z-Move Signature' => 'Z기술',
  'Chain Attack' => '체인 어택',
  'Double Move' => '더블 기술',
  'Tag Move' => '태그 기술',
  _ => g,
});

/// 기믹 아이콘 — 본가 게임의 공식 도구 그림 (PokeAPI sprites, 볼 아이콘과 같은 곳). 없는 기믹이면 null
/// (2026-12-12 주인: 배틀 추천 아이콘은 직접 그리지 말고 공식 그림으로)
String? gimmickIconUrl(String g) {
  final item = switch (g) {
    'Mega Evolution' => 'key-stone',
    'Dynamax' || 'Gigantamax' => 'dynamax-band',
    'Z-Move' || 'Z-Move Signature' => 'z-ring',
    'Terastal' || 'Terastallize' => 'tera-orb',
    'Tag Move' => 'destiny-knot', // 본편에 같은 도구가 없다 — 둘을 잇는 「빨간실」 (연결의 끈은 밤 모드에서 안 보인다)
    _ => null,
  };
  return item == null ? null : 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/$item.png';
}

Widget? gimmickIcon(String g, {double size = 20}) {
  final url = gimmickIconUrl(g);
  if (url == null) return null;
  return Tooltip(
    message: gimmickLabel(g),
    child: SizedBox.square(
      dimension: size,
      child: AppImage(url, fit: BoxFit.contain),
    ),
  );
}

/// 배율 글자 (2.56 · 1.6 · 1 · 0.65)
String multLabel(double m) {
  final s = m.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// 배율 색: 굉장함 = 강조, 별로 = 흐리게, 보통 = 그대로
Color multColor(double m) => m > 1.05 ? Gp.own : (m < 0.95 ? Gp.danger : Gp.muted);

// ── R-13 입구 줄 ──────────────────────────────────────────────────────────────────

class MzToolRow extends StatelessWidget {
  const MzToolRow({
    super.key,
    this.onPicked,
    this.onReturned,
    this.padding = const EdgeInsets.symmetric(horizontal: Gp.gutter),
    this.perRow = 0,
  });

  /// 한 줄 칸 수 (0 = 전부 한 줄 — 도감 화면, 3 = 손잡이 판 A)
  final int perRow;

  /// 누른 뒤 (손잡이 판을 닫을 때)
  final VoidCallback? onPicked;

  /// 연 화면에서 돌아온 뒤 (손잡이 판을 다시 열 때 — 2026-12-12 주인: 뒤로 가면 홈으로 떨어졌다)
  final VoidCallback? onReturned;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => EdgeToolRow(
    padding: padding,
    onPicked: onPicked,
    onReturned: onReturned,
    // 차례: 배틀 추천 · 순위 · 배틀 기록 · 통계 · 하트 · QR — QR 은 맨 끝 주황 (2026-12-28 주인, 도감 줄 · 손잡이 판 같게)
    highlight: const Key('mz-tool-qr'),
    perRow: perRow,
    items: [
      (const Key('mz-tool-battle'), Icons.bolt_outlined, '배틀 추천', (_) => const BattleScreen()),
      (const Key('mz-tool-rank'), Icons.leaderboard_outlined, '순위', (_) => const RankScreen()),
      (const Key('mz-tool-log'), Icons.edit_note_outlined, '배틀 기록', (_) => const PlayLogScreen()),
      (const Key('mz-tool-stats'), Icons.insights_outlined, '통계', (_) => const PlayStatsScreen()),
      (const Key('mz-tool-hearts'), Icons.favorite_border, '하트', (_) => const HeartScreen()),
      (const Key('mz-tool-qr'), Icons.qr_code_2_outlined, 'QR', (_) => const QrWalletScreen()),
    ],
  );
}

/// 도구 줄 한 칸: 열쇠 · 아이콘(IconData 또는 위젯 — 베이 조합은 BeyGlyph) · 이름(번역 전) ·
/// 열 것 = 화면(WidgetBuilder) 또는 할 일(`Future<void> Function(BuildContext)` — 베이 카메라처럼 화면이 여럿)
typedef EdgeTool = (Key key, Object icon, String label, Object open);

/// 도구 줄 (메자스타 · 베이블레이드 X 같은 모양) — 아이콘 + 이름 칸이 고르게. 손잡이 판 · 홈 화면 위젯 시트가 쓴다
class EdgeToolRow extends StatelessWidget {
  const EdgeToolRow({
    super.key,
    required this.items,
    this.onPicked,
    this.onReturned,
    this.padding = const EdgeInsets.symmetric(horizontal: Gp.gutter),
    this.highlight,
    this.perRow = 0,
  });
  final List<EdgeTool> items;

  /// 한 줄 칸 수 (0 = 전부 한 줄)
  final int perRow;

  /// 이 칸만 주황 (메자스타 QR — 게임기 앞에서 바로 찾게)
  final Key? highlight;
  final VoidCallback? onPicked;
  final VoidCallback? onReturned;
  final EdgeInsets padding;

  void _open(BuildContext context, Widget page) {
    final back = onReturned;
    // 넓은 화면은 반반 칸 규칙대로 (방금 연 도구의 맞은편 칸) — 옆 칸이 보여 홈으로 떨어지지 않으니 판은 다시 열지 않는다
    if (back == null || panesShown()) {
      openPage<void>(context, page);
      return;
    }
    Navigator.of(context, rootNavigator: true).push(GpSlideRoute<void>(builder: (_) => page)).then((_) => back());
  }

  @override
  Widget build(BuildContext context) {
    final n = perRow <= 0 ? items.length : perRow;
    return Padding(
      padding: padding,
      child: Column(
        children: [
          for (var r = 0; r * n < items.length; r++) ...[
            if (r > 0) const SizedBox(height: 8),
            _row(context, [for (var k = r * n; k < (r + 1) * n; k++) k < items.length ? items[k] : null]),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, List<EdgeTool?> items) => Row(
    children: [
      for (final (i, tool) in items.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        if (tool == null) const Expanded(child: SizedBox.shrink()) else Expanded(child: _cell(context, tool)),
      ],
    ],
  );

  Widget _cell(BuildContext context, EdgeTool tool) {
    final (key, icon, label, open) = tool;
    return Material(
      // 회색 둥근 칸 (손잡이 판 · 도감 줄 한 모양, 2026-12-28)
      color: key == highlight ? Gp.star.withValues(alpha: 0.16) : Gp.soft,
      borderRadius: BorderRadius.circular(Gp.radius),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: () {
          onPicked?.call();
          switch (open) {
            case final WidgetBuilder page:
              _open(context, page(context));
            case final Future<void> Function(BuildContext) run:
              run(context).ignore();
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              SizedBox.square(
                dimension: Gp.iL,
                child: icon is IconData
                    ? Icon(icon, size: Gp.iL, color: key == highlight ? Gp.star : Gp.accent)
                    : icon as Widget,
              ),
              const SizedBox(height: 4),
              FittedBox(
                // 여섯 칸이면 좁다 — 자르지 않고 조금 줄인다
                fit: BoxFit.scaleDown,
                child: Text(
                  tr(label),
                  maxLines: 1,
                  style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── R-13a 태그 고르기 ─────────────────────────────────────────────────────────────

/// 태그 하나 고르기 → 고른 칸 (취소면 null). [pool] 순서대로 (최신 탄 먼저)
/// [sets] = 필터의 탄 칸 (한국 도감의 탄)
Future<TagCard?> pickMzTag(
  BuildContext context,
  List<TagCard> pool, {
  required String title,
  List<TagSet> sets = const [],
  ({String label, List<TagCard> pool})? first,
}) =>
    showGpSheet<TagCard>(context, tall: true, keyboard: true, builder: (sheet) => _TagPicker(pool, title, sets, first));

class _TagPicker extends StatefulWidget {
  const _TagPicker(this.pool, this.title, this.sets, this.first);
  final List<TagCard> pool;
  final String title;
  final List<TagSet> sets;

  /// 먼저 보여 줄 좁은 목록 (둘이서: 같이 쓰는 도감) — 위 칸으로 「전체」와 바꾼다
  final ({String label, List<TagCard> pool})? first;

  @override
  State<_TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<_TagPicker> {
  String _q = '';

  /// 태그 도감과 같은 필터 (등급 · 타입 · ♡ · 리본) — 2026-12-12 주인: 이름으로만 찾기 너무 어렵다
  TagFilter _filter = TagFilter();
  late bool _narrow = widget.first != null;

  List<TagCard> get _src => _narrow ? widget.first!.pool : widget.pool;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final hits = [
      for (final c in _src)
        if (c.matches(_q) && _filter.hit(c, store.tagStatus(c.id))) c,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 8),
            child: Text(
              widget.title,
              style: TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w700, color: Gp.ink),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('mz-pick-search'),
                    decoration: InputDecoration(
                      hintText: tr('이름 · 번호'),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _q = v), // STATE: 찾기 글자
                  ),
                ),
                const SizedBox(width: 4),
                FilterButton(
                  key: const Key('mz-pick-filter'),
                  count: _filter.count,
                  onTap: () async {
                    final f = await showTagFilter(
                      context,
                      cards: _src,
                      status: store.tagStatus,
                      initial: _filter,
                      sets: widget.sets,
                      gens: true,
                    );
                    if (f != null && mounted) setState(() => _filter = f); // STATE: 필터 → 칸 거르기
                  },
                ),
              ],
            ),
          ),
          if (widget.first case final f?)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0),
              child: SquareSegments<bool>(
                key: const Key('mz-pick-source'),
                values: const [true, false],
                current: _narrow,
                child: (v) => Text(v ? f.label : tr('전체')),
                onPick: (v) => setState(() => _narrow = v), // STATE: 좁은 목록 ↔ 전체
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 104,
                mainAxisSpacing: 10,
                crossAxisSpacing: 8,
                childAspectRatio: 0.72,
              ),
              itemCount: hits.length,
              itemBuilder: (context, i) => MzTagChip(
                key: ValueKey('mz-pick-${hits[i].tagId}'),
                card: hits[i],
                onTap: () => Navigator.pop(context, hits[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 네모 그림 칸 (상대 · 잡음 · 같이 하는 사람) — 이름 글자 없이 그림만. 비었으면 + (누르면 고르기).
/// [corner] = 오른쪽 위 단추(✕ · 과녁 · 체크), [lead] = 왼쪽 위(치는 순서), [frame] = 테두리 색
class TagTile extends StatelessWidget {
  const TagTile({
    super.key,
    required this.card,
    required this.onTap,
    this.tapKey,
    this.corner,
    this.lead,
    this.mark,
    this.frame,
    this.dim = false,
    this.tip = '',
  });
  final TagCard? card;
  final VoidCallback? onTap;

  /// 누르는 칸의 키 (테스트)
  final Key? tapKey;
  final Widget? corner, lead;

  /// 오른쪽 아래 작은 표시 (누가 표시했나)
  final Widget? mark;
  final Color? frame;
  final bool dim;

  /// 빈 칸의 설명 (길게 누르면)
  final String tip;

  @override
  Widget build(BuildContext context) {
    final c = card;
    final stage = StageScope.of(context);
    // 빈 칸은 태그 모양(옆으로 긴 둥근 칸), 채운 칸은 태그 그림만 — 뒤에 회색 상자를 깔지 않는다
    return AspectRatio(
      aspectRatio: aspect,
      child: Stack(
        children: [
          Positioned.fill(
            child: Material(
              color: c == null ? (stage ? Gp.stageSlot : Gp.soft) : Colors.transparent,
              shape: c == null
                  ? StadiumBorder(side: frame == null ? BorderSide.none : BorderSide(color: frame!, width: 2))
                  : RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Gp.radius),
                      side: frame == null ? BorderSide.none : BorderSide(color: frame!, width: 2),
                    ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: tapKey,
                onTap: onTap,
                child: c == null
                    ? Icon(Icons.add, color: stage ? Gp.stageInk : Gp.muted, semanticLabel: tip.isEmpty ? null : tip)
                    : Opacity(
                        opacity: dim ? 0.35 : 1,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: AppImage(c.image, fit: BoxFit.contain),
                        ),
                      ),
              ),
            ),
          ),
          if (lead != null) Positioned(left: 0, top: 0, child: lead!),
          if (corner != null) Positioned(right: 0, top: 0, child: corner!),
          if (mark != null) Positioned(right: 2, bottom: 2, child: mark!),
        ],
      ),
    );
  }

  /// 가로 / 세로 — 가로 태그가 칸에 꽉 차는 비율 (세로 태그는 높이에 맞는다)
  static const aspect = 1.55;
}

/// [TagTile] 오른쪽 위 작은 ✕ — 칸 비우기
class TileClear extends StatelessWidget {
  const TileClear({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('초기화'),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(color: Gp.bg, shape: BoxShape.circle),
          child: Icon(Icons.close, size: 13, color: Gp.muted),
        ),
      ),
    ),
  );
}

/// 세 칸 한 줄 (폰 = 꽉 차게, 태블릿 = 칸 하나 190 까지)
class TileRow extends StatelessWidget {
  const TileRow({super.key, required this.children, this.columns = 3, this.gap = 10});
  final List<Widget> children;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = math.min(190.0, (box.maxWidth - gap * (columns - 1)) / columns);
      return Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final c in children) SizedBox(width: w, child: c)],
        ),
      );
    },
  );
}

/// 태그 그림 + 이름 (고르기 시트)
class MzTagChip extends StatelessWidget {
  const MzTagChip({super.key, required this.card, this.onTap, this.size = 72, this.caption = ''});

  final TagCard card;
  final VoidCallback? onTap;
  final double size;

  /// 이름 아래 작은 글씨 (타입 · 배율)
  final String caption;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Gp.radius),
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Gp.radius),
            child: AppImage(card.image, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          card.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
        ),
        if (caption.isNotEmpty)
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
      ],
    ),
  );
}

// ── R-13b 잘라 보이는 사진 ─────────────────────────────────────────────────────────

/// 사진에서 [box] 만 그린다 (QR) — 다시 저장하지 않고 그릴 때만 자른다
class CroppedImage extends StatefulWidget {
  const CroppedImage(this.bytes, this.box, {super.key});
  final Uint8List bytes;
  final CropBox box;

  @override
  State<CroppedImage> createState() => _CroppedImageState();
}

class _CroppedImageState extends State<CroppedImage> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(CroppedImage old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (mounted) setState(() => _img = frame.image); // STATE: 사진 풀림
    } on Object {
      // 못 푸는 사진 — 빈 칸
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    if (img == null) return const SizedBox.expand();
    final b = widget.box;
    final w = (b.right - b.left) * img.width, h = (b.bottom - b.top) * img.height;
    return AspectRatio(
      aspectRatio: h <= 0 ? 1 : w / h,
      child: CustomPaint(painter: _CropPainter(img, b)),
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.img, this.box);
  final ui.Image img;
  final CropBox box;

  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTRB(
      box.left * img.width,
      box.top * img.height,
      box.right * img.width,
      box.bottom * img.height,
    );
    canvas.drawImageRect(img, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.img != img || old.box != box;
}

// ── R-13c HP 원 ──────────────────────────────────────────────────────────────────

/// 태그 그림 둘레 원 = 남은 HP (청록 · 노랑 · 빨강 — 턴 화면의 막대와 같은 색), 이번에 깎인 만큼은 옅은 빨강. 아래 「-34%」 · 기절이면 흐리게 + ✕
class HpRing extends StatelessWidget {
  const HpRing({super.key, required this.image, required this.after, this.before, this.size = 44, this.label = true});
  final String image;

  /// 0–1 남은 HP (맞은 뒤) · 맞기 전 (없으면 깎인 칸 없이)
  final double after;
  final double? before;
  final double size;

  /// 아래에 깎인 % 를 적을까
  final bool label;

  static Color colorOf(double left) => left > 0.5 ? Gp.hpHigh : (left > 0.2 ? Gp.hpMid : Gp.hpLow);

  @override
  Widget build(BuildContext context) {
    final down = after <= 0;
    final lost = ((before ?? after) - after).clamp(0.0, 1.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _RingPainter(after: after.clamp(0, 1), lost: lost, track: Gp.line, lostColor: Gp.danger),
            child: Padding(
              padding: EdgeInsets.all(size * 0.12),
              child: Opacity(
                opacity: down ? 0.35 : 1,
                child: ClipOval(
                  child: ColoredBox(
                    color: Gp.soft,
                    child: AppImage(image, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (label)
          SizedBox(
            height: 16,
            child: down
                ? Icon(Icons.close, size: 14, color: Gp.danger)
                : lost > 0.005
                ? Text(
                    '-${(lost * 100).round()}%',
                    style: TextStyle(fontSize: Gp.t11, fontWeight: FontWeight.w700, color: Gp.danger),
                  )
                : null,
          ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.after, required this.lost, required this.track, required this.lostColor});
  final double after, lost;
  final Color track, lostColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    Paint p(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt
      ..color = c;
    const start = -1.5708; // 12시
    canvas.drawArc(rect, 0, 6.2832, false, p(track));
    if (after > 0) canvas.drawArc(rect, start, 6.2832 * after, false, p(HpRing.colorOf(after)));
    if (lost > 0) {
      canvas.drawArc(rect, start + 6.2832 * after, 6.2832 * lost, false, p(lostColor.withValues(alpha: 0.35)));
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.after != after || old.lost != lost || old.track != track;
}
