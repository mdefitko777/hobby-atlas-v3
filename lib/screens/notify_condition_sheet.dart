// 알림 조건 만들기 시트 — 채널 → 작품(캐릭터 · 세대) → 라인, 둘째 · 셋째는 '전체' 가 기본.
//   작품: 건담 = 상품의 series key (SEED · 00 …), 그 밖 = 도감 묶음(atlas: 마도카 캐릭터 · Fate 작품 · 포켓몬 세대)
//   라인: 그 채널 상품의 라인 값 (HG · 넨도로이드 …), 상품이 많은 것부터. 값은 그대로 저장하고 칸에는 dataLabel
import 'package:flutter/material.dart';

import '../channels.dart';
import '../data/catalog.dart';
import '../data/derive.dart' show atlasGroupLabel, deriveWorlds;
import '../l10n/l10n.dart';
import '../logic/category_browse.dart' show isBeyLineWorld, noWorkChannels;
import '../logic/data_labels.dart' show dataLabel;
import '../logic/short_names.dart' show shortWorkName;
import '../models.dart' show GuideWork, Kit;
import '../notifications/notify_models.dart';
import '../theme.dart';
import '../widgets.dart';

/// 조건 하나를 골라 돌려준다 (닫으면 null). [channel] 을 주면 그 채널로 정해 두고 채널 줄은 숨긴다 (알림 › 채널 시트)
Future<NotifyCondition?> pickNotifyCondition(BuildContext context, {String? channel}) => showGpSheet<NotifyCondition>(
  context,
  heightFactor: gpSheetHeight,
  builder: (_) => _ConditionSheet(channel: channel),
);

class _ConditionSheet extends StatefulWidget {
  const _ConditionSheet({this.channel});
  final String? channel;

  @override
  State<_ConditionSheet> createState() => _ConditionSheetState();
}

class _ConditionSheetState extends State<_ConditionSheet> {
  String? _channel;

  /// (scope, 이름) — 빈 scope = 전체
  List<(String, String)> _scopes = const [];
  List<String> _lines = const [];
  (String, String) _scope = ('', '');
  String _line = '';

  /// 「더 많은 라인」 펼침 (앞 [_lineFold] 개 뒤는 접어 둔다)
  bool _moreLines = false;
  static const _lineFold = 8;

  /// 건담 작품(seriesKey) → 도감 작품 로고 — 필터와 같은 셈 ([guideWorkLogos])
  late final Map<String, GuideWork> _logos = guideWorkLogos(
    Catalog.instance.kits.where((k) => k.franchiseId == 'gundam'),
    keyOf: (k) => k.seriesKey,
  );

  @override
  void initState() {
    super.initState();
    if (widget.channel case final id?) {
      _select(id);
      _loadScopes(id);
    }
  }

  void _select(String id) {
    _channel = id;
    _scope = ('', '');
    _line = '';
    _scopes = const [];
    _lines = _linesOf(id);
  }

  Future<void> _loadScopes(String id) async {
    final scopes = await _scopesOf(id);
    if (mounted && _channel == id) setState(() => _scopes = scopes);
  }

  void _pickChannel(String id) {
    setState(() => _select(id));
    _loadScopes(id);
  }

