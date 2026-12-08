// 다크패턴 예시 (GAI3008 기말 단계 8) — 유형: 미리 체크된 선택.
// 설정 › json-server › 「다크패턴 예시 보기」를 켰을 때만 내 기록 시트(D-5c) 저장 단추 아래에 보인다. 처음에는 꺼짐.
// 두 상자 모두 값을 어디에도 저장 · 전송하지 않는다 (이 위젯의 State 안에서만 바뀐다). 앱에 공개 기능을 더한 것이 아니다.
//
// 무엇이 속이는가: 나쁜 예는 「친구에게 구매가 · 메모 공개」가 처음부터 체크돼 있고, 글씨가 작고 흐리다.
// 그냥 「저장」을 누르면 모르는 사이 공개에 동의한 셈이 된다. 정직한 예는 빈 칸에서 시작하고,
// 누가 무엇을 보는지와 끄는 곳을 같은 크기 글씨로 적는다.

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme.dart';

/// 켜져 있는 동안만 보인다 — 기기에 남기지 않아서 앱을 다시 열면 꺼져 있다
final darkPatternDemoOn = ValueNotifier<bool>(false);

/// 두 상자는 시트 안에서만 바뀌는 값이라 Stateful (저장 · 전송 없음)
class DarkPatternDemo extends StatefulWidget {
  const DarkPatternDemo({super.key});

  @override
  State<DarkPatternDemo> createState() => _DarkPatternDemoState();
}

class _DarkPatternDemoState extends State<DarkPatternDemo> {
  bool _dark = true; // ← 다크패턴: 처음부터 체크
  bool _honest = false; // ← 정직한 버전: 처음엔 비어 있음

  Widget _label(String text, Color color) => Text(
    text,
    style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: color),
  );

  Widget _box({required Key key, required Widget label, required Widget body}) => Container(
    key: key,
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
    decoration: BoxDecoration(
      border: Border.all(color: Gp.line),
      borderRadius: BorderRadius.circular(Gp.radius),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label, body]),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _box(
          key: const Key('dark-pattern-bad'),
          label: _label(tr('다크패턴 예시 · 미리 체크된 선택'), Gp.danger),
          body: Row(
            children: [
              Checkbox(
                key: const Key('dark-pattern-bad-check'),
                value: _dark,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() => _dark = v ?? false),
              ),
              Expanded(
                child: Text(
                  tr('친구에게 구매가 · 메모 공개 및 추천에 활용'),
                  style: TextStyle(fontSize: Gp.t11, color: Gp.muted.withValues(alpha: 0.6)),
                ),
              ),
            ],
          ),
        ),
        _box(
          key: const Key('dark-pattern-honest'),
          label: _label(tr('정직한 버전'), Gp.accent),
          body: CheckboxListTile(
            key: const Key('dark-pattern-honest-check'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _honest,
            onChanged: (v) => setState(() => _honest = v ?? false),
            title: Text(tr('친구에게 이 상품의 구매가 · 메모 보여 주기'), style: const TextStyle(fontSize: Gp.t14)),
            subtitle: Text(tr('친구 목록의 사람만 봐요. 언제든 여기서 끌 수 있어요.'), style: const TextStyle(fontSize: Gp.t14)),
          ),
        ),
      ],
    );
  }
}
