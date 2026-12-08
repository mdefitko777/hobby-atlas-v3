// 화면 D-5c: 내 기록 — 구매함 상품의 구매가 · 구매일 · 보관 장소 · 메모 (상세의 한 칸 + 적는 시트)
// 구매가 · 보관 장소 · 메모는 옛 앱과 같은 공유 칸(purchase_price · storage · note), 구매일은 local_state 'bought_at'.
//
// ┌──────── 디자인 가이드 대응표: D-5c 내 기록 ───────────────────────────────────────┐
// │ 번호   │ Flutter 위젯명              │ 비즈니스 명칭(한글)                          │ 원칙(P번호) │
// │ D-5c1 │ MyRecordRow                │ 적은 것만: 구매가 · 구매일 / 보관 장소 / 메모 → 누르면 시트 │ P01 · P08 │
// │ D-5c2 │ showMyRecordSheet (Form)   │ 네 칸을 한 번에 적기 · 저장 · 토스트로 되돌리기    │ P03 · P05 │
// │ D-5c3 │ 보관 장소 칸 오른쪽 ▾ 목록     │ 전에 적은 장소에서 고르기 (같은 말을 다시 치지 않게) │ P06 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';

import '../clock.dart';
import '../data/catalog.dart';
import '../data/user_store.dart';
import '../l10n/l10n.dart';
import '../logic/form_rules.dart';
import '../logic/kit_rules.dart' show kitPrice;
import '../marks.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

typedef MyRecord = ({int? price, String day, String storage, String note});

/// 이 상품에 적어 둔 것 (안 적은 칸은 null · 빈 글자)
MyRecord myRecordOf(UserStore store, Kit k) {
  final e = store.entry(k.id);
  String text(String key) => switch (e?[key]) {
    final String v => v,
    _ => '',
  };
  return (
    price: switch (e?['purchase_price']) {
      final num v => v.toInt(),
      _ => k.purchaseKrw,
    },
    day: store.boughtDay(k.id),
    storage: text('storage'),
    note: text('note'),
  );
}

/// 구매일 말고 적은 것이 있나 (구매일은 늘 있어서, 이것만으로 칸을 띄우지 않는다)
bool hasMyRecord(MyRecord r) => r.price != null || r.storage.isNotEmpty || r.note.isNotEmpty;

/// D-5c1 — 첫 줄 구매가 · 구매일, 적었으면 보관 장소 · 메모 줄
class MyRecordRow extends StatelessWidget {
  const MyRecordRow({super.key, required this.record, required this.onTap});
  final MyRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, Widget child, {Widget? end}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: Gp.iS, color: Gp.own),
        ),
        const SizedBox(width: 8),
        Expanded(child: child),
        ?end,
      ],
    );
    final plain = TextStyle(fontSize: Gp.t14, color: Gp.ink);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Gp.radius),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: Gp.line),
        ),
        child: Column(
          children: [
            line(
              paidIcon,
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (record.price case final v?)
                    Text(
                      won(v),
                      style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: Gp.ink),
                    ),
                  if (record.day.isNotEmpty)
                    Text(
                      trf('{date} 구매', {'date': dateDot(record.day)}),
                      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                    ),
                ],
              ),
              end: Text(
                tr('수정'),
                style: TextStyle(fontSize: Gp.t12, color: Gp.accent, fontWeight: FontWeight.w600),
              ),
            ),
            if (record.storage.isNotEmpty) ...[
              const SizedBox(height: 7),
              line(storageIcon, Text(record.storage, style: plain)),
            ],
            if (record.note.isNotEmpty) ...[const SizedBox(height: 7), line(noteIcon, Text(record.note, style: plain))],
          ],
        ),
      ),
    );
  }
}

/// D-5c2 적는 시트
Future<void> showMyRecordSheet(BuildContext context, Kit kit) => showGpSheet<void>(
  context,
  keyboard: true,
  builder: (_) => _MyRecordSheet(kit: kit, host: context),
);

/// 글자 칸은 이 State 가 가진다 (시트가 닫히는 동안에도 살아 있게)
class _MyRecordSheet extends StatefulWidget {
  const _MyRecordSheet({required this.kit, required this.host});
  final Kit kit;

  /// 토스트를 띄울 화면 (시트는 닫힌 뒤)
  final BuildContext host;

  @override
  State<_MyRecordSheet> createState() => _MyRecordSheetState();
}

