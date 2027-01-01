// 화면 R-QR: 메자스타 QR 지갑 — 기계 앞에서 매번 찍는 내 트레이너 ID QR · 서포트 포켓몬 티켓 QR 을 넣어 두고 크게 보여 준다.
//
// ┌──────── 디자인 가이드 대응표: R-QR QR 지갑 ───────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                    │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ QR-1  │ _QrCard (트레이너 ID, 화면 위 크게)  │ 내 트레이너 ID QR: 넣기 · 범위 · 바꾸기 · 지우기 (이 기기에만) │ P07 · P05 │
// │ QR-2  │ ThumbRow (서포트 티켓 줄)           │ 지금 서포트 포켓몬 티켓: 공식 그림 · 기술 · n탄 — 누르면 공식 티켓 크게 (QR-5) │ P06 · P07 │
// │ QR-3  │ addQrPhoto (카메라 · 갤러리 → 틀)    │ 사진에서 QR 을 찾아 자동으로 자르고, 못 찾으면 손으로 틀 │ P07 · P09 │
// │ QR-4  │ QrFullScreen (흰 바탕)             │ QR 크게 보기 — 기계에 갖다 대기             │ P02 · P08   │
// │ QR-5  │ TicketFullScreen (흰 바탕)         │ 서포트 티켓 크게: 공식 그림에서 QR 을 찾아 크게 (못 찾으면 티켓 전체) · 내 사진이 있으면 그것 │ P02 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 사진 · 틀은 이 기기 파일(mezastar_qr.json)에만 — 계정 · 다른 기기로 가지 않는다 (트레이너 ID 는 내 계정 열쇠 —
// 로그인해도 다른 기기에서 보이지 않는다, 기기마다 한 번 찍는다).
// 서포트 티켓은 공식 사이트 그림에 QR 이 들어 있어 사진 없이 바로 크게 (2026-12-12 주인: 직접 올리지 않게).
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/mezastar_qr.dart';
import '../data/net_image_files.dart';
import '../data/qr_finder.dart';
import '../data/tag_atlas.dart';
import '../home_widgets.dart';
import '../l10n/l10n.dart';
import '../logic/photo_crop.dart';
import '../theme.dart';
import '../widgets.dart';
import 'e_photo_crop_screen.dart' show pickPhotoCrop;
import 'r_mezastar_screen.dart' show typeIcon;
import 'r_mezastar_tools.dart';
import 't_photo_screen.dart' show PhotoChoice, askPhotoSource, photoPicker;

/// 사진 속 QR 찾기 — 테스트는 바꿔 끼운다
QrFinder qrFinder = findQrBox;

/// 위젯 QR 창(앱을 켜지 않고 뜨는 것)에 지금 서포트 티켓을 보낸다 — 앱을 켤 때 · QR 지갑에서 바꿀 때 (안드로이드만)
Future<void> syncWidgetTickets() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    final d = await loadMzData();
    await HomeWidgets.pushTickets(d.supports, bytesOf: ticketBytes, findQr: qrFinder);
  } on Object {
    // 도감 · 그림을 못 받으면 다음에
  }
}

class QrWalletScreen extends StatefulWidget {
  const QrWalletScreen({super.key});

  @override
  State<QrWalletScreen> createState() => _QrWalletScreenState();
}

class _QrWalletScreenState extends State<QrWalletScreen> {
  late final Future<MzData> _data = loadMzData();

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: BarTitle(tr('QR 지갑'))),
    body: ListenableBuilder(
      listenable: MzQrStore.instance,
      builder: (context, _) {
        final qr = MzQrStore.instance;
        return FutureBuilder<MzData>(
          future: _data,
          builder: (context, snap) {
            final supports = snap.data?.supports ?? const <TagCard>[];
            return ListView(
              padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 32),
              children: [
                SectionHeader(tr('내 트레이너 ID')),
                _QrCard(
                  entry: qr[mzAccountQr],
                  onAdd: () => addQrPhoto(context, mzAccountQr),
                  onOpen: () => openQrFull(context, mzAccountQr, tr('내 트레이너 ID')),
                  onRemove: () => _remove(mzAccountQr),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 6, Gp.gutter, 0),
                  child: Text(
                    tr('QR 사진은 이 휴대폰에만 저장돼요'),
                    style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                  ),
                ),
                SectionHeader(tr('서포트 포켓몬 티켓')),
                if (snap.connectionState != ConnectionState.done)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: MiniSpinner()),
                  )
                else if (supports.isEmpty)
                  EmptyView(message: tr('서포트 포켓몬 티켓 정보가 없어요'))
                else
                  for (final s in supports)
                    ThumbRow(
                      key: ValueKey('qr-support-${s.id}'),
                      image: s.image,
                      title: s.name,
                      subtitle: joinDot([
                        s.local,
                        if (s.supportSet > 0) trf('{n}탄', {'n': '${s.supportSet}'}),
                      ]),
                      leading: s.types.isEmpty ? null : typeIcon(s.types.first),
                      trailing: Icon(Icons.qr_code_2, color: Gp.accent),
                      onTap: () => openTicketFull(context, s),
                    ),
              ],
            );
          },
        );
      },
    ),
  );

  void _remove(String key) {
    final old = MzQrStore.instance[key];
    unawaited(MzQrStore.instance.remove(key));
    if (!mounted || old == null) return;
    showToast(context, tr('QR 을 지웠어요'), onUndo: () => MzQrStore.instance.put(key, old.bytes, old.box));
  }
}

