// 상품 규칙 — 글자 찾기 · 바코드 · 작품 묶음 · 워터마크 글자 (순수 Dart)
import '../clock.dart';
import '../format.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import 'category_browse.dart' show noWorkChannels;

/// 검색어가 이름 · 일본어 이름 · 작품 · 라인 · 종류에 들어 있는지 (검색 탭 · 홈 전체 목록 공통)
bool kitMatches(Kit k, String query) {
  // 전각으로 친 검색어(ＨＧ · ０088)도 반각으로 — blob 은 미리 반각 (lib/data/gunpula.dart)
  final q = halfWidth(query).trim().toLowerCase();
  if (q.isEmpty) return true;
  // 실제 데이터: 미리 만든 소문자 한 줄에서 (8,800개를 글자마다 다시 소문자로 바꾸지 않게)
  if (k.blob.isNotEmpty) return q.split(RegExp(r'\s+')).every(k.blob.contains);
  // keywords: 한글 줄임말(수성 · 철혈 …) · 다른 표기로도 찾히게
  return [k.name, k.nameJa, k.series, k.line, k.type, ...k.keywords].any((f) => halfWidth(f).toLowerCase().contains(q));
}

/// 관련순 점수 — 이름이 검색어와 같으면 가장 높고, 이름 앞 · 이름 안 · 다른 이름 · 그 밖(작품 · 라인) 순.
/// 프라모델 · 피규어는 조금 올리고 굿즈(티셔츠 · 침낭 …)는 조금 내린다 (「에어리얼」에 옷이 먼저 나오던 것, 2026-12-25)
int kitRelevance(Kit k, String query) {
  final q = halfWidth(query).trim().toLowerCase();
  if (q.isEmpty) return 0;
  String n(String s) => halfWidth(s).toLowerCase();
  final name = n(k.name);
  final words = q.split(RegExp(r'\s+'));
  var score = name == q
      ? 100
      : name.startsWith(q)
      ? 80
      : name.contains(q)
      ? 60
      : words.every(name.contains)
      ? 50
      : n(k.nameJa).contains(q) || k.keywords.any((w) => n(w).contains(q))
      ? 40
      : 20;
  score += switch (k.type) {
    '프라모델' || '세트' || '피규어' || '액션' => 8,
    '굿즈' => -8,
    _ => 0,
  };
  return score;
}

/// 결과가 0개일 때 「혹시 ○○?」 — 어느 상품에도 없는 낱말을 상품 낱말 중 글자 한두 개만 다른 것으로 바꾼 검색어.
/// 바꾼 검색어로도 찾히는 상품이 없으면 null (「에어리엘」 → 「에어리얼」, 2026-12-25)
String? didYouMean(Iterable<Kit> kits, String query) {
  final q = halfWidth(query).trim().toLowerCase();
  if (q.isEmpty) return null;
  final words = q.split(RegExp(r'\s+'));
  final blobs = [
    for (final k in kits)
      if (k.blob.isNotEmpty) k.blob,
  ];
  if (blobs.isEmpty) return null;
  // 상품 낱말과 그 낱말이 든 상품 수 (자주 나오는 낱말을 먼저)
  final vocab = <String, int>{};
  for (final b in blobs) {
    for (final w in b.split(RegExp(r'[\s/·・,()（）\[\]「」【】]+'))) {
      if (w.length >= 2) vocab[w] = (vocab[w] ?? 0) + 1;
    }
  }
  var changed = false;
  final fixed = <String>[];
  for (final w in words) {
    if (blobs.any((b) => b.contains(w))) {
      fixed.add(w);
      continue;
    }
    final maxD = w.length <= 2 ? 0 : (w.length <= 4 ? 1 : 2); // 두 글자는 고치지 않는다 (자쿠 → 자크 같은 엉뚱한 것)
    if (maxD == 0) return null;
    String? best;
    var bestD = maxD + 1, bestN = 0;
    for (final e in vocab.entries) {
      if ((e.key.length - w.length).abs() > maxD) continue;
      final d = _editDistance(w, e.key, maxD);
      if (d > maxD) continue;
      if (d < bestD || (d == bestD && e.value > bestN)) {
        best = e.key;
        bestD = d;
        bestN = e.value;
      }
    }
    if (best == null) return null;
    fixed.add(best);
    changed = true;
  }
  if (!changed) return null;
  final out = fixed.join(' ');
  return blobs.any((b) => fixed.every(b.contains)) ? out : null;
}

