// 화면 E-7b: 상품 고르기 시트 — 모르는 바코드에 붙일 상품을 이름으로 찾는다
// 글자를 넣기 전에는 내 좋아요 · 예약 · 구매함 가운데 바코드가 없는 상품 (막 산 상품은 대개 여기에 있다).
import 'package:flutter/material.dart';

import '../api.dart';
import '../channels.dart';
import '../data/catalog.dart';
import '../l10n/l10n.dart';
import '../logic/data_labels.dart';
import '../logic/kit_rules.dart';
import '../marks.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

Future<Kit?> pickKit(BuildContext context, {required String title, Loaders loaders = const Loaders()}) =>
    showGpSheet<Kit>(
      context,
      heightFactor: 0.8,
      keyboard: true,
      builder: (_) => _KitPicker(title: title, loaders: loaders, marks: Marks.read(context)),
    );

class _KitPicker extends StatefulWidget {
  const _KitPicker({required this.title, required this.loaders, required this.marks});
  final String title;
  final Loaders loaders;
  final Marks marks;

  @override
  State<_KitPicker> createState() => _KitPickerState();
}

class _KitPickerState extends State<_KitPicker> {
  late Future<List<Kit>> _kits = _load();
  final _text = TextEditingController();
  String _query = '';

  Future<List<Kit>> _load() => widget.loaders.kits([for (final c in allChannels) c.id]);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool _mine(Kit k) => k.jan.isEmpty && (widget.marks.liked(k) || widget.marks.owned(k));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(widget.title, padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 10)),
      Padding(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8),
        child: GpSearchBar(
          controller: _text,
          hint: tr('이름으로 찾기'),
          onChanged: (q) => setState(() => _query = q.trim()), // STATE: 찾기 글자 → 목록
        ),
      ),
      Expanded(
        child: FutureBuilder<List<Kit>>(
          future: _kits,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const LoadingView();
            if (snap.hasError) {
              return ErrorView(message: '${snap.error}', onRetry: () => setState(() => _kits = _load()));
            }
            final hits = [
              for (final k in snap.data!)
                if (_query.isEmpty ? _mine(k) : kitMatches(k, _query)) k,
            ].take(60).toList();
            if (hits.isEmpty && _query.isNotEmpty) {
              return EmptyView(icon: Icons.search_off, message: trf('「{q}」에 맞는 상품이 없어요', {'q': _query}));
            }
            return ListView(
              children: [
                for (final k in hits)
                  ThumbRow(
                    key: ValueKey('pick-${k.id}'),
                    image: k.image,
                    title: k.name,
                    titleLines: 2,
                    subtitle: joinDot([tr(channelOf(k.franchiseId).label), dataLabel(k.line), dateDot(k.date)]),
                    onTap: () => Navigator.pop(context, Catalog.instance.byId[k.id] ?? k),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
