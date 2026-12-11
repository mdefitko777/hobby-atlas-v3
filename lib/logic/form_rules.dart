// 입력 칸 검사 규칙 (순수 Dart) — 화면의 Form · TextFormField validator 가 부른다 (상세 › 내 구매가).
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