/// QR-1 트레이너 ID — 화면 위에 크게 (기계 앞에서 바로 갖다 대게, 2026-12-28 주인). 아래에 범위 · 사진 · 삭제 아이콘
class _QrCard extends StatelessWidget {
  const _QrCard({required this.entry, required this.onAdd, required this.onOpen, required this.onRemove});
  final MzQrEntry? entry;
  final VoidCallback onAdd, onOpen, onRemove;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final side = (MediaQuery.sizeOf(context).width - Gp.gutter * 2).clamp(160.0, 280.0);
    return Column(
      children: [
        Center(
          child: Material(
            // 없을 때는 앱 전체 빈 칸 모양 (회색 바탕 · 회색 아이콘), 있을 때는 흰 바탕 위 QR
            color: e == null ? Gp.soft : Colors.white,
            borderRadius: BorderRadius.circular(Gp.radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('qr-account'),
              onTap: e == null ? onAdd : onOpen,
              child: SizedBox.square(
                dimension: side,
                child: e == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.qr_code_2, size: 64, color: Gp.faint),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_a_photo_outlined, size: Gp.iM, color: Gp.muted),
                              const SizedBox(width: 6),
                              Text(
                                tr('사진 추가'),
                                style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Padding(padding: const EdgeInsets.all(12), child: CroppedImage(e.bytes, e.box)),
              ),
            ),
          ),
        ),
        if (e != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const Key('qr-account-crop'),
                tooltip: tr('범위 조정'),
                icon: const Icon(Icons.crop),
                onPressed: () => cropQr(context, mzAccountQr),
              ),
              IconButton(
                key: const Key('qr-account-change'),
                tooltip: tr('사진 교체'),
                icon: const Icon(Icons.add_a_photo_outlined),
                onPressed: onAdd,
              ),
              IconButton(
                key: const Key('qr-account-remove'),
                tooltip: tr('삭제'),
                icon: const Icon(Icons.delete_outline),
                onPressed: onRemove,
              ),
            ],
          ),
      ],
    );
  }
}

/// QR-3 사진 넣기: 카메라 · 갤러리 → QR 자동 찾기 → (못 찾으면) 손으로 틀 → 저장. 취소하면 아무것도 안 바뀐다
Future<void> addQrPhoto(BuildContext context, String key) async {
  final choice = await askPhotoSource(context);
  if (choice == null || choice == PhotoChoice.remove) return;
  final Uint8List? photo = await photoPicker(choice == PhotoChoice.camera ? ImageSource.camera : ImageSource.gallery);
  if (photo == null || !context.mounted) return;
  var box = await qrFinder(photo);
  if (!context.mounted) return;
  if (box == null) {
    showToast(context, tr('QR 을 못 찾았어요 — 틀을 맞춰 주세요'));
    box = await pickPhotoCrop(context, photo, fullCrop);
    if (box == null) return;
  }
  unawaited(MzQrStore.instance.put(key, photo, box));
  if (context.mounted) showToast(context, tr('QR 을 넣었어요'));
}

/// 넣어 둔 QR 사진의 틀만 다시 (사진은 그대로) — 2026-12-26 주인: 다시 고르지 않고 바로 자르기
Future<void> cropQr(BuildContext context, String key) async {
  final e = MzQrStore.instance[key];
  if (e == null) return;
  final box = await pickPhotoCrop(context, e.bytes, e.box, title: tr('QR 범위'), hint: tr('QR 만 들어가게 모서리를 끌어 주세요'));
  if (box == null || !context.mounted) return;
  unawaited(MzQrStore.instance.put(key, e.bytes, box));
  showToast(context, tr('QR 범위를 바꿨어요'), onUndo: () => MzQrStore.instance.put(key, e.bytes, e.box));
}

