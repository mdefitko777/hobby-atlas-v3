// 화면 K-6: 서버에 있는 기록 — 설정 › json-server › 서버에 있는 기록 (쌓기)
//
// ┌──────── 디자인 가이드 대응표: K-6 서버에 있는 기록 ──────────────────────────────────┐
// │ 번호   │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ K-6a │ FutureBuilder → LoadingView        │ 서버에서 받는 중 (GET /purchases)           │ P01 │
// │ K-6b │ FutureBuilder → ErrorView + 다시 시도 │ 서버에 닿지 않아요 · 서버가 n으로 답했어요       │ P09 │
// │ K-6c │ FutureBuilder → EmptyView           │ 서버에 아직 기록이 없어요                    │ P09 │
// │ K-6d │ RefreshIndicator · ThumbRow 목록      │ 서버의 구매함 한 줄씩: 사진 · 이름 · 산 날 · 보관 장소 · 구매가 │ P01 · P06 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 서버가 가진 것을 그대로 보여 준다 (기기 기록과 맞추기는 설정의 「지금 맞추기」). 상품 이름 · 사진은 kitId 로
// Gunpula 카탈로그에서 찾는다 — 서버에는 kitId 와 내가 적은 값만 있다.

import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../data/purchase_repository.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'd_kit_detail_screen.dart';

void openServerRecords(BuildContext context, Future<List<PurchaseRecord>> Function() load) =>
    openPage(context, ServerRecordsScreen(load: load));

/// 받은 목록이 화면 밖(FutureBuilder 의 Future)에 있어서 Stateful — 다시 시도하면 새 Future 로 바꾼다
class ServerRecordsScreen extends StatefulWidget {
  const ServerRecordsScreen({super.key, required this.load});

  /// GET /purchases (앱에서는 PurchaseServerSync.repository().fetchAll, 테스트는 가짜)
  final Future<List<PurchaseRecord>> Function() load;

  @override
  State<ServerRecordsScreen> createState() => _ServerRecordsScreenState();
}

class _ServerRecordsScreenState extends State<ServerRecordsScreen> {
  late Future<List<PurchaseRecord>> _future = widget.load();

  Future<void> _reload() {
    final next = widget.load();
    setState(() {
      _future = next; // STATE: 다시 받기 → FutureBuilder 가 로딩부터
    });
    return next.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('서버에 있는 기록'))),
      body: FutureBuilder<List<PurchaseRecord>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return LoadingView(key: const Key('server-loading'), label: tr('서버에서 받는 중…')); // K-6a
          }
          if (snap.hasError) {
            final e = snap.error;
            return ErrorView(
              key: const Key('server-error'), // K-6b
              title: e is PurchaseServerException ? trf('서버가 {code}로 답했어요', {'code': e.statusCode}) : tr('서버에 닿지 않아요'),
              onRetry: _reload,
            );
          }
          final rows = [...?snap.data]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          if (rows.isEmpty) {
            return EmptyView(
              key: const Key('server-empty'), // K-6c
              icon: Icons.dns_outlined,
              message: tr('서버에 아직 기록이 없어요'),
              action: TextButton(onPressed: _reload, child: Text(tr('다시 받기'))),
            );
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              key: const Key('server-list'), // K-6d
              padding: EdgeInsets.only(top: 6, bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [for (final r in rows) _row(context, r)],
            ),
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, PurchaseRecord r) {
    final k = Catalog.instance.byId[r.kitId];
    return ThumbRow(
      key: ValueKey('server-${r.kitId}'),
      image: k?.image ?? '',
      title: k?.name ?? r.kitId,
      titleLines: 2,
      size: 60,
      subtitle: joinDot([
        if (r.boughtAt case final d?) dateDot(d),
        if (r.quantity > 1) '×${r.quantity}',
        ?r.storage,
      ]),
      trailing: r.purchasePrice == null
          ? null
          : Text(
              won(r.purchasePrice!),
              style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600),
            ),
      onTap: k == null ? () {} : () => openKitDetail(context, k),
    );
  }
}
