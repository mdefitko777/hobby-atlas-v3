// 화면 R-L 조각: 메자스타 가게 고르기 시트 — 공식 설치 장소 368곳을 지역 → 시군구 → 가게로, 또는 지금 있는 곳에서 가까운 순으로.
// 목록에 없는 가게는 찾는 말을 그대로 쓴다.
//
// ┌──────── 디자인 가이드 대응표: R-L 가게 고르기 ─────────────────────────────────────┐
// │ 번호   │ Flutter 위젯명               │ 비즈니스 명칭(한글)                        │ 원칙(P번호) │
// │ RL-10 │ TextField + 위치 버튼          │ 이름 · 주소로 찾기 · 내 주변 (가까운 순 · 거리) │ P06 · P07   │
// │ RL-11 │ PickBoxes ×2 (네모 칸 줄)         │ 지역 17 → 그 지역의 시군구                  │ P06         │
// │ RL-12 │ ListTile                      │ 가게: 이름 · 주소 · 거리. 처음엔 최근에 간 가게  │ P01 · P06   │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../data/my_place.dart';
import '../data/mz_stores.dart';
import '../l10n/l10n.dart';
import '../logic/mz_shops.dart';
import '../theme.dart';
import '../widgets.dart';

/// 위치를 못 읽은 까닭 (토스트)
String placeProblemText(PlaceProblem p) => tr(switch (p) {
  PlaceProblem.off => '휴대폰의 위치 기능을 켜 주세요',
  PlaceProblem.denied => '위치 권한이 없어요',
  PlaceProblem.failed => '지금 위치를 찾지 못했어요',
});

/// 가게 고르기 → 이름 (취소면 null). [recent] = 최근에 간 가게
Future<String?> showShopSheet(BuildContext context, {List<String> recent = const []}) =>
    showGpSheet<String>(context, tall: true, keyboard: true, builder: (_) => _ShopSheet(recent));

class _ShopSheet extends StatefulWidget {
  const _ShopSheet(this.recent);
  final List<String> recent;

  @override
  State<_ShopSheet> createState() => _ShopSheetState();
}

class _ShopSheetState extends State<_ShopSheet> {
  final _q = TextEditingController();
  String? _area, _city;

  /// 가까운 순 (내 주변을 눌렀을 때)
  List<(MzShop, double)>? _near;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _busy = true); // STATE: 위치 찾는 중
    final (at, problem) = await findMyPlace();
    if (!mounted) return;
    setState(() {
      _busy = false; // STATE: 가까운 가게
      if (at == null) return;
      _near = mzNearest(at.lat, at.lng);
      _area = _city = null;
      _q.clear();
    });
    if (problem != null) showToast(context, placeProblemText(problem));
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final area = _area;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(tr('가게'), padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('shop-search'),
                    controller: _q,
                    decoration: InputDecoration(
                      hintText: tr('이름 · 주소'),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}), // STATE: 찾기 글자
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('shop-near'),
                  onPressed: _busy ? null : _locate,
                  icon: _busy ? MiniSpinner() : const Icon(Icons.my_location, size: Gp.iM),
                  label: Text(tr('내 주변')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (q.isEmpty) ...[
            PickBoxes(
              keyPrefix: 'shop-area',
              values: mzAreas,
              current: area,
              onPick: (v) => setState(() {
                _area = v; // STATE: 지역
                _city = null;
                _near = null;
              }),
            ),
            if (area != null && mzCities(area).length > 1)
              PickBoxes(
                keyPrefix: 'shop-city',
                values: mzCities(area),
                current: _city,
                onPick: (v) => setState(() => _city = _city == v ? null : v), // STATE: 시군구 (다시 누르면 전체)
              ),
          ],
          const SizedBox(height: 4),
          Expanded(child: _list(q)),
        ],
      ),
    );
  }

  Widget _list(String q) {
    final area = _area, near = _near;
    if (q.isNotEmpty) {
      return ListView(
        children: [
          ListTile(
            key: const Key('shop-typed'),
            leading: const Icon(Icons.edit_outlined),
            title: Text(trf('「{q}」 그대로 쓰기', {'q': q})),
            onTap: () => Navigator.pop(context, q.length > 30 ? q.substring(0, 30) : q),
          ),
          for (final s in mzFindShops(q).take(60)) _tile(s),
        ],
      );
    }
    if (area != null) {
      final cities = _city == null ? mzCities(area) : [_city!];
      return ListView(
        children: [
          for (final c in cities) ...[
            if (_city == null && cities.length > 1) SectionHeader(c, padding: _head),
            for (final s in mzShops)
              if (s.area == area && mzCityOf(s) == c) _tile(s),
          ],
        ],
      );
    }
    if (near != null) {
      return ListView(children: [for (final (s, d) in near) _tile(s, distance: d)]);
    }
    return ListView(
      children: [
        for (final r in widget.recent)
          ListTile(
            key: ValueKey('shop-recent-$r'),
            leading: const Icon(Icons.history),
            title: Text(r),
            onTap: () => Navigator.pop(context, r),
          ),
      ],
    );
  }

  static const _head = EdgeInsets.fromLTRB(Gp.gutter, 8, Gp.gutter, 0);

  Widget _tile(MzShop s, {double? distance}) => ListTile(
    key: ValueKey('shop-${s.name}'),
    dense: true,
    title: Text(
      s.name,
      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
    ),
    subtitle: Text(s.addr, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: distance == null
        ? null
        : Text(
            mzDistanceLabel(distance),
            style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.accent),
          ),
    onTap: () => Navigator.pop(context, s.name),
  );
}

/// RL-11 옆으로 미는 네모 칸 줄
class PickBoxes extends StatelessWidget {
  const PickBoxes({
    super.key,
    required this.keyPrefix,
    required this.values,
    required this.current,
    required this.onPick,
  });
  final String keyPrefix;
  final List<String> values;
  final String? current;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Gp.gutter, vertical: 3),
      children: [
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Material(
              color: v == current ? Gp.accent.withValues(alpha: 0.12) : Gp.panel,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Gp.rSmall),
                side: BorderSide(color: v == current ? Gp.accent : Gp.line),
              ),
              child: InkWell(
                key: ValueKey('$keyPrefix-$v'),
                borderRadius: BorderRadius.circular(Gp.rSmall),
                onTap: () => onPick(v),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: Text(
                      v,
                      style: TextStyle(
                        fontSize: Gp.t14,
                        fontWeight: v == current ? FontWeight.w700 : FontWeight.w400,
                        color: v == current ? Gp.accent : Gp.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