/// QR-4 크게 보기
/// 크게 보기에서 지웠으면 연 화면에 토스트(되돌리기) — 크게 보기는 닫혀서 그 화면에서 띄울 수 없다
Future<void> openQrFull(BuildContext context, String key, String label) async {
  final removed = await Navigator.of(context).push<MzQrEntry>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => QrFullScreen(qrKey: key, label: label),
    ),
  );
  if (removed == null || !context.mounted) return;
  showToast(context, tr('QR 을 지웠어요'), onUndo: () => MzQrStore.instance.put(key, removed.bytes, removed.box));
}

class QrFullScreen extends StatelessWidget {
  const QrFullScreen({super.key, required this.qrKey, required this.label, this.embedded = false});
  final String qrKey;
  final String label;

  /// 태그스타 화면의 QR 칸 안 (TagstarScreen) — 뒤로 단추 없이, 바꾸기 · 지우기 뒤에도 칸을 닫지 않는다
  final bool embedded;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: MzQrStore.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final e = MzQrStore.instance[qrKey];
    // QR 은 밤 모드에서도 흰 바탕 · 검은 칸 그대로 (기계가 읽게)
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        automaticallyImplyLeading: !embedded,
        title: Text(label),
        actions: [
          if (e != null) ...[
            IconButton(
              key: const Key('qr-full-crop'),
              tooltip: tr('범위 조정'),
              icon: const Icon(Icons.crop),
              onPressed: () => cropQr(context, qrKey),
            ),
            IconButton(
              key: const Key('qr-full-change'),
              tooltip: tr('사진 교체'),
              icon: const Icon(Icons.add_a_photo_outlined),
              onPressed: () async {
                await addQrPhoto(context, qrKey);
                if (context.mounted && !embedded) Navigator.pop(context);
              },
            ),
            IconButton(
              key: const Key('qr-full-remove'),
              tooltip: tr('삭제'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                final old = MzQrStore.instance[qrKey];
                unawaited(MzQrStore.instance.remove(qrKey)); // 화면은 바로 (파일 쓰기는 뒤에서)
                if (!embedded) {
                  Navigator.pop(context, old);
                } else if (old != null) {
                  showToast(context, tr('QR 을 지웠어요'), onUndo: () => MzQrStore.instance.put(qrKey, old.bytes, old.box));
                }
              },
            ),
          ],
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: e == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('QR 이 없어요'), style: const TextStyle(color: Colors.black)),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      key: const Key('qr-full-add'),
                      onPressed: () => addQrPhoto(context, qrKey),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(tr('추가')),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: CroppedImage(e.bytes, e.box, key: const Key('qr-full-image')),
                ),
        ),
      ),
    );
  }
}

/// QR-5 서포트 티켓 크게 — 내가 찍어 넣은 사진이 있으면 그것, 아니면 공식 티켓 그림
Future<void> openTicketFull(BuildContext context, TagCard card) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) =>
        MzQrStore.instance.has(card.id) ? QrFullScreen(qrKey: card.id, label: card.name) : TicketFullScreen(card: card),
  ),
);

/// 공식 티켓 그림 받기 — 테스트는 바꿔 끼운다
@visibleForTesting
Future<Uint8List?> Function(String url) ticketBytes = (url) async {
  try {
    return await (await NetImageFiles.manager.getSingleFile(url)).readAsBytes();
  } on Object {
    return null;
  }
};

class TicketFullScreen extends StatefulWidget {
  const TicketFullScreen({super.key, required this.card, this.embedded = false});
  final TagCard card;

  /// 태그스타 화면의 QR 칸 안 — 뒤로 단추 없이
  final bool embedded;

  @override
  State<TicketFullScreen> createState() => _TicketFullScreenState();
}

class _TicketFullScreenState extends State<TicketFullScreen> {
  Uint8List? _bytes;
  CropBox? _box;
  bool _whole = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    final b = await ticketBytes(widget.card.image);
    if (b == null || !mounted) return;
    final box = await qrFinder(b);
    if (mounted) {
      setState(() {
        _bytes = b; // STATE: 티켓 그림 · QR 틀
        _box = box;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes, box = _box;
    final qr = bytes != null && box != null && !_whole;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        automaticallyImplyLeading: !widget.embedded,
        title: Text(widget.card.name),
        actions: [
          if (box != null)
            IconButton(
              key: const Key('ticket-whole'),
              tooltip: _whole ? tr('QR 단독') : tr('티켓 전체'),
              icon: Icon(_whole ? Icons.qr_code_2 : Icons.crop_free),
              onPressed: () => setState(() => _whole = !_whole), // STATE: QR 만 ↔ 티켓 전체
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: qr
                ? CroppedImage(bytes, box, key: const Key('ticket-qr'))
                : InteractiveViewer(
                    maxScale: 4,
                    child: AppImage(widget.card.image, key: const Key('ticket-image'), fit: BoxFit.contain),
                  ),
          ),
        ),
      ),
    );
  }
}