class _MyRecordSheetState extends State<_MyRecordSheet> {
  // 내 기록은 위 MarksHost 의 한 벌 (앱에서는 UserStore.instance 와 같다)
  late final UserStore _store = Marks.maybeRead(widget.host)?.store ?? UserStore.instance;
  late final MyRecord _old = myRecordOf(_store, widget.kit);
  late final _price = TextEditingController(text: _old.price?.toString() ?? '');
  late final _storage = TextEditingController(text: _old.storage);
  late final _note = TextEditingController(text: _old.note);
  late String _day = _old.day;
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    for (final c in [_price, _storage, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(appNow());
    final now = DateTime.tryParse(_day);
    final d = await showDatePicker(
      context: context,
      initialDate: now == null || now.isAfter(today) ? today : now,
      firstDate: DateTime(1990),
      lastDate: today,
    );
    if (d != null && mounted) setState(() => _day = dayKey(d)); // STATE: 구매일 (시트 안)
  }

  void _save() {
    if (!_form.currentState!.validate()) return; // 틀린 칸 아래에 까닭이 뜨고 시트는 그대로
    final id = widget.kit.id;
    final next = (
      price: parsePurchasePrice(_price.text),
      day: _day,
      storage: _storage.text.trim(),
      note: _note.text.trim(),
    );
    Navigator.pop(context);
    if (next == _old) return;
    final (store, old) = (_store, _old);
    store.setRecord(id, price: next.price, day: next.day, storage: next.storage, note: next.note); // STATE: 내 기록
    if (!widget.host.mounted) return;
    showToast(
      widget.host,
      tr('내 기록을 저장했어요'),
      onUndo: () => store.setRecord(id, price: old.price, day: old.day, storage: old.storage, note: old.note),
    );
  }

  @override
  Widget build(BuildContext context) {
    final places = _store.storagePlaces;
    InputDecoration deco(IconData icon, String hint, {String? suffix, Widget? end}) => InputDecoration(
      prefixIcon: Icon(icon, size: Gp.iM, color: Gp.muted),
      hintText: hint,
      suffixText: suffix,
      suffixIcon: end,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(tr('내 기록'), subtitle: widget.kit.name, padding: const EdgeInsets.fromLTRB(0, 0, 0, 12)),
            TextFormField(
              key: const Key('paid-field'),
              controller: _price,
              keyboardType: TextInputType.number,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) => switch (purchasePriceProblem(v ?? '')) {
                null => null,
                PriceProblem.notNumber => tr('숫자만 적어 주세요'),
                PriceProblem.negative => tr('0원보다 작을 수 없어요'),
                PriceProblem.tooBig => tr('1,000만 원까지 적을 수 있어요'),
              },
              // 안 적은 동안 지출 합계에 들어가는 어림값 (정가 × 환율) — 상세 줄에서 빼고 여기에만
              decoration: deco(paidIcon, switch (Catalog.instance.listPriceKrw(widget.kit.id)) {
                final int w => trf('구매가 (정가로 ≈ {price})', {'price': won(w)}),
                _ => tr('구매가'),
              }, suffix: tr('원')),
            ),
            const SizedBox(height: 6),
            Text(
              trf('정가 {price}', {'price': kitPrice(widget.kit)}),
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
            const SizedBox(height: 8),
            InkWell(
              key: const Key('record-day'),
              onTap: _pickDay,
              borderRadius: BorderRadius.circular(Gp.radius),
              child: InputDecorator(
                decoration: deco(
                  Icons.event_outlined,
                  '',
                  end: Icon(Icons.expand_more, size: Gp.iM, color: Gp.muted),
                ),
                child: Text(
                  _day.isEmpty ? tr('구매일') : trf('{date} 구매', {'date': dateDot(_day)}),
                  style: const TextStyle(fontSize: Gp.t16),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('record-storage'),
              controller: _storage,
              textInputAction: TextInputAction.next,
              decoration: deco(
                storageIcon,
                tr('보관 장소'),
                // D-5c3 전에 적은 장소
                end: places.isEmpty
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: tr('전에 적은 장소'),
                        icon: Icon(Icons.expand_more, size: Gp.iM, color: Gp.muted),
                        onSelected: (v) => _storage.text = v,
                        itemBuilder: (_) => [for (final p in places) PopupMenuItem(value: p, child: Text(p))],
                      ),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('record-note'),
              controller: _note,
              minLines: 1,
              maxLines: 4,
              maxLength: 300,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              decoration: deco(noteIcon, tr('메모')),
            ),
            const SizedBox(height: 14),
            GradientButton(key: const Key('paid-save'), label: tr('저장'), onPressed: _save),
            // 수업용: 설정에서 켰을 때만 (lib/widgets/dark_pattern_demo.dart). 값은 저장하지 않는다
            ValueListenableBuilder(
              valueListenable: darkPatternDemoOn,
              builder: (_, on, _) => on ? const DarkPatternDemo() : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
