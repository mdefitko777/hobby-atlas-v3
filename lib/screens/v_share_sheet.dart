// 화면 V: 공유 카드 — 내 컬렉션 요약 · 도감 작품 진행 · 상품 하나를 그림(PNG)으로 공유 · 저장
//
// ┌──────── 디자인 가이드 대응표: V 공유 카드 ─────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ V-1  │ 바텀 시트 + RepaintBoundary 미리보기 │ 공유할 카드 그대로 보기                  │ P02 · P01     │
// │ V-2  │ CollectionShareCard                 │ 내 컬렉션: 아바타 · Lv · ♡ · 리본 · 예약 · 박스 아트 │ P07 · P08 │
// │ V-3  │ GuideShareCard                      │ 도감 작품: 켜진 칸 / 전체 · 칸 격자        │ P01 · P07     │
// │ V-4  │ 워터마크 "HA · @아이디"              │ 어디서 만든 카드인지 (내 아이디)          │ P10           │
// │ V-5  │ 아래 단추: 저장(테두리) · 공유(채움)  │ 안드로이드 공유 창(share_plus) · 파일로 저장 │ P07 · P03   │
// │ V-6  │ KitShareCard + 링크 버튼            │ 상품 카드: 공식 로고 · 이름 ─ 정가 · 같은 크기 사진 · QR(상품 링크) │ P01 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 입구: 서랍 › 공유 카드 · 내 정보(I) 맨 아래 공유 카드 · 작품 도감(G-4) 머리 공유 · 상품 상세(D-18) 공유. 전환: 덮기(바텀 시트).
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../channels.dart' show lineCovers, lineCoverStyles;
import '../data/catalog.dart';
import '../l10n/l10n.dart';
import '../level.dart';
import '../logic/kit_link.dart';
import '../logic/category_browse.dart' show typeKeyOf;
import '../logic/kit_rules.dart' show kitPrice;
import '../logic/level_math.dart';
import '../marks.dart';
import '../models.dart';
import '../sync/account.dart';
import '../theme.dart';
import '../widgets.dart';
import 'u_social.dart' show MyAvatar;

