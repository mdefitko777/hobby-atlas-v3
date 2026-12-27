// 탄 — 한 번에 같이 나오는 상품 묶음 (MS 앙상블 · 가샤폰 전사 f · 레고 미니피규어 시리즈).
// 상품은 한 개씩 그대로 찾히고, 분류 화면 · 검색 결과 위에서는 탄 하나 = 칸 하나(공식 라인업 그림)로 모인다.
// 키 = '<라인>:<탄>' (Gunpula subline 에서 — lib/data/gunpula.dart 가 Kit.wave 로 넣는다).

/// 분류 화면 위 줄 — 정규 탄 · EX(한 개씩 나온 것) · 한정(이벤트 · 콜라보 · 프리미엄 반다이)
enum WaveTab { regular, ex, limited }

const _mse = 'MOBILE SUIT ENSEMBLE ';
const _gsf = '機動戦士ガンダム ガシャポン戦士f ';

/// Gunpula 등급 코드 · subline → 탄 키 ('' = 탄이 없는 상품)
String waveKeyOf(String code, String subline) {
  final s = subline.trim();
  switch (code) {
    case 'MSE':
      return s.startsWith(_mse) ? 'mse:${s.substring(_mse.length).trim()}' : '';
    case 'GSF':
      return s.startsWith(_gsf) ? 'gsf:${s.substring(_gsf.length).trim()}' : '';
    case 'LEGO_MINIFIG':
      return s.isEmpty ? '' : 'lego:$s';
  }
  return '';
}

String _line(String key) => key.split(':').first;
String _part(String key) => key.substring(key.indexOf(':') + 1);

final _num = RegExp(r'^\d+(\.\d+)?$');
final _ex = RegExp(r'^EX', caseSensitive: false);

/// MS 앙상블 한정 중 공식 사이트에 탄 페이지(라인업 그림)가 있는 것 → 그 폴더 이름
const _mseSpecial = {'le': 'le', 'fukuoka': 'fukuoka', 'HATSUNEMIKU': 'HATSUNEMIKU', 'mecha': 'mecha'};

/// 탄 키 → 위 줄 칸 (레고는 모두 정규)
WaveTab waveTab(String key) {
  final p = _part(key);
  if (_line(key) == 'lego' || _num.hasMatch(p)) return WaveTab.regular;
  if (_ex.hasMatch(p)) return WaveTab.ex;
  return WaveTab.limited;
}

/// 탄 칸으로 모을지 — 정규 탄 · 레고 시리즈는 늘, 한정은 상품이 둘 이상일 때. EX 는 한 개씩 나와 모으지 않는다
bool waveGroups(String key, int count) => switch (waveTab(key)) {
  WaveTab.regular => true,
  WaveTab.limited => count >= 2,
  WaveTab.ex => false,
};

/// 정렬 — 새 탄이 앞 (숫자 탄은 큰 번호부터, 나머지는 이름 거꾸로)
int compareWaves(String a, String b) {
  final pa = _part(a), pb = _part(b);
  final na = double.tryParse(RegExp(r'\d+(\.\d+)?').firstMatch(pa)?.group(0) ?? '');
  final nb = double.tryParse(RegExp(r'\d+(\.\d+)?').firstMatch(pb)?.group(0) ?? '');
  if (na != null && nb != null && na != nb) return nb.compareTo(na);
  if ((na == null) != (nb == null)) return na == null ? 1 : -1;
  return pb.compareTo(pa);
}

/// 탄 이름 (한국어 원문 — 화면에서 trf 로 바꾼다): 정규 = {n}탄, 그 밖 = 공식 이름
({String text, String number}) waveName(String key) {
  final p = _part(key);
  if (_line(key) == 'lego') {
    final m = RegExp(r'^Series (\d+) Minifigures$').firstMatch(p);
    return m != null ? (text: '', number: m.group(1)!) : (text: p, number: '');
  }
  if (_num.hasMatch(p)) {
    return (text: '', number: p.length > 1 && p.startsWith('0') && !p.contains('.') ? p.substring(1) : p);
  }
  return (
    text: switch (p) {
      'le' => 'Limited Edition',
      'fukuoka' => 'Ver. FUKUOKA',
      'HATSUNEMIKU' => '하쓰네 미쿠 color Ver.',
      'mecha' => '건담 메카',
      _ => p.replaceAll(RegExp(r'^～|～$'), ''),
    },
    number: '',
  );
}

/// 공식 라인업 그림 (탄 전체가 한 장에 든 것) — 없으면 '' (화면은 그 탄의 상품 사진으로)
String waveImage(String key) {
  final p = _part(key);
  switch (_line(key)) {
    case 'mse':
      if (_num.hasMatch(p)) return 'https://gashapon.jp/ensemble/images/items/gasha$p/item_slide_img_dp.png';
      if (_mseSpecial[p] case final d?) return 'https://gashapon.jp/ensemble/images/items/$d/item_slide_img_dp.png';
      return '';
    case 'gsf':
      return _num.hasMatch(p) ? 'https://gashapon.jp/forte/images/items/$p/img_dp.png' : '';
  }
  return '';
}

/// 상품들 → 탄 키별 묶음 (키 없는 상품은 빠진다). 순서 = 새 탄부터 — [dateOf] 가 있으면 탄의 가장 늦은 발매일, 같으면 번호
Map<String, List<T>> groupWaves<T>(Iterable<T> items, String Function(T) keyOf, {String Function(T)? dateOf}) {
  final out = <String, List<T>>{};
  final last = <String, String>{};
  for (final it in items) {
    final k = keyOf(it);
    if (k.isEmpty) continue;
    (out[k] ??= []).add(it);
    final d = dateOf?.call(it) ?? '';
    if (d.compareTo(last[k] ?? '') > 0) last[k] = d;
  }
  final keys = out.keys.toList()
    ..sort((a, b) {
      final c = (last[b] ?? '').compareTo(last[a] ?? '');
      return c != 0 ? c : compareWaves(a, b);
    });
  return {for (final k in keys) k: out[k]!};
}

/// 분류 화면을 탄으로 보여 줄지 — 상품 절반 이상이 탄이 있고 탄이 둘 이상
bool hasWaves<T>(List<T> items, String Function(T) keyOf) {
  if (items.isEmpty) return false;
  final keys = <String>{};
  var n = 0;
  for (final it in items) {
    final k = keyOf(it);
    if (k.isEmpty) continue;
    n++;
    keys.add(k);
  }
  return keys.length >= 2 && n * 2 >= items.length;
}