/// 글자 바꾸기 · 넣기 · 빼기 수 (limit 를 넘으면 limit + 1)
int _editDistance(String a, String b, int limit) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final v = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      cur[j] = v;
      if (v < rowMin) rowMin = v;
    }
    if (rowMin > limit) return limit + 1;
    prev = cur;
  }
  return prev[b.length];
}

// ── 한국 · 일본 정가 (같은 바코드 짝) ─────────────────────────────────────────

/// 둘러보는 목록에서 빠지는 쪽 — 한국 짝이 있는 일본 상품 · 두 나라 상품 (lib/data/gunpula.dart pairTwins)
bool isJpTwin(Kit k) => k.twinId.isNotEmpty && k.region != 'kr';

/// 한국에서 파는 상품 (한국 출처 · 둘 다 · 짝이 있는 것)
bool soldInKorea(Kit k) => k.region == 'kr' || k.region == 'both' || k.twinId.isNotEmpty;

/// 일본에서 파는 상품
bool soldInJapan(Kit k) => k.region == 'jp' || k.region == 'both' || k.twinId.isNotEmpty;

/// 정가 조각 — 그 상품 나라의 돈이 앞 (일본 상품은 ¥ 먼저, 나머지는 ₩ 먼저). 정가가 없으면 빈 목록
List<String> kitPriceParts(Kit k) {
  final krw = k.priceKrw == null ? null : wonSign(k.priceKrw);
  final jpy = k.priceJpy == null ? null : yen(k.priceJpy);
  return k.region == 'jp' ? [?jpy, ?krw] : [?krw, ?jpy];
}

/// 상품 칸 아래 한 줄 「가격 · 발매월」 (2026-12-28 대개편 §9 — 모든 상품 칸 같게). 정가가 없으면 「가격 미정」,
/// 정가가 둘이면 그 나라 돈 하나만 (둘째는 [ProductTile.note] 가 따로)
String kitCellLine(Kit k) =>
    joinDot([kitPriceParts(k).firstOrNull ?? tr('가격 미정'), k.date.length >= 7 ? dateDot(k.date.substring(0, 7)) : '']);

/// 상품 [k] 의 그 나라 가게 페이지 ([kr] = 한국). 두 나라 출처 상품(both — 일본 상품에 BNKR · 아카데미 가격)은 공식 주소
/// (첫 출처)가 일본 페이지라 상세의 「한국 정가 ↗」 가 일본 가게를 열고 일본 줄에는 ↗ 가 없었다 → 주소가 .kr 인 것이 한국
String shopUrl(Kit k, {required bool kr}) {
  if (k.region != 'both') return k.officialUrl;
  for (final u in k.sourceUrls) {
    if ((Uri.tryParse(u)?.host ?? '').endsWith('.kr') == kr) return u;
  }
  return k.officialUrl;
}

/// 정가 한 줄: "₩19,000 · ¥1,650" · "¥1,540" · '가격 미정' (목록 · 상세 · 컬렉션 공통, 환산값 없음)
String kitPrice(Kit k) => prices(krw: k.priceKrw, jpy: k.priceJpy, jpyFirst: k.region == 'jp');

/// 한 목록에 짝이 둘 다 들었으면 일본 쪽을 뺀다 (도감 묶음 · 받은 id 목록은 둘 다 가질 수 있다)
List<Kit> mergeTwins(List<Kit> kits) {
  final ids = {for (final k in kits) k.id};
  return [
    for (final k in kits)
      if (!(isJpTwin(k) && ids.contains(k.twinId))) k,
  ];
}

/// 정가 합계 — 상품마다 제 나라 돈 하나로만 센다 (한국 정가가 있으면 원, 없으면 엔). 서로 환산하지 않는다
({int krw, int jpy}) priceTotals(Iterable<Kit> kits, int Function(Kit) qty) {
  var krw = 0;
  var jpy = 0;
  for (final k in kits) {
    if (k.priceKrw case final w?) {
      krw += w * qty(k);
    } else if (k.priceJpy case final p?) {
      jpy += p * qty(k);
    }
  }
  return (krw: krw, jpy: jpy);
}

