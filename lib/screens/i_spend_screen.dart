// 화면 I-S: 월별 지출 — 달마다 구매함에 쓴 돈 막대 + 고른 달에 산 상품
// 달은 구매일(상세 › 내 기록)로, 돈은 적은 구매가 × 수량. 구매가를 안 적은 상품은 정가 어림값(≈)으로 들어간다
// (내 정보의 총 지출과 같은 셈 — lib/logic/spend.dart).
//
// ┌──────── 디자인 가이드 대응표: I-S 월별 지출 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명           │ 비즈니스 명칭(한글)                        │ 원칙(P번호) │
// │ IS-1 │ 큰 숫자                  │ 고른 달 · 그 달 지출                        │ P01 · P08   │
// │ IS-2 │ _MonthBars              │ 달마다 막대 (민트 = 구매함 색), 누르면 그 달     │ P06 · P07   │
// │ IS-3 │ ThumbRow 목록            │ 그 달에 산 상품 (최근 산 순) → D 상품 상세     │ P06 · P07   │
// │ IS-4 │ EmptyView · LoadingView │ 구매함이 빔 · 불러오는 중                    │ P01 · P09   │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 내 정보 「구매 금액」 · My Page 돈 숫자 → 쌓기(openPage). 상품 → D 상품 상세(쌓기).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../clock.dart';
import '../data/catalog.dart';
import '../data/user_store.dart';
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/spend.dart';
import '../marks.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'd_kit_detail_screen.dart';

void openSpend(BuildContext context, {Loaders loaders = const Loaders()}) =>
    openPage(context, SpendScreen(loaders: loaders));

class SpendScreen extends StatefulWidget {
  const SpendScreen({super.key, this.loaders = const Loaders()});
  final Loaders loaders;

  @override
  State<SpendScreen> createState() => _SpendScreenState();
}

class _SpendScreenState extends State<SpendScreen> {
  late String _month = monthKey(appNow());
  Future<List<Kit>>? _kits;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final ids = store.idsWith(const {CollectStatus.owned});
    final spent = store.spendMonthly;
    final months = spendMonths(spent.keys, appNow());
    final bought = [
      for (final id in ids)
        if (store.boughtDay(id).startsWith(_month)) id,
    ]..sort((a, b) => store.boughtOrder(b).compareTo(store.boughtOrder(a)));
    return Scaffold(
      appBar: AppBar(title: Text(tr('월별 지출'))),
      body: ids.isEmpty
          ? EmptyView(icon: Icons.bookmark_added_outlined, message: tr('아직 구매함에 넣은 상품이 없어요')) // IS-4
          : ListView(
              padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Padding(
                  // IS-1
                  padding: const EdgeInsets.fromLTRB(Gp.gutter, 10, Gp.gutter, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateDot(_month),
                        style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
                      ),
                      Text(
                        won(spent[_month] ?? 0),
                        key: const ValueKey('spend-month'),
                        style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w700),
                      ),
                      // 그 달에 산 상품 수 (공통화면3_c.png)
                      Text(
                        trf('{n}개', {'n': bought.length}),
                        key: const ValueKey('spend-count'),
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                    ],
                  ),
                ),
                _MonthBars(
                  // IS-2
                  months: months,
                  spent: spent,
                  current: _month,
                  onTap: (m) => setState(() => _month = m), // STATE: 막대 → 위 숫자 · 아래 목록
                ),
                if (bought.isNotEmpty)
                  SectionHeader(
                    trf('{m}월 구매 상품', {'m': int.parse(_month.substring(5, 7))}),
                    padding: const EdgeInsets.fromLTRB(Gp.gutter, 18, Gp.gutter, 6),
                  )
                else
                  const SizedBox(height: 10),
                FutureBuilder<List<Kit>>(
                  // IS-3
                  future: _kits ??= widget.loaders.kitsByIds(ids.toList()),
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const SizedBox(height: 160, child: LoadingView());
                    }
                    final byId = {for (final k in snap.data ?? const <Kit>[]) k.id: k};
                    final rows = [for (final id in bought) ?byId[id]];
                    return Column(
                      children: [
                        for (final k in rows)
                          ThumbRow(
                            id: k.id,
                            image: k.image,
                            title: k.name,
                            titleLines: 2,
                            size: 60,
                            subtitle: joinDot([
                              dateDot(store.boughtDay(k.id)),
                              if (store.quantityOf(k.id) > 1) '×${store.quantityOf(k.id)}',
                            ]),
                            onTap: () => openKitDetail(context, k, loaders: widget.loaders, list: rows),
                            trailing: _money(store, k),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _money(UserStore store, Kit k) {
    final paid = Catalog.instance.paidOf(k);
    if (paid.krw == null) return const SizedBox.shrink();
    final sum = won(paid.krw! * store.quantityOf(k.id));
    return Text(
      paid.estimate ? '≈ $sum' : sum, // ≈ = 구매가를 안 적어 정가로 어림한 값
      style: TextStyle(
        fontSize: Gp.t14,
        fontWeight: paid.estimate ? FontWeight.w400 : FontWeight.w600,
        color: paid.estimate ? Gp.faint : Gp.ink,
      ),
    );
  }
}

/// IS-2 달마다 막대 — 이번 달이 오른쪽 끝, 넘치면 최근 달부터 보인다. 고른 달만 진하게
class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.months, required this.spent, required this.current, required this.onTap});

  /// 'YYYY-MM' 오래된 달부터
  final List<String> months;
  final Map<String, int> spent;
  final String current;
  final ValueChanged<String> onTap;

  static const _h = 120.0;

  @override
  Widget build(BuildContext context) {
    final top = months.fold(1, (a, m) => math.max(a, spent[m] ?? 0));
    final labels = MediaQuery.textScalerOf(context).scale(Gp.t11) * 2.9 + 10; // 달 + 해 두 줄
    return SizedBox(
      height: _h + labels,
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxWidth - Gp.gutter * 2;
          final w = math.max(44.0, math.min(72.0, room / months.length));
          return ListView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            children: [for (final m in months.reversed) _bar(m, w, (spent[m] ?? 0) / top)],
          );
        },
      ),
    );
  }

  Widget _bar(String m, double w, double ratio) {
    final on = m == current;
    final text = TextStyle(
      fontSize: Gp.t11,
      height: 1.3,
      color: on ? Gp.ink : Gp.muted,
      fontWeight: on ? FontWeight.w700 : FontWeight.w400,
    );
    final year = m.endsWith('-01') || m == months.first;
    return Semantics(
      button: true,
      selected: on,
      label: '${dateDot(m)} ${won(spent[m] ?? 0)}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('spend-$m'),
        onTap: () => onTap(m),
        child: SizedBox(
          width: w,
          child: Column(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: 26,
                    height: ratio == 0 ? 2 : math.max(4, _h * ratio),
                    decoration: BoxDecoration(
                      color: ratio == 0 ? Gp.line : Gp.own.withValues(alpha: on ? 1 : 0.38),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(trf('{n}월', {'n': int.parse(m.substring(5))}), style: text),
              Text(year ? m.substring(0, 4) : '', style: text),
            ],
          ),
        ),
      ),
    );
  }
}