  static List<String> _linesOf(String channel) {
    final count = <String, int>{};
    for (final k in Catalog.instance.kits) {
      if (k.franchiseId == channel && k.line.isNotEmpty) count[k.line] = (count[k.line] ?? 0) + 1;
    }
    return (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
  }

  static Future<List<(String, String)>> _scopesOf(String channel) async {
    if (channel == 'gundam') {
      final count = <String, int>{};
      final label = <String, String>{};
      for (final k in Catalog.instance.kits) {
        if (k.franchiseId != 'gundam' || k.seriesKey.isEmpty || k.seriesKey == 'other') continue;
        count[k.seriesKey] = (count[k.seriesKey] ?? 0) + 1;
        label[k.seriesKey] = k.series; // 조건에는 한국어 이름 (보일 때 scopeShown)
      }
      final keys = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
      return [for (final key in keys) ('series:$key', label[key]!)];
    }
    // 베이 = 블레이더 묶음만 (BX · UX · CX 는 라인에서 고른다).
    // 조건에는 묶음 id 와 한국어 이름 (보일 때 scopeShown 이 화면 언어로)
    final worlds = await deriveWorlds(channel);
    return [
      for (final w in worlds)
        if (w.total > 0 && !(channel == 'beyblade' && isBeyLineWorld(w.id)))
          if (w.id.substring(channel.length + 1) case final id)
            // 작품이 없는 채널(이펙트)이 상품으로 만든 묶음은 피드에 없는 묶음이라 고를 수 없다 (라인으로 고른다)
            if (atlasGroupLabel(channel, id, zh: false) case final label
                when label != null || !noWorkChannels.contains(channel))
              ('group:$id', label ?? w.label),
    ];
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: on,
    showCheckmark: false,
    selectedColor: Gp.accent.withValues(alpha: 0.14),
    side: BorderSide(color: on ? Gp.accent : Gp.line),
    onSelected: (_) => onTap(),
  );

  /// 작품 칸을 로고로 보일 수 있나 (건담 + 로고가 하나라도)
  bool _scopeLogos(String ch) =>
      ch == 'gundam' && _scopes.any((s) => _logos.containsKey(s.$1.substring('series:'.length)));

  Widget _step(String title, List<Widget> chips, {Widget? below}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: chips),
        if (below != null) ...[const SizedBox(height: 8), below],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ch = _channel;
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(tr('알림 조건 추가'), padding: const EdgeInsets.fromLTRB(20, 0, 8, 4)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              children: [
                if (widget.channel == null)
                  _step(tr('채널'), [
                    for (final c in allChannels)
                      if (c.hasData) _chip(tr(c.label), ch == c.id, () => _pickChannel(c.id)),
                  ]),
                if (ch != null && _scopes.isNotEmpty)
                  _step(
                    switch (ch) {
                      'madoka' => tr('캐릭터'),
                      'beyblade' => tr('블레이더'),
                      'lego' || 'nintendo' || 'effects' => tr('시리즈'),
                      'pokemon' => tr('세대'),
                      _ => tr('작품'),
                    },
                    [
                      _chip(tr('전체'), _scope.$1.isEmpty, () => setState(() => _scope = ('', ''))),
                      if (!_scopeLogos(ch))
                        for (final s in _scopes)
                          _chip(scopeShown(ch, s.$1, s.$2), _scope.$1 == s.$1, () => setState(() => _scope = s)),
                    ],
                    // 작품 = 로고 칸 (고른 칸 파란 테 ✓ — 필터와 같은 모양, 공통화면3_a.png)
                    below: !_scopeLogos(ch)
                        ? null
                        : LogoPickGrid(
                            groups: [('', _scopes.map((s) => s.$1).toList())],
                            imageOf: (scope) => _logos[scope.substring('series:'.length)]?.image ?? '',
                            label: (scope) => scopeShown(ch, scope, _scopes.firstWhere((s) => s.$1 == scope).$2),
                            selected: {_scope.$1},
                            countOf: (_) => 1,
                            onToggle: (scope) => setState(
                              () => _scope = _scope.$1 == scope ? ('', '') : _scopes.firstWhere((s) => s.$1 == scope),
                            ),
                          ),
                  ),
                if (ch != null && _lines.isNotEmpty) ...[
                  // 라인 = 2열 체크 (하나만, 다시 누르면 전체) · 앞 8개 뒤는 「더 많은 라인」 (공통화면3_a.png)
                  // 라인은 조건 값(옛 한국어 그대로 저장 · 비교) — 칸에는 표준 이름 (ROBOT혼 · 봉제인형 …)
                  Text(
                    tr('라인'),
                    style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                  ),
                  CheckGrid(
                    key: const Key('condition-lines'),
                    values: [
                      for (final (i, l) in _lines.indexed)
                        if (i < _lineFold || _moreLines || l == _line) l,
                    ],
                    selected: {_line},
                    label: dataLabel,
                    countOf: (_) => 1,
                    onToggle: (l) => setState(() => _line = _line == l ? '' : l), // STATE: 라인 하나
                  ),
                  if (_lines.length > _lineFold)
                    ExpandRow(
                      key: const Key('condition-more-lines'),
                      title: tr('더 많은 라인'),
                      summary: trf('{n}개', {'n': _lines.length - _lineFold}),
                      open: _moreLines,
                      onTap: () => setState(() => _moreLines = !_moreLines), // STATE: 더 많은 라인
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: GradientButton(
              label: ch == null ? tr('채널을 골라 주세요') : tr('추가'),
              onPressed: ch == null
                  ? null
                  : () => Navigator.pop(
                      context,
                      NotifyCondition(franchise: ch, scope: _scope.$1, scopeLabel: _scope.$2, line: _line),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 조건 한 줄 글자: "건담 · SEED · HG" (빈 칸 = 전체)
String conditionLabel(NotifyCondition x) => [
  tr(channelOf(x.franchise).label),
  x.scope.isEmpty ? tr('전체') : scopeShown(x.franchise, x.scope, x.scopeLabel),
  x.line.isEmpty ? tr('전체') : dataLabel(x.line),
].join(' · ');

/// 작품 이름 (화면) — 조건에는 한국어 이름을 저장하고 (기기 · 언어가 바뀌어도 같은 값), 보일 때 화면 언어로:
///   series: = 상품의 중국어 작품 이름 / group: = atlas 묶음 이름 (전에 중국어 화면에서 고른 조건도 id 로 다시 찾는다)
/// 찾지 못하면 적어 둔 이름 그대로. 건담 작품은 칸 · 알림 줄처럼 반복 머리 없이 (shortWorkName)
String scopeShown(String franchise, String scope, String label) {
  if (scope.startsWith('group:')) {
    return atlasGroupLabel(franchise, scope.substring('group:'.length), zh: L10n.isZh) ?? label;
  }
  if (!scope.startsWith('series:')) return label;
  return shortWorkName(L10n.isZh ? _seriesZhByKey()[scope.substring('series:'.length)] ?? label : label);
}

List<Kit>? _seriesZhOf;
Map<String, String> _seriesZh = const {};

/// series key → 중국어 작품 이름 (카탈로그가 바뀔 때만 다시 만든다 — 시트 칩마다 전체 상품을 돌지 않게)
Map<String, String> _seriesZhByKey() {
  final kits = Catalog.instance.kits;
  if (!identical(kits, _seriesZhOf)) {
    _seriesZhOf = kits;
    _seriesZh = {
      for (final k in kits)
        if (k.seriesKey.isNotEmpty && k.seriesZh.isNotEmpty) k.seriesKey: k.seriesZh,
    };
  }
  return _seriesZh;
}
