// 베이 카메라 — 블레이드를 찍으면 기기 안 생김새 모델(메자스타 화면 찍기와 같은 것)로 블레이드 후보를 보여 주고,
// 고르면 조합 화면이 그 블레이드를 끼운 채 열려 래칫 → 비트 고르기(많이 쓰는 조합 먼저)로 이어진다.
// 블레이드 그림 벡터는 처음 한 번 기기에서 만들어 bbx_blade_vectors.bin 에 남긴다. 사진은 기기 밖으로 안 나간다.
// 2026-12-23 주인: 「拍照识图」 — 베이블레이드 X 도구 줄 · 홈 화면 위젯의 카메라.
//
// ┌──────── 디자인 가이드 대응표: T-C 베이 카메라 ───────────────────────────────────┐
// │ 번호  │ Flutter 위젯명          │ 비즈니스 명칭(한글)                               │ 원칙(P번호) │
// │ TC-1  │ AlertDialog            │ 생김새 모델 받기 (처음 한 번)                       │ P05        │
// │ TC-2  │ BbxBladeSheet          │ 찍은 사진 · 그림 준비 n/m · 블레이드 후보 격자       │ P06 · P09  │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../api.dart';
import '../bbx/bbx.dart';
import '../data/net_image_files.dart';
import '../detail_pane.dart' show openPage;
import '../l10n/l10n.dart';
import '../logic/bbx_builder.dart';
import '../logic/photo_crop.dart' show CropBox;
import '../ml/mz_tag_vectors.dart';
import '../ml/visual_search.dart';
import '../theme.dart';
import '../widgets.dart';
import 't_bbx_builder_screen.dart';
import 't_photo_screen.dart' show pickPhoto;

const _vectorFile = 'bbx_blade_vectors.bin';

/// 가운데 80% — 블레이드는 보통 사진 가운데, 바닥 · 손을 덜 보게
const CropBox _middle = (left: 0.1, top: 0.1, right: 0.9, bottom: 0.9);

Future<Uint8List?> _imageBytes(String url) async {
  try {
    return await (await NetImageFiles.manager.getSingleFile(url)).readAsBytes();
  } on Object {
    return null;
  }
}

/// 생김새 모델이 없으면 받을지 묻고 받는다 → 쓸 수 있나
Future<bool> ensureVisualModel(BuildContext context) async {
  final vs = VisualSearch.instance;
  if (vs.debugEmbed != null || vs.state == VisualState.ready) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      content: Text(
        trf('생김새 모델 다운로드 ({size}, 와이파이 권장)', {
          'size': trf('약 {mb} MB', {'mb': 105}),
        }),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('취소'))),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('다운로드'))),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  showToast(context, tr('다운로드 중…'));
  await vs.install();
  return vs.state == VisualState.ready;
}

/// 찍기 → 블레이드 고르기 → 조합 화면 (래칫 · 비트 고르기로 이어짐)
Future<void> openBbxCamera(BuildContext context, {Loaders loaders = const Loaders()}) async {
  if (!await ensureVisualModel(context) || !context.mounted) return;
  final photo = await pickPhoto(context, ImageSource.camera);
  if (photo == null || !context.mounted) return;
  final data = await loaders.bbxBuilder();
  if (!context.mounted) return;
  final mold = await showGpSheet<PartMold>(
    context,
    tall: true,
    builder: (_) => BbxBladeSheet(photo: photo, catalog: data.catalog),
  );
  if (mold == null || !context.mounted) return;
  openPage(context, BbxBuilderScreen(loaders: loaders, initialParts: {mold.slot: mold.representativeId}));
}

/// 블레이드 틀 (BX · UX 블레이드 + CX 메인 블레이드) — 고를 수 있는 것만
List<PartMold> bbxBladeMolds(BbxCatalog cat) => [...cat.moldsFor(Slot.blade), ...cat.moldsFor(Slot.mainBlade)];

/// 비슷한 순서 (색 id, 점수) → 틀마다 가장 높은 점수 하나, 앞 [limit] 개
List<PartMold> bbxGroupGuesses(List<(String id, double score)> ranked, BbxCatalog cat, {int limit = 9}) {
  final out = <PartMold>[];
  for (final (id, _) in ranked) {
    final m = cat.moldOf(id);
    if (m == null || out.contains(m)) continue;
    out.add(m);
    if (out.length == limit) break;
  }
  return out;
}

/// TC-2 찍은 사진 + 블레이드 후보
class BbxBladeSheet extends StatefulWidget {
  const BbxBladeSheet({super.key, required this.photo, required this.catalog});
  final Uint8List photo;
  final BbxCatalog catalog;

  @override
  State<BbxBladeSheet> createState() => _BbxBladeSheetState();
}

class _BbxBladeSheetState extends State<BbxBladeSheet> {
  List<PartMold>? _guess;
  (int, int) _progress = (0, 0);
  String _error = '';

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final cat = widget.catalog;
      final images = <String, String>{
        for (final m in bbxBladeMolds(cat))
          for (final id in m.variantIds)
            if ((cat.variants[id]?.image ?? '').isNotEmpty) id: cat.variants[id]!.image,
      };
      final table = await ensureTagVectors(
        images,
        _imageBytes,
        file: _vectorFile,
        onProgress: (d, t) {
          if (mounted) setState(() => _progress = (d, t)); // STATE: 블레이드 그림 준비
        },
      );
      final q = await VisualSearch.instance.embed(widget.photo, crop: _middle);
      if (!mounted) return;
      setState(() => _guess = q == null ? const [] : bbxGroupGuesses(rankByVector(q, table), cat)); // STATE: 후보
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e'); // STATE: 실패
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _guess;
    final (done, total) = _progress;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Gp.radius),
                child: Image.memory(widget.photo, height: 150, fit: BoxFit.cover),
              ),
            ),
            SectionHeader(tr('블레이드'), padding: const EdgeInsets.only(top: 14, bottom: 6)),
            Expanded(
              child: _error.isNotEmpty
                  ? ErrorView(
                      message: _error,
                      onRetry: () {
                        setState(() => _error = ''); // STATE: 다시
                        _run();
                      },
                    )
                  : g == null
                  ? LoadingView(
                      label: total > 0 && done < total ? trf('그림 준비 {d}/{t}', {'d': done, 't': total}) : tr('추정 중…'),
                    )
                  : g.isEmpty
                  ? EmptyView(message: tr('찾는 부품이 없어요'), icon: Icons.search_off)
                  : GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.8,
                      children: [
                        for (final m in g)
                          InkWell(
                            key: Key('bbx-cam-${m.key}'),
                            borderRadius: BorderRadius.circular(Gp.radius),
                            onTap: () => Navigator.pop(context, m),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Gp.soft,
                                      borderRadius: BorderRadius.circular(Gp.radius),
                                    ),
                                    child: AppImage(
                                      widget.catalog.variantFor(m.key)?.image ?? '',
                                      fit: BoxFit.contain,
                                      placeholder: m.name(bbxNameLang),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  m.name(bbxNameLang),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
