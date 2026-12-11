// 메자스타 도구 공통 — 배틀 추천(r_battle_screen) · 한 판 기록(r_play_log_screen) · 통계(r_play_stats_screen) ·
// QR 지갑(r_qr_wallet) 이 같이 쓰는 것: 데이터 불러오기, 태그 → 배틀 수치, 태그 고르기 시트, 잘라 보이는 사진, 입구 줄.
//
// ┌──────── 디자인 가이드 대응표: R 메자스타 도구 입구 ───────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                │ 비즈니스 명칭(한글)                          │ 원칙(P번호) │
// │ R-13  │ MzToolRow (아이콘 + 이름 4칸)  │ 태그 도감 KR 위 · 손잡이 판: 배틀 추천 · 한 판 기록 · 통계 · QR │ P07 · P06 │
// │ R-13a │ pickMzTag (시트: 찾기 + 격자)  │ 상대 · 노린 포켓몬 · 받은 태그 고르기 (최신 탄 먼저, 그림 + 이름만) │ P06 · P07 │
// │ R-13b │ CroppedImage                 │ 사진에서 고른 틀만 그리기 (QR)               │ P02         │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/tag_atlas.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/photo_crop.dart';
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_screen.dart';
import 'r_play_log_screen.dart';
import 'r_play_stats_screen.dart';
import 'r_qr_wallet.dart';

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

  /// 내 구매함의 메자스타 태그 (국제판, 배틀 수치가 있는 것) — 한 태그 한 번
  List<TagCard> mine(Set<String> owned) {
    final seen = <String>{};
    return [
      for (final id in owned)
        if (byId[id] case final TagCard c when !c.isSupport && c.battle != null && seen.add(c.tagId)) c,
    ];
  }
}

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
  return MzData(kr, others);
}

/// 태그 → 엔진이 쓰는 모양 (배틀 수치가 없으면 null)
MzFighter? fighterOf(TagCard c) {
  final b = c.battle;
  if (b == null) return null;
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
    moves: [
      for (final m in b.moves) MzMove(name: m.name, type: m.type, category: m.category, ar: m.ar, gimmick: m.gimmick),
    ],
  );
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

/// 배율 글자 (2.56 · 1.6 · 1 · 0.65)
String multLabel(double m) {
  final s = m.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// 배율 색: 굉장함 = 강조, 별로 = 흐리게, 보통 = 그대로
Color multColor(double m) => m > 1.05 ? Gp.own : (m < 0.95 ? Gp.danger : Gp.muted);

// ── R-13 입구 줄 ──────────────────────────────────────────────────────────────────

class MzToolRow extends StatelessWidget {
  const MzToolRow({super.key, this.onPicked, this.padding = const EdgeInsets.symmetric(horizontal: Gp.gutter)});

  /// 누른 뒤 (손잡이 판을 닫을 때)
  final VoidCallback? onPicked;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final items = [
      (const Key('mz-tool-battle'), Icons.bolt_outlined, '배틀 추천', () => openPage(context, const BattleScreen())),
      (const Key('mz-tool-log'), Icons.edit_note_outlined, '한 판 기록', () => openPage(context, const PlayLogScreen())),
      (const Key('mz-tool-stats'), Icons.insights_outlined, '통계', () => openPage(context, const PlayStatsScreen())),
      (const Key('mz-tool-qr'), Icons.qr_code_2_outlined, 'QR', () => openPage(context, const QrWalletScreen())),
    ];
    return Padding(
      padding: padding,
      child: Row(
        children: [
          for (final (i, (key, icon, label, open)) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Material(
                color: Gp.panel,
                borderRadius: BorderRadius.circular(Gp.radius),
                child: InkWell(
                  key: key,
                  borderRadius: BorderRadius.circular(Gp.radius),
                  onTap: () {
                    onPicked?.call();
                    open();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: [
                        Icon(icon, size: Gp.iL, color: Gp.accent),
                        const SizedBox(height: 4),
                        Text(
                          tr(label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── R-13a 태그 고르기 ─────────────────────────────────────────────────────────────

/// 태그 하나 고르기 → 고른 칸 (취소면 null). [pool] 순서대로 (최신 탄 먼저)
Future<TagCard?> pickMzTag(BuildContext context, List<TagCard> pool, {required String title}) =>
    showGpSheet<TagCard>(context, tall: true, keyboard: true, builder: (sheet) => _TagPicker(pool, title));

class _TagPicker extends StatefulWidget {
  const _TagPicker(this.pool, this.title);
  final List<TagCard> pool;
  final String title;

  @override
  State<_TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<_TagPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final hits = [
      for (final c in widget.pool)
        if (c.matches(_q)) c,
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
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            child: TextField(
              key: const Key('mz-pick-search'),
              decoration: InputDecoration(hintText: tr('이름 · 번호'), prefixIcon: const Icon(Icons.search), isDense: true),
              onChanged: (v) => setState(() => _q = v), // STATE: 찾기 글자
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

/// 태그 그림 + 이름 (고르기 시트 · 상대 칸)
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