/// V-1 · V-5 카드 미리보기 + 공유 · 저장 — [fileName] 은 확장자 없이
/// [onLink] 가 있으면 세 번째 버튼: 그림 없이 링크 글만 보내기 (상품)
Future<void> showShareCard(
  BuildContext context, {
  required Widget card,
  required String fileName,
  VoidCallback? onLink,
}) {
  final key = GlobalKey();
  return showGpSheet<void>(
    context,
    tall: true,
    builder: (sheet) => _ShareSheet(boundary: key, card: card, fileName: '$fileName.png', onLink: onLink),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.boundary, required this.card, required this.fileName, this.onLink});
  final GlobalKey boundary;
  final Widget card;
  final String fileName;
  final VoidCallback? onLink;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(Uint8List png) f) async {
    if (_busy) return;
    setState(() => _busy = true); // STATE: 찍는 중 → 버튼 잠금
    try {
      final png = await captureCard(widget.boundary);
      if (png == null) throw StateError(tr('카드를 그리지 못했어요'));
      await f(png);
    } on Object catch (e) {
      // "Bad state:" 같은 머리 없이
      if (mounted) showToast(context, trf('만들지 못했어요: {error}', {'error': errorText(e)}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() => _run(
    (png) => SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: widget.fileName)],
        fileNameOverrides: [widget.fileName],
      ),
    ),
  );

  Future<void> _save() => _run((png) async {
    final uri = await FilePicker.saveFile(fileName: widget.fileName, bytes: png, mimeType: 'image/png');
    if (mounted && uri != null) showToast(context, tr('저장했어요'));
  });

  @override
  Widget build(BuildContext context) {
    // 아래 단추: 저장 · 링크 = 테두리, 공유 = 채움 (공통화면3_c.png — 주 단추는 채움, 보조는 테두리)
    Widget action(IconData icon, String label, VoidCallback onTap, {Key? key, bool primary = false}) {
      final style = ButtonStyle(minimumSize: const WidgetStatePropertyAll(Size(0, 48)));
      final onPressed = _busy ? null : onTap;
      final child = Text(label);
      final leading = Icon(icon, size: Gp.iS);
      return Expanded(
        child: primary
            ? FilledButton.icon(key: key, style: style, onPressed: onPressed, icon: leading, label: child)
            : OutlinedButton.icon(key: key, style: style, onPressed: onPressed, icon: leading, label: child),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // V-1 찍히는 그대로 (폭이 좁은 폰은 줄여서 보인다)
            FittedBox(
              child: RepaintBoundary(key: widget.boundary, child: widget.card),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                action(Icons.download_outlined, tr('저장'), _save, key: const ValueKey('share-card-save')),
                if (widget.onLink case final link?) ...[
                  const SizedBox(width: 10),
                  action(Icons.link, tr('링크 공유'), link, key: const ValueKey('share-card-link')),
                ],
                const SizedBox(width: 10),
                action(
                  Icons.ios_share,
                  tr('공유'),
                  _share,
                  key: const ValueKey('share-card-share'),
                  primary: true,
                ), // V-5
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// V-2 내 컬렉션 카드 — 서랍 · 내 정보에서. [level] 을 모르면 도감에서 센다
Future<void> openCollectionShare(BuildContext context, {Loaders loaders = const Loaders(), int? level}) async {
  final marks = Marks.read(context);
  final me = marks.store;
  final account = AccountScope.read(context);
  var lv = level;
  if (lv == null) {
    try {
      lv = guideLevel((await loadLevel(loaders)).lit, 0, owned: me.ownedCount);
    } on Object {
      lv = guideLevel(0, 0, owned: me.ownedCount);
    }
  }
  if (!context.mounted) return;
  final owned = me.idsWith(const {CollectStatus.owned});
  final byId = Catalog.instance.byId;
  final meLabel = tr('나');
  final name = account.signedIn ? account.displayName : meLabel;
  final handle = account.signedIn ? account.handle : '';
  await showShareCard(
    context,
    fileName: 'hobby-atlas-collection',
    card: CollectionShareCard(
      avatar: MyAvatar(fallback: name.characters.isEmpty ? meLabel : name.characters.first, size: 56, ringWidth: 2.5),
      name: name.isEmpty ? meLabel : name,
      handle: handle,
      level: LevelChip(level: lv),
      liked: me.wantedCount,
      owned: owned.length,
      preorders: me.activePreorders.keys.where((id) => me.statusOf(id) != CollectStatus.owned).length,
      thumbs: [
        for (final id in owned)
          if (byId[id]?.image case final img? when img.isNotEmpty) img,
      ].take(CollectionShareCard.maxThumbs).toList(),
    ),
  );
}

/// V-3 도감 작품 카드 — 작품 도감(G-4) 머리에서. [tiers] = 기체 칸마다 지금 단계
Future<void> openGuideShare(BuildContext context, {required GuideWork work, required List<CellTier> tiers}) {
  final account = AccountScope.read(context);
  return showShareCard(
    context,
    fileName: 'hobby-atlas-${work.id}',
    card: GuideShareCard(
      image: work.image,
      name: work.name,
      handle: account.signedIn ? account.handle : '',
      tiers: tiers,
    ),
  );
}

/// V-6 상품 카드 — 상품 상세(D-18) 공유. [onLink] = 링크 글만 보내기 (전의 공유 버튼이 하던 일).
/// 건담 작품 로고를 찾으려고 도감 색인을 잠깐(3초까지) 기다린다 — 못 받으면 작품 로고 없이
Future<void> openKitShare(
  BuildContext context,
  Kit k, {
  VoidCallback? onLink,
  Loaders loaders = const Loaders(),
}) async {
  final account = AccountScope.read(context);
  var index = GuideIndex.empty;
  if (k.franchiseId == 'gundam') {
    try {
      index = await loaders.guideIndex().timeout(const Duration(seconds: 3));
    } on Object {
      // 도감이 없는 기기 · 오프라인 — 작품 로고 없이
    }
  }
  if (!context.mounted) return;
  final line = kitShareLineLogo(k);
  final unit = index.unitOf(k.id);
  final workLogo = unit == null ? '' : index.work(unit.workId)?.image ?? '';
  await showShareCard(
    context,
    fileName: 'hobby-atlas-${k.id}',
    onLink: onLink,
    card: KitShareCard(
      image: k.image,
      gallery: k.gallery,
      name: k.name,
      subName: k.nameJa == k.name ? '' : k.nameJa,
      logos: [
        if (line != null) KitLogo(line.$1, bg: line.$2),
        if (workLogo.isNotEmpty) KitLogo(workLogo),
      ],
      date: k.date.isEmpty ? '' : dateDot(k.date),
      price: kitPrice(k),
      pbRange: k.pbOpens.isEmpty && k.pbCloses.isEmpty
          ? ''
          : trf('PB 예약 {range}', {'range': '${dateDot(k.pbOpens)} – ${dateDot(k.pbCloses)}'}),
      handle: account.signedIn ? account.handle : '',
      link: kitShareUrl(k.id),
    ),
  );
}

/// 상품의 공식 라인 로고 (종류 도감 칸과 같은 그림 · 흰 로고의 바탕색) — 없으면 null
(String, Color?)? kitShareLineLogo(Kit k) {
  final key = typeKeyOf(k.franchiseId, k);
  final img = lineCovers[k.franchiseId]?[key] ?? '';
  final bg = lineCoverStyles[k.franchiseId]?[key]?.bg;
  return img.isEmpty ? null : (img, bg == null ? null : Color(bg));
}