/// 바코드 읽은 값 → 숫자 13자리 비교용 (UPC-A 12자리는 앞에 0, EAN-8 은 그대로). 숫자가 아니면 빈 글자
String normalizeBarcode(String raw) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 12) return '0$d';
  return d.length == 8 || d.length == 13 ? d : '';
}

/// 이 바코드의 상품 (Kit.jan, 없으면 이름 · 키워드 한 줄에 그 숫자가 있는 것)
List<Kit> kitsWithBarcode(Iterable<Kit> kits, String raw) {
  final code = normalizeBarcode(raw);
  if (code.isEmpty) return const [];
  final exact = [
    for (final k in kits)
      if (k.jan == code) k,
  ];
  if (exact.isNotEmpty) return exact;
  return [
    for (final k in kits)
      if (k.blob.contains(code) || k.keywords.contains(code)) k,
  ];
}

/// 작품 묶음 이름 (홈 전체 목록 거르기). 베이블레이드는 작품이 하나라 series(한정 · UX…) 대신 이름 하나로
String kitWork(Kit k) => k.franchiseId == 'beyblade' ? 'BEYBLADE X' : k.series;

/// [kitWork] 칸의 이름 — 작품이 없는 채널(이펙트)만 있으면 series 가 이펙트 갈래(연기 · 폭발 …)라 「이펙트 종류」
/// (세대 묶음 이름 worldSectionOf 와 같은 말)
String kitWorkTitle(Iterable<Kit> kits) =>
    kits.isNotEmpty && kits.every((k) => noWorkChannels.contains(k.franchiseId)) ? '이펙트 종류' : '작품';

/// [kitWork] 를 화면에 보일 때 (중국어 화면이면 작품 중국어 이름) — 묶기 · 비교는 [kitWork] 그대로
String kitWorkLabel(Kit k) => k.franchiseId == 'beyblade' ? 'BEYBLADE X' : k.seriesLabel;

/// 워터마크 글자: 앱 이름 줄임(GP) + 올린 사람 아이디
String watermarkText(String handle) => 'HA · @$handle';

/// 검색 첫 화면 「새 상품」 = 가장 늦게 들어온 날부터 7일 안 (새것부터, [limit] 개)
List<Kit> newThisWeek(List<Kit> kits, {int limit = 8}) {
  final seen = [
    for (final k in kits)
      if (k.firstSeen.length >= 10) k,
  ]..sort((a, b) => b.firstSeen.compareTo(a.firstSeen));
  if (seen.isEmpty) return const [];
  final top = DateTime.tryParse(seen.first.firstSeen.substring(0, 10));
  if (top == null) return seen.take(limit).toList();
  final since = top.subtract(const Duration(days: 6)).toIso8601String().substring(0, 10);
  return seen.where((k) => k.firstSeen.compareTo(since) >= 0).take(limit).toList();
}

/// 상품의 다가오는 날짜 (PB 예약 마감 > 발매일) — 없으면 null. My Page · 캘린더 공통
({String sortKey, String label, bool urgent})? upcomingOf(Kit k, {bool wanted = true}) {
  final now = appNow();
  final today = dayKey(now);
  if (wanted && k.pbCloses.length >= 10 && k.pbCloses.compareTo(today) >= 0) {
    final d = DateTime.parse(k.pbCloses).difference(DateTime(now.year, now.month, now.day)).inDays;
    return (sortKey: k.pbCloses, label: d == 0 ? tr('PB 오늘 마감') : 'PB D-$d', urgent: true);
  }
  if (k.date.length == 10 && k.date.compareTo(today) >= 0) {
    return (sortKey: k.date, label: dateDot(k.date.substring(5)), urgent: false);
  }
  if (k.date.length == 7 && k.date.compareTo(today.substring(0, 7)) >= 0) {
    return (sortKey: '${k.date}-99', label: trf('{m}월', {'m': int.parse(k.date.substring(5))}), urgent: false);
  }
  return null;
}
