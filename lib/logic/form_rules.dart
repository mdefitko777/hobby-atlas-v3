// 입력 칸 검사 규칙 (순수 Dart) — 화면의 Form · TextFormField validator 가 부른다.
// 틀린 까닭만 돌려주고, 보이는 글은 화면이 정한다 (한국어 · 중국어 화면이 같은 규칙을 쓰도록).

/// 내 구매가로 받는 가장 큰 값. 한정판 완성품도 1,000만 원을 넘는 일은 없어서, 0 을 하나 더 친 실수를 막는다
const maxPurchasePrice = 10000000;

enum PriceProblem { notNumber, negative, tooBig }

/// 내 구매가 칸 → 원 단위 정수. 쉼표 · 앞뒤 빈칸은 무시한다. 빈 칸이면 null (구매가 지우기)
int? parsePurchasePrice(String text) => int.tryParse(text.replaceAll(',', '').trim());

/// 내 구매가 칸 검사 — 빈 칸(지우기)과 0(선물 · 경품)은 통과
PriceProblem? purchasePriceProblem(String text) {
  final t = text.replaceAll(',', '').trim();
  if (t.isEmpty) return null;
  final v = int.tryParse(t);
  if (v == null) return PriceProblem.notNumber;
  if (v < 0) return PriceProblem.negative;
  if (v > maxPurchasePrice) return PriceProblem.tooBig;
  return null;
}

enum ServerUrlProblem { empty, scheme, host, port, path }

/// json-server 주소 칸 검사 — `http://192.168.0.5:3000` 처럼 주소와 포트까지만 (뒤의 /purchases 는 앱이 붙인다)
ServerUrlProblem? serverUrlProblem(String text) {
  final t = text.trim();
  if (t.isEmpty) return ServerUrlProblem.empty;
  final u = Uri.tryParse(t);
  if (u == null || (u.scheme != 'http' && u.scheme != 'https')) return ServerUrlProblem.scheme;
  if (u.host.isEmpty) return ServerUrlProblem.host;
  if (u.hasPort && (u.port < 1 || u.port > 65535)) return ServerUrlProblem.port;
  if (u.path.isNotEmpty && u.path != '/' || u.hasQuery || u.hasFragment) return ServerUrlProblem.path;
  return null;
}

/// 검사를 통과한 주소의 끝 / 를 뗀다 (`http://a:3000/` → `http://a:3000`)
String normalizeServerUrl(String text) {
  final t = text.trim();
  return t.endsWith('/') ? t.substring(0, t.length - 1) : t;
}
