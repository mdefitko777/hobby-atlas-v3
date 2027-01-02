// 화면 R-B: 메자스타 배틀 추천 — 이번 상대를 고르면 태그 도감 전체(또는 내 구매함)에서 가장 빨리 이기고 많이 때리는 3장을
// 출력 순위로 보여 준다. 줄을 누르면 턴 계획(룰렛 · 서포트 확률), 두 줄을 A · B 로 골라 비교, 내가 고른 3장과 1위 차이.
// 판 종류: 일반 3 대 3 (가장 높은 등급이 쓰러지면 끝) · 보스 · 태그 배틀 (둘이 · 같이 하는 사람 3장 · 서포트 없음 · 보스 HP 추정).
// 계산은 lib/logic/mezastar_battle.dart (추정 · 비공식). 실제로 깎인 HP 를 적으면 계산이 그만큼 맞춰진다.
// 화면 상태(상대 · 순서 · 서포트 · 설정 · 내 3장 · 덱 · 기록)는 기기에 남겨 뒤로 갔다 와도 그대로 (UserStore.mzBattle).
// 조각(순위 줄 · 비교 화면 · 기록 시트 · 덱 · 사진)은 r_battle_parts.dart, 대전 화면 · 맨 위 줄 · 기록 버튼은 r_battle_arena.dart.
// 폰 = 상대 → 조합 점수 한 줄(RB-11) → 고른 조합 → 턴 (내려 읽으면 상대 · 추천이 맨 위 줄로), 넓은 화면 = 왼쪽 고르기 · 오른쪽 턴, 반쯤 접은 폴드 = 위 대전 · 아래 버튼.
//
// ┌──────── 디자인 가이드 대응표: R-B 배틀 추천 ──────────────────────────────────────┐
// │ 번호  │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                       │ 원칙(P번호) │
// │ RB-0  │ _TopRow                            │ 한 줄: 내 트레이너 ID QR(누르면 크게) · 서포트 티켓(그림 누르면 크게 · ▾ 바꾸기) │ P07 · P02 │
// │ RB-1  │ UnderlineTab ×3 · ★ 아이콘          │ 판 종류 일반 · 보스 · 태그 배틀 / ★ 켜면 높은 등급 상대만 (그 칸 금색 테두리) │ P04 │
// │ RB-2  │ _FoeSlots (TagTile) · 머리 아이콘    │ 상대 그림 칸 · 숫자 = 상대가 치는 순서 · 📷 화면 찍어 채우기 │ P06 · P07 │
// │ RB-3  │ TileRow · TagTile                   │ 둘이서: 같이 하는 사람 3장 (같이 쓰는 도감 · 전체에서) │ P06 │
// │ RB-4  │ RankRow ×5 · 머리 아이콘           │ 추천: 빨리 이기는 순 → 피해 순 · 🏳 이긴 턴 · 막대(룰렛 최소~최대) · 리본(내 태그만, 3장부터 처음에 켜짐) · 설정(순위와 같이 씀) · 필터 │ P01 · P04 │
// │ RB-5  │ _MyRow                             │ 내 3장: 1–2장만 고르면 빈 칸을 채워 준다(점선) · 1위와 차이 · 파란 금 = 1위 │ P06 │
// │ RB-6  │ FilledButton 「A · B」             │ A · B 두 줄 비교 → BattleCompareScreen │ P07 │
// │ RB-7  │ _UpgradeRow                        │ 한 장만 더 (비슷하면 낮은 등급부터): 🏳 3 → 2 · 피해 +n% · ♡ 좋아요 │ P07 │
// │ RB-8  │ BattleTeamCards (고른 줄을 펼침)    │ 3장 크게: 위 = 치는 턴 · 🌙 휴식(안 나오는 태그, 흐리게) / 아래 = 기술 타입 · 배율, 누르면 도감 상세(장 수 ±) │ P06 · P10 │
// │ RB-9  │ TurnTabs · ArenaPager · RouletteBar │ 턴: 기계 화면 같은 대전 (r_battle_arena) / 머리: 처음 계획으로 · 왜? │ P01 · P10 │
// │ RB-11 │ PlanStrip (PlanCard) · PlanFoot    │ 폰: 조합 점수 한 줄 — 누르면 아래가 그 조합으로 / 남은 HP · 왜? · 비교 · 저장 │ P01 · P04 │
// │ RB-11c │ 목록 아이콘 → _openRanks          │ 총순위: 여섯 조합의 그림 · 치는 턴 · 남은 HP · 총피해 │ P04 │
// │ RB-20 │ PinBar · _openRanks                │ 내려 읽는 동안 맨 위: 상대 · 고른 조합 → 눌러서 고르기 시트 │ P04 · P07 │
// │ RB-21 │ RecordBar                          │ 화면 아래 붙박이: 이 판 기록하기 → 볼 적기 │ P01 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, listEquals, mapEquals, setEquals, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/keep_awake.dart';
import '../data/mezastar_qr.dart';
import '../data/net_image_files.dart';
import '../data/tag_atlas.dart';
import '../data/user_store.dart' show UserStore;
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../logic/mezastar_battle.dart';
import '../logic/mezastar_play.dart';
import '../marks.dart';
import '../ml/visual_search.dart';
import '../models.dart' show CollectStatus;
import '../sync/account.dart' show AccountScope;
import '../sync/books_service.dart' show bookKindMezastar;
import '../theme.dart';
import '../widgets.dart';
import 'r_battle_arena.dart';
import 'r_battle_parts.dart';
import 'r_battle_rules.dart';
import 'r_battle_why.dart';
import 'r_heart_parts.dart';
import 'r_mezastar_screen.dart' show TagFilter, showTagFilter, typeIcon;
import 'r_mezastar_tools.dart';
import 'r_play_log_screen.dart' show PlayEditScreen;
import 'r_tag_facts.dart';
import 'r_qr_wallet.dart' show addQrPhoto, openQrFull, openTicketFull;
import 't_photo_screen.dart' show PhotoChoice, askPhotoSource, pickPhoto;

class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key, this.startWithPhoto = false});

  /// 홈 화면 위젯의 카메라 — 열리자마자 화면 찍어 상대 채우기
  final bool startWithPhoto;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

/// 계산 (다른 isolate) — 조합이 많으면 1초 가까이 걸려 화면이 멈추지 않게
List<MzPlan> _plan((List<MzFighter>, MzSetup, MzLimit, Map<String, int>) a) =>
    bestPlans(a.$1, a.$2, same: a.$3, hearts: a.$4, limit: 6);

List<MzUpgrade> _upgrade((List<MzFighter>, List<MzFighter>, MzSetup, MzLimit) a) =>
    upgrades(a.$1, a.$2, a.$3, same: a.$4);

List<MzPlan> _heartPlan((List<MzFighter>, Map<String, int>, Map<String, int>, MzSetup, MzLimit, List<String>) a) =>
    heartPlans(a.$1, a.$2, a.$4, ranks: a.$3, same: a.$5, pins: a.$6, limit: 6);

/// 배틀 추천 「하트」 — (고를 수 있는 태그, 태그 id → 하트, 하트 모음 순서, 조건, 같은 포켓몬 최대, 「이번 판」 태그)
@visibleForTesting
Future<List<MzPlan>> Function(
  List<MzFighter> pool,
  Map<String, int> hearts,
  Map<String, int> ranks,
  MzSetup setup,
  MzLimit same,
  List<String> pins,
)
heartPlanner = (m, h, r, s, n, p) => compute(_heartPlan, (m, h, r, s, n, p));

/// 배틀 추천에 쓸 태그 (2026-12-26 주인 — 이름은 명사로): 전체 = 한국 도감 전부에서 가장 센 조합,
/// 보유 = 구매함 안에서 가장 센 조합, 하트 = 구매함 안에서 하트 많은 태그부터 ([heartPlans]).
/// 추천도 내 3장의 빈 칸 · 그 칸 고르기 시트도 같은 셋을 쓴다
enum MzPick {
  all(Icons.menu_book_outlined, '전체'),
  mine(Icons.bookmark_border, '보유'),
  hearts(Icons.favorite_border, '하트');

  const MzPick(this.icon, this.label);
  final IconData icon;
  final String label;
}

/// 추천 고르기 칸 하나 — 고른 것은 굵게
class _PickTab extends StatelessWidget {
  const _PickTab({super.key, required this.pick, required this.selected, required this.onTap});
  final MzPick pick;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Text(
            tr(pick.label),
            style: TextStyle(
              fontSize: 15,
              color: selected ? Gp.ink : Gp.faint,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// 「이번 판」 묶음 머리
class _PinHead extends StatelessWidget {
  const _PinHead();

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('battle-slot-pins'),
    padding: const EdgeInsets.only(top: 6, bottom: 2),
    child: Row(
      children: [
        Icon(Icons.push_pin, size: Gp.iS, color: Gp.accent),
        const SizedBox(width: 4),
        Text(
          tr('이번 판'),
          style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.accent),
        ),
      ],
    ),
  );
}

/// 칸 고르기 시트의 태그 한 줄: 그림 · 이름 · 이기는 턴 · 총피해 · 압정([pinned] 가 null 이면 없음).
/// [owned] = 가진 태그 (전체에서만 민트 리본)
class _SlotRow extends StatelessWidget {
  const _SlotRow({
    super.key,
    required this.card,
    required this.plan,
    required this.owned,
    required this.pinned,
    required this.onTap,
    required this.onPin,
  });
  final TagCard card;
  final MzPlan? plan;
  final bool owned;
  final bool? pinned;
  final VoidCallback onTap, onPin;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(Gp.radius),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 44,
            child: Stack(
              children: [
                Positioned.fill(child: AppImage(card.image, fit: BoxFit.contain)),
                if (owned)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Icon(Icons.bookmark, size: Gp.iS, color: Gp.own, semanticLabel: tr('보유')),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              card.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
            ),
          ),
          if (plan case final p?) ...[WinTag(p), const SizedBox(width: 8), TotalHit(p, size: Gp.t16)],
          if (pinned case final on?)
            IconButton(
              key: ValueKey('battle-slot-pin-${card.tagId}'),
              tooltip: tr('이번 판'),
              isSelected: on,
              icon: Icon(on ? Icons.push_pin : Icons.push_pin_outlined, size: Gp.iM, color: on ? Gp.accent : Gp.faint),
              onPressed: onPin,
            ),
        ],
      ),
    ),
  );
}

/// 계산 돌리기 — 테스트는 같은 isolate 에서 바로 돌린다
@visibleForTesting
Future<List<MzPlan>> Function(List<MzFighter> pool, MzSetup setup, MzLimit same, Map<String, int> hearts)
battlePlanner = (m, s, n, h) => compute(_plan, (m, s, n, h));

/// 내 3장의 빈 칸 채우기 — (고른 태그, 채울 수 있는 태그, 조건, 같은 포켓몬 최대, 하트 (「하트」 일 때만), 하트 모음 순서)
@visibleForTesting
Future<List<MzPlan>> Function(
  List<MzFighter> must,
  List<MzFighter> pool,
  MzSetup setup,
  MzLimit same,
  Map<String, int> hearts,
  Map<String, int> ranks,
)
battleFiller = (u, m, s, n, h, r) => compute(_fill, (u, m, s, n, h, r));

/// 내 3장 — 채운 것이 다른 조합 여러 개 (첫째 = 예전의 하나)
List<MzPlan> _fill((List<MzFighter>, List<MzFighter>, MzSetup, MzLimit, Map<String, int>, Map<String, int>) a) =>
    fillTeams(a.$1, a.$2, a.$3, same: a.$4, hearts: a.$5, ranks: a.$6, limit: 6);

/// 칸 하나의 후보 — (팀, 바꿀 칸, 꼭 치는 칸, 후보 태그, 조건, 같은 포켓몬 최대, 전부 볼지 — 「하트」 는 한 장도 빠지면 안 된다)
@visibleForTesting
Future<List<(MzFighter, MzPlan)>> Function(
  List<MzFighter> team,
  int k,
  List<int> use,
  List<MzFighter> pool,
  MzSetup setup,
  MzLimit same,
  bool all,
)
slotOptioner = (t, k, u, m, s, n, a) => compute(_slot, (t, k, u, m, s, n, a));

List<(MzFighter, MzPlan)> _slot((List<MzFighter>, int, List<int>, List<MzFighter>, MzSetup, MzLimit, bool) a) => a.$7
    ? slotOptions(a.$1, a.$2, a.$3, a.$4, a.$5, same: a.$6, limit: a.$4.length, near: a.$4.length)
    : slotOptions(a.$1, a.$2, a.$3, a.$4, a.$5, same: a.$6);

/// 한 장만 더 있으면 — (내 태그, 도감 태그, 조건, 같은 포켓몬 최대)
@visibleForTesting
Future<List<MzUpgrade>> Function(List<MzFighter> owned, List<MzFighter> all, MzSetup setup, MzLimit same)
battleUpgrader = (o, a, s, n) => compute(_upgrade, (o, a, s, n));

/// 태그 그림 바이트 (앱 그림 캐시) — 사진 맞히기용
Future<Uint8List?> _imageBytes(String url) async {
  try {
    return await (await NetImageFiles.manager.getSingleFile(url)).readAsBytes();
  } on Object {
    return null;
  }
}

/// 실제 결과 기록 하나: 계산이 본 깎임(배율 1 · 둘이서 보스 기본 배수로 되돌린 값) · 실제 깎임 · 둘이서였나
typedef MzRecord = ({double predicted, double actual, bool duo});

class _BattleScreenState extends State<BattleScreen> {
  late Future<MzData> _data = loadMzData();
  MzMode _mode = MzMode.wild;
  MzGoal _goal = MzGoal.all;
  final List<TagCard?> _foes = [null, null, null];

  /// 상대가 치는 순서 (칸 번호, 고른 칸 전부) — 칸 옆 숫자로 바꾼다 (2026-12-12 주인)
  final List<int> _order = [];

  /// 둘이서: 같이 하는 사람 3장 · 내 3장 (직접 골라 1위와 비교)
  final List<TagCard?> _mate = [null, null, null];
  final List<TagCard?> _my = [null, null, null];

  /// 선공 · 없는 태그 등급 · 같은 포켓몬 · 상대와 같은 태그 — 순위 화면과 같이 쓴다 (r_battle_rules.dart)
  MzShared _rules = const MzShared();

  /// 추천에 쓸 태그 — 전체 · 보유 · 하트. 고른 적이 없으면(null) 가진 태그가 3장 이상일 때 보유
  /// (처음 열 때 [_mineDefault] 로 정한다). 2026-12-26 주인: 「내 태그만」 단추 → 세 가지
  MzPick? _pickSet;
  bool _mineDefault = false;
  MzPick get _pick => _pickSet ?? (_mineDefault ? MzPick.mine : MzPick.all);
  bool get _onlyMine => _pick != MzPick.all;

  /// 추천에 쓸 태그 거르기 (탄 · 세대 · 등급 · 타입) — 아직 안 나온 세대를 빼려고
  TagFilter _poolFilter = TagFilter();
  String? _supportId;

  /// 이 판의 배틀 기록 id ('' = 아직 저장 안 함)
  String _playId = '';
  bool _restored = false;
  List<MzPlan>? _plans;
  MzPlan? _myPlan;

  /// 내 3장의 여러 조합 (채운 태그가 다름) — [_myPlan] 은 이 중 [_myAlt] 번째. 2026-12-27
  List<MzPlan> _myAlts = const [];
  int _myAlt = 0;

  /// 「하트」 추천에 쓸 사람 (같이 쓰는 도감일 때) — null 이면 둘이서는 둘 다, 아니면 나
  HeartWho? _heartWhoSet;

  /// 「이번 판」 — 이번에 꼭 쓰고 싶은 태그 ([maxPins] 장까지, 누른 순서). 「하트」 일 때 늘 팀에 넣고 꼭 치게 한다.
  /// 하트 수는 그대로 (2027-01-02 주인: 하트 안에서도 이번에 특별히 쓰고 싶은 것)
  final List<String> _pins = [];
  static const maxPins = 3;

  /// 추천 배열: true = 가로 (작은 칸을 옆으로 밀기, 처음 값) · false = 세로 (예전 목록)
  bool? _wideRows;
  List<MzUpgrade> _ups = const [];
  MzSetup? _setup;

  /// 고른 줄 ('r0'… · 'my') · 비교에 고른 줄 [A, B]
  String _sel = 'r0';
  final List<String> _cmp = [];

  /// 판 중에 넣은 룰렛 (턴 0부터 → 나온 칸) · 그걸로 남은 턴을 다시 짠 계획
  final Map<int, int> _roulette = {};

  /// 판 중에 넣은 빗나감(0) · 급소([mzCrit]) (턴 0부터) · 못 끝낸 것으로 치고 다음 턴을 고른 턴
  final Map<int, double> _luck = {};
  final Set<int> _blank = {};
  bool get _touched => _roulette.isNotEmpty || _luck.isNotEmpty || _blank.isNotEmpty;

  /// 판 중에 넣은 것 지움
  void _forget() {
    _roulette.clear();
    _luck.clear();
    _blank.clear();
    _live = null;
  }

  MzPlan? _live;
  final List<MzRecord> _records = [];
  final List<MzDeck> _decks = [];
  bool _busy = false;

  /// 지난 계산 때 가진 장 수 — 여기서 장 수를 바꾸면(± · 구매함) 다시 계산
  Map<String, int> _had = const {};

  /// 지난 계산 때 숨긴 「지금 못 구하는 태그」 — 바뀌면 다시 계산
  Set<String> _hid = const {};
  static Set<String> _hiddenOf(UserStore s) => s.tagGoneHidden ? {...s.tagGone} : const {};
  int _ask = 0;

  /// 보고 있는 턴 (0부터)
  int _turn = 0;

  /// 내려 읽는 중 — 상대 칸이 화면 위로 나가면 맨 위 줄을 붙인다
  final _scroll = ScrollController();
  final _foeKey = GlobalKey(), _listKey = GlobalKey();
  bool _pinned = false;

  /// 화면 상태가 바뀔 때마다 +1 — 열려 있는 고르기 시트도 같이 다시 그린다
  final _rev = ValueNotifier(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _rev.value++;
  }

  int get _slots => _mode == MzMode.wild ? 3 : 1;

  @override
  void initState() {
    super.initState();
    MzQrStore.instance.load();
    keepAwake(true); // 판 중에 화면이 꺼지지 않게
  }

  @override
  void dispose() {
    keepAwake(false);
    _scroll.dispose();
    _rev.dispose();
    super.dispose();
  }

  /// 팀 칸마다 모자란 태그인가 (한 장뿐인데 두 번 나오면 둘째부터)
  List<bool> _lacking(Iterable<String> ids, Map<String, int> have) {
    final used = <String, int>{};
    return [for (final id in ids) (used[id] = (used[id] ?? 0) + 1) > (have[id] ?? 0)];
  }

  /// 카드 누르기 → 도감 상세 + 상대(상대 카드면 우리 팀)에게 주는 피해
  void _openCard(
    BuildContext context,
    MzData data,
    TagCard c, {
    bool foe = false,
    VoidCallback? onChange,
    VoidCallback? onClear,
  }) {
    final team = [for (final f in (_live ?? _planOf(_sel))?.team ?? const <MzFighter>[]) ?data.byTag[f.id]];
    showBattleTag(
      context,
      c,
      book: data.kr,
      targets: foe ? {for (final t in team) t.tagId: t}.values.toList() : _slotCards(),
      onChange: onChange,
      onClear: onClear,
    );
  }

  // ── 상태 남기기 · 되살리기 ──

  void _restore(MzData data) {
    _restored = true;
    final m = Marks.read(context).store.mzBattle;
    void slots(List<TagCard?> into, Object? raw) {
      if (raw is! List) return;
      for (var i = 0; i < 3 && i < raw.length; i++) {
        into[i] = data.byTag[raw[i]];
      }
    }

    slots(_foes, m['foes']);
    slots(_mate, m['mate']);
    slots(_my, m['my']);
    _mode = MzMode.values.where((x) => x.name == m['mode']).firstOrNull ?? MzMode.wild;
    _goal = MzGoal.values.where((x) => x.name == m['goal']).firstOrNull ?? MzGoal.all;
    final order = m['order'];
    _order
      ..clear()
      ..addAll([
        if (order is List)
          for (final v in order)
            if (v is int && v >= 0 && v < 3) v,
      ]);
    _normOrder();
    _rules = MzShared.of(m);
    _wideRows = switch (m['rows']) {
      'h' => true,
      'v' => false,
      _ => null, // 안 골랐으면 폰 = 가로, 좌우로 나눈 화면 = 세로
    };
    _heartWhoSet = HeartWho.values.where((w) => w.name == m['heartWho']).firstOrNull;
    final pins = m['pins'];
    _pins
      ..clear()
      ..addAll(
        [
          if (pins is List)
            for (final id in pins)
              if (data.byTag.containsKey(id)) id as String,
        ].take(maxPins),
      );
    final mine = m['mine'];
    _pickSet =
        MzPick.values.where((p) => p.name == m['pick']).firstOrNull ??
        (mine is bool ? (mine ? MzPick.mine : MzPick.all) : null);
    _mineDefault = data.mine(Marks.read(context).store.tagOwned).length >= 3;
    _poolFilter = TagFilter.fromJson(m['pool']);
    final support = m['support'];
    _supportId = support is String ? support : null;
    final play = m['play'];
    _playId = play is String ? play : '';
    final rec = m['calib'];
    _records
      ..clear()
      ..addAll([
        if (rec is List)
          for (final r in rec)
            if (r is List && r.length >= 2 && r[0] is num && r[1] is num)
              (predicted: (r[0] as num).toDouble(), actual: (r[1] as num).toDouble(), duo: r.length > 2 && r[2] == 1),
      ]);
    final decks = m['decks'];
    _decks
      ..clear()
      ..addAll([
        if (decks is List)
          for (final d in decks) ?MzDeck.fromJson(d),
      ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recalc(data);
    });
  }

  void _persist() => Marks.read(context).store.setMzBattle({
    'foes': [for (final c in _foes) c?.tagId ?? ''],
    if (_mate.any((c) => c != null)) 'mate': [for (final c in _mate) c?.tagId ?? ''],
    if (_my.any((c) => c != null)) 'my': [for (final c in _my) c?.tagId ?? ''],
    if (_mode != MzMode.wild) 'mode': _mode.name,
    if (_goal != MzGoal.all) 'goal': _goal.name,
    if (_order.isNotEmpty) 'order': [..._order],
    ..._rules.toJson(),
    'pick': ?_pickSet?.name,
    if (_wideRows case final w?) 'rows': w ? 'h' : 'v',
    'heartWho': ?_heartWhoSet?.name,
    if (_pins.isNotEmpty) 'pins': [..._pins],
    if (_poolFilter.count > 0) 'pool': _poolFilter.toJson(),
    'support': ?_supportId,
    if (_playId.isNotEmpty) 'play': _playId,
    if (_records.isNotEmpty)
      'calib': [
        for (final r in _records) [r.predicted, r.actual, if (r.duo) 1],
      ],
    if (_decks.isNotEmpty) 'decks': [for (final d in _decks) d.toJson()],
  });

  /// 바꾸고 → 남기고 → 다시 계산
  void _change(MzData data, VoidCallback f, {bool recalc = true}) {
    setState(() {
      f();
      _normOrder();
    });
    _persist();
    if (recalc) _recalc(data);
  }

  /// 순서에서 빈 칸 · 안 쓰는 칸(보스 · 둘이서는 1칸)을 빼고, 새로 고른 칸은 끝에
  void _normOrder() {
    _order.removeWhere((i) => i >= _slots || _foes[i] == null);
    for (var i = 0; i < _slots; i++) {
      if (_foes[i] != null && !_order.contains(i)) _order.add(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final fold = _live == null && _planOf(_sel) == null ? null : halfFoldOf(context);
    return Scaffold(
      appBar: fold != null ? null : _bar(),
      body: FutureBuilder<MzData>(
        future: _data,
        builder: (context, snap) {
          if (mzWaiting(snap, () => setState(() => _data = loadMzData())) case final w?) return w;
          final data = snap.data!;
          if (!_restored) {
            _restore(data);
            if (widget.startWithPhoto) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _fromPhoto(data);
              });
            }
          } else if (!mapEquals(mzCopiesOf(store), _had) || !setEquals(_hiddenOf(store), _hid)) {
            _had = mzCopiesOf(store);
            _hid = _hiddenOf(store);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _recalc(data);
            });
          }
          if (fold != null) return _halfFolded(data, store, fold);
          final turn = _turnSection(data), up = _upSection(data, store);
          if (isSplitWidth(context)) {
            return _split(data, store, [..._foeSection(data), ..._rankSection(data, store)], [...turn, ...up]);
          }
          // 폰: 상대 → 고른 조합 → 턴 (턴이 순위 여섯 줄 아래라 멀었다, 2027-01-02 주인)
          return _phone(data, store, [
            ..._foeSection(data),
            ..._rankSection(data, store, turn: (_wideRows ?? true) ? _turnSection(data, header: false) : turn),
            ...up,
          ]);
        },
      ),
    );
  }

  PreferredSizeWidget _bar() => stageAppBar(
    title: BarTitle(tr('배틀 추천')),
    actions: [
      if (VisualSearch.instance.state != VisualState.unsupported || VisualSearch.instance.debugEmbed != null)
        IconButton(
          key: const Key('battle-photo'),
          tooltip: tr('화면 촬영 입력'),
          icon: const Icon(Icons.photo_camera_outlined),
          onPressed: () => _data.then((d) {
            if (mounted) _fromPhoto(d);
          }),
        ),
      IconButton(
        key: const Key('battle-decks'),
        tooltip: tr('내 덱'),
        icon: const Icon(Icons.bookmarks_outlined),
        onPressed: () => _data.then((d) {
          if (mounted) _openDecks(d);
        }),
      ),
      IconButton(
        key: const Key('battle-new'),
        tooltip: tr('새 판'),
        icon: const Icon(Icons.restart_alt),
        onPressed: () => _data.then((d) {
          if (!mounted) return;
          _change(d, () {
            _foes.fillRange(0, 3, null); // STATE: 새 판 — 상대 · 순서 · 기록 id 비움
            _order.clear();
            _playId = '';
          });
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }),
      ),
      HelpButton(color: Gp.stageInk, tour: _tour()),
      const SizedBox(width: 6),
    ],
  );

  // ── 화면 세 가지: 폰 · 좌우로 나눔 · 반쯤 접음 ──

  /// 폰 — 한 줄로 내려 읽고, 상대 칸이 위로 나가면 상대 · 고른 조합을 맨 위 줄로
  Widget _phone(MzData data, UserStore store, List<Widget> children) {
    final plan = _live ?? _planOf(_sel);
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  // 알림은 자리 잡는 도중에도 온다 → 다 그린 뒤에 잰다
                  if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
                    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPin());
                  }
                  return false;
                },
                child: ListView(
                  key: _listKey,
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: 24),
                  children: children,
                ),
              ),
              if (_pinned && plan != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: PinBar(
                    foes: _slotCards(),
                    team: [for (final f in plan.team) data.byTag[f.id]!],
                    lead: _leadOf(_sel),
                    onFoes: () =>
                        _scroll.animateTo(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
                    onTeam: () => _openRanks(data),
                    onStep: _stepPlan,
                  ),
                ),
            ],
          ),
        ),
        ?_recordBar(data, store),
      ],
    );
  }

  void _checkPin() {
    if (!mounted) return;
    final foe = _foeKey.currentContext?.findRenderObject(), list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox) return;
    // 상대 칸이 목록에서 치워졌으면 한참 내려온 것 (한 번에 휙 밀면 재기도 전에 치워진다)
    final on = foe is! RenderBox || !foe.attached
        ? _scroll.offset > 0
        : foe.localToGlobal(Offset(0, foe.size.height), ancestor: list).dy < 8;
    if (on != _pinned) setState(() => _pinned = on); // STATE: 맨 위 줄 붙이기 · 떼기
  }

  /// 넓은 화면 — 왼쪽에서 고르고 오른쪽에서 본다 (따로 내려 읽는다)
  Widget _split(MzData data, UserStore store, List<Widget> pick, List<Widget> watch) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SplitView(
      left: ListView(
        key: const PageStorageKey('battle-left'),
        padding: EdgeInsets.only(bottom: bottom + 24),
        children: pick,
      ),
      right: Column(
        children: [
          Expanded(
            child: watch.isEmpty
                ? Center(child: Icon(Icons.bolt_outlined, size: 72, color: Gp.ghost))
                : ListView(
                    key: const PageStorageKey('battle-right'),
                    padding: const EdgeInsets.only(bottom: 24),
                    children: watch,
                  ),
          ),
          ?_recordBar(data, store),
        ],
      ),
    );
  }

  /// 반쯤 접어 세운 폴드 — 위 절반은 대전만, 아래 절반은 누르는 것 (턴 · 룰렛 · 기록)
  Widget _halfFolded(MzData data, UserStore store, Rect fold) {
    final plan = (_live ?? _planOf(_sel))!;
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        SizedBox(
          height: fold.top,
          child: Padding(
            padding: EdgeInsets.fromLTRB(Gp.gutter, top + 8, Gp.gutter, 8),
            child: Center(child: _arena(data, plan)),
          ),
        ),
        SizedBox(height: fold.height),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tabs(data, plan),
                  const SizedBox(height: 12),
                  _moveBar(data, plan),
                  const SizedBox(height: 12),
                  ?_rouletteBar(data, plan, big: true),
                  ?_luckBar(data, plan),
                ],
              ),
            ),
          ),
        ),
        ?_recordBar(data, store),
      ],
    );
  }

  List<Widget> _foeSection(MzData data) {
    final topOnly = _goal == MzGoal.top;
    final wide = isSplitWidth(context);
    final band = StageBand(
      radius: wide ? Gp.radius : 0,
      child: Column(
        children: [
          Padding(
            key: const Key('battle-mode'),
            padding: const EdgeInsets.fromLTRB(8, 0, 4, 0),
            child: Row(
              children: [
                Expanded(
                  // 좁은 칸(넓은 화면의 왼쪽)에서는 줄여서 한 줄에
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        for (final m in MzMode.values)
                          UnderlineTab(
                            label: tr(switch (m) {
                              MzMode.wild => '일반',
                              MzMode.boss => '보스',
                              MzMode.duo => '태그 배틀',
                            }),
                            selected: _mode == m,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                            onTap: () => _change(data, () => _mode = m), // STATE: 판 종류
                          ),
                      ],
                    ),
                  ),
                ),
                if (_mode == MzMode.wild)
                  IconButton(
                    key: const Key('battle-goal'),
                    tooltip: tr('★ 최고 등급'),
                    visualDensity: VisualDensity.compact,
                    isSelected: topOnly,
                    icon: Icon(topOnly ? Icons.star : Icons.star_border, color: topOnly ? Gp.star : Gp.stageInk),
                    onPressed: () => _change(
                      data,
                      () => _goal = topOnly ? MzGoal.all : MzGoal.top, // STATE: 목표 — 다 쓰러뜨리기 ↔ ★ 높은 쪽만
                    ),
                  ),
                _TopTools(
                  data: data,
                  foes: _foeFighters(),
                  supportId: _supportId,
                  showSupport: _mode != MzMode.duo,
                  onSupport: (id) => _change(data, () => _supportId = id, recalc: false), // STATE: 서포트 고름
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _FoeSlots(
            key: _foeKey,
            count: _slots,
            foes: _foes,
            order: _order,
            top: topOnly && _mode == MzMode.wild ? _topSlot() : null,
            onTap: (i) => _foes[i] == null
                ? _pickFoe(data, i)
                : _openCard(context, data, _foes[i]!, foe: true, onChange: () => _pickFoe(data, i)),
            onClear: (i) => _change(data, () => _foes[i] = null), // STATE: 상대 칸 비우기
            onOrder: (slot, n) => _change(data, () {
              // STATE: 상대가 치는 순서 — 고른 번호 자리로 옮긴다 (나머지는 밀림)
              _order
                ..remove(slot)
                ..insert((n - 1).clamp(0, _order.length), slot);
            }),
          ),
          if (_mode == MzMode.duo)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr('HP 추정'),
                style: TextStyle(fontSize: Gp.t12, color: Gp.stageMuted),
              ),
            ),
          const SizedBox(height: 14),
        ],
      ),
    );
    return [
      if (wide) Padding(padding: const EdgeInsets.all(12), child: band) else band,
      if (_mode == MzMode.duo) ...[
        SectionHeader(tr('파트너'), padding: _headPad),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
          child: TileRow(
            children: [
              for (var i = 0; i < 3; i++)
                TagTile(
                  tapKey: ValueKey('battle-mate-$i'),
                  card: _mate[i],
                  onTap: () => _mate[i] == null
                      ? _pickMate(data, i)
                      : _openCard(
                          context,
                          data,
                          _mate[i]!,
                          onChange: () => _pickMate(data, i),
                          onClear: () => _change(data, () => _mate[i] = null), // STATE: 같이 하는 사람 칸 비우기
                        ),
                  corner: _mate[i] == null
                      ? null
                      : TileClear(
                          key: ValueKey('battle-mate-clear-$i'),
                          onTap: () => _change(data, () => _mate[i] = null), // STATE: 같이 하는 사람 칸 비우기
                        ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  /// 섹션 머리 — 오른쪽 아이콘 칸(40)에 맞춰 위아래를 줄인 것
  static const _headPad = EdgeInsets.fromLTRB(Gp.gutter, 16, 8, 8);

  /// 가장 높은 등급 상대의 칸 (이 상대가 쓰러지면 끝 — MzSetup.topFoe 와 같은 규칙: 같으면 앞 칸)
  int? _topSlot() {
    int? best;
    for (var i = 0; i < _slots; i++) {
      final c = _foes[i];
      if (c == null) continue;
      if (best == null || (c.grade ?? 0) > (_foes[best]!.grade ?? 0)) best = i;
    }
    return best;
  }

  List<TagCard> _foeCards() => _foes.take(_slots).whereType<TagCard>().toList();

  /// 엔진 칸 = 칸 번호 순서 (화면 칸과 같게)
  List<TagCard> _slotCards() => [
    for (final c in _foes.take(_slots))
      if (c != null && c.battle != null) c,
  ];

  List<MzFighter> _foeFighters() => [for (final c in _slotCards()) ?fighterOf(c)];

  List<int> _foeOrder() {
    final picked = [
      for (var i = 0; i < _slots; i++)
        if (_foes[i] != null && _foes[i]!.battle != null) i,
    ];
    // 칸 번호 → 엔진 칸 번호 (빈 칸 · 수치 없는 칸은 빠진다)
    final idx = {for (final (k, i) in picked.indexed) i: k};
    return [for (final i in _order) ?idx[i]];
  }

  /// 고를 수 있는 태그 — 내 태그만이면 구매함, 아니면 한국 도감. 설정 · 필터까지 거른 것
  List<TagCard> _pool(MzData data, UserStore store, {bool? onlyMine}) {
    final foes = _rules.self ? const <String>{} : {for (final c in _foeCards()) c.tagId};
    return [
      for (final c in mzTeamPool(data, store, _rules, _poolFilter, onlyMine: onlyMine ?? _onlyMine))
        if (!foes.contains(c.tagId)) c,
    ];
  }

  /// 기록으로 맞춘 우리 피해 배율 · 둘이서 보스 HP 배수
  ({double scale, double bossHp}) _calib() {
    final scale = calibScale([
      for (final r in _records)
        if (!r.duo) (r.predicted, r.actual),
    ]);
    final duo = calibScale([
      for (final r in _records)
        if (r.duo) (r.predicted * scale, r.actual),
    ]);
    return (scale: scale, bossHp: (mzDuoBossHp / duo).clamp(1.0, 4.0));
  }

  MzSetup _makeSetup() {
    final c = _calib();
    return MzSetup(
      foes: _foeFighters(),
      foeOrder: _foeOrder(),
      first: _rules.first,
      mode: _mode,
      goal: _goal,
      partner: _mode == MzMode.duo ? [for (final m in _mate) ?(m == null ? null : fighterOf(m))] : const [],
      scale: c.scale,
      bossHp: c.bossHp,
    );
  }

  /// 내 3장의 빈 칸 — 「이번 판」 태그가 먼저 들어가고, 나머지는 고른 추천(전체 · 보유 · 하트)대로 채운다
  Future<List<MzPlan>> _fillMy(
    List<MzFighter> my,
    List<MzFighter> pool,
    MzSetup setup,
    MzLimit limit,
    Map<String, int> hearts,
    Map<String, int> ranks,
  ) async {
    final must = [...my];
    for (final id in _pinsNow) {
      final f = pool.where((f) => f.id == id).firstOrNull;
      if (f != null && must.length < 3 && !must.any((m) => m.id == id) && fitsSame([...must, f], limit)) must.add(f);
    }
    if (must.length < 3) return battleFiller(must, pool, setup, limit, hearts, ranks);
    return [
      ?bestForTeam(must, setup, use: const [0, 1, 2]) ?? bestForTeam(must, setup),
    ];
  }

  Future<void> _recalc(MzData data) async {
    final store = Marks.read(context).store;
    final copies = _had = mzCopiesOf(store);
    _hid = _hiddenOf(store);
    final foes = _foeFighters();
    final pool = [for (final c in _pool(data, store)) ?fighterOf(c)];
    if (foes.isEmpty || pool.isEmpty) {
      setState(() {
        _plans = null; // STATE: 계산 지움
        _myPlan = null;
        _ups = const [];
        _forget();
      });
      return;
    }
    final ask = ++_ask;
    setState(() => _busy = true); // STATE: 계산 중
    final setup = _makeSetup();
    final limit = MzLimit(maxSame: _rules.maxSame, copies: copies, strict: _onlyMine);
    final my = _myFighters();
    final byHeart = _pick == MzPick.hearts;
    final who = _heartWho(context);
    final loved = heartsFor(store, heartBook(context), who, union: true);
    final hearts = {for (final f in pool) f.id: loved[f.id] ?? 0};
    final ranks = who == HeartWho.me ? {...store.tagHeartRank} : const <String, int>{};
    final (plans, myAlts) = await (
      byHeart
          ? heartPlanner(pool, hearts, ranks, setup, limit, [
              for (final f in pool)
                if (_pins.contains(f.id)) f.id,
            ])
          : battlePlanner(pool, setup, limit, hearts),
      my.isEmpty
          ? Future.value(const <MzPlan>[])
          : my.length >= 3
          ? Future.value([?bestForTeam(my, setup)])
          : _fillMy(
              my,
              pool,
              setup,
              limit,
              byHeart ? hearts : const {},
              ranks,
            ).then((ps) => [for (final p in ps) _inSlotOrder(p, setup)]),
    ).wait;
    if (!mounted || ask != _ask) return;
    setState(() {
      _plans = plans; // STATE: 계산 결과 · 룰렛은 새 계획이라 비움
      _setup = setup;
      _myAlts = myAlts;
      _myAlt = _myAlt < myAlts.length ? _myAlt : 0;
      final myPlan = _myPlan = myAlts.isEmpty ? null : myAlts[_myAlt];
      if (_sel == 'my' ? myPlan == null : (int.tryParse(_sel.substring(1)) ?? 99) >= plans.length) _sel = 'r0';
      _cmp.removeWhere((k) => k == 'my' ? _myPlan == null : (int.tryParse(k.substring(1)) ?? 99) >= plans.length);
      _forget();
      _turn = 0;
    });
    // 한 장만 더 있으면 — 내 태그가 있을 때만
    final owned = [for (final c in _pool(data, store, onlyMine: true)) ?fighterOf(c)];
    final all = [for (final c in _pool(data, store, onlyMine: false)) ?fighterOf(c)];
    final ups = owned.isEmpty
        ? const <MzUpgrade>[]
        : await battleUpgrader(owned, all, setup, MzLimit(maxSame: _rules.maxSame, copies: copies, strict: true));
    if (!mounted || ask != _ask) return;
    setState(() {
      _ups = ups; // STATE: 한 장만 더 있으면
      _busy = false;
    });
  }

  List<MzFighter> _myFighters() => [for (final c in _my) ?(c == null ? null : fighterOf(c))];

  /// 「하트」 에 쓸 사람 — 같이 쓰는 도감이 없으면 나, 고른 적이 없으면 둘이서는 둘 다
  HeartWho _heartWho(BuildContext context) =>
      heartBook(context) == null ? HeartWho.me : _heartWhoSet ?? (_mode == MzMode.duo ? HeartWho.both : HeartWho.me);

  /// 빈 칸이 남았을 때 꼭 쳐야 하는 팀 칸 (고른 태그의 자리)
  List<int> _useSlots() {
    final plan = _myPlan;
    if (plan == null || _myFighters().length >= 3) return const [];
    final left = [for (var i = 0; i < plan.team.length; i++) i];
    return [
      for (final id in [for (final f in _myFighters()) f.id, ..._pinsNow])
        if (left.where((k) => plan.team[k].id == id).firstOrNull case final k?) (left..remove(k), k).$2,
    ];
  }

  /// 지금 쓰는 「이번 판」 태그 — 「하트」 일 때만
  List<String> get _pinsNow => _pick == MzPick.hearts ? _pins : const [];

  void _togglePin(MzData data, TagCard c) => _change(data, () {
    if (_pins.remove(c.tagId)) return; // STATE: 「이번 판」 빼기
    if (_pins.length >= maxPins) _pins.removeAt(0); // 넷째를 고르면 가장 먼저 고른 것이 빠진다
    _pins.add(c.tagId); // STATE: 「이번 판」 넣기
  });

  /// [fillTeam] 의 팀(고른 것 → 채운 것)을 화면 칸 순서로 — 작은 그림 · 큰 그림 · 맨 위 줄이 같은 순서가 되게
  MzPlan _inSlotOrder(MzPlan p, MzSetup setup) {
    final n = _myFighters().length;
    if (p.team.length <= n) return p;
    final must = [for (var i = 0; i < n; i++) i], add = [for (var i = n; i < p.team.length; i++) i];
    final at = [
      for (final c in _my)
        if (c != null && fighterOf(c) != null)
          ?must.isEmpty ? null : must.removeAt(0)
        else if (c == null)
          ?add.isEmpty ? null : add.removeAt(0),
      ...must,
      ...add,
    ];
    return bestForTeam(
          [for (final i in at) p.team[i]],
          setup,
          use: [
            for (final (k, i) in at.indexed)
              if (i < n || _pinsNow.contains(p.team[i].id)) k,
          ],
        ) ??
        p;
  }

  /// 내 3장 줄의 칸 — 고른 칸은 그대로, 빈 칸엔 채운 태그. 계획이 아직 옛 칸의 것이면(계산 중) 고른 것만
  List<_MySlot> _mySlots(MzData data) {
    final plan = _myPlan;
    final left = [for (var i = 0; i < (plan?.team.length ?? 0); i++) i];
    final at = <int?>[null, null, null];
    var stale = plan == null;
    for (final (i, c) in _my.indexed) {
      if (c == null || fighterOf(c) == null) continue;
      final k = left.where((k) => plan!.team[k].id == c.tagId).firstOrNull;
      k == null ? stale = true : left.remove(at[i] = k);
    }
    final turns = plan == null ? const <TagTurns>[] : turnsOf(plan);
    return [
      for (final (i, c) in _my.indexed)
        if (stale)
          (card: c, auto: false, turns: null, k: null)
        else if (c != null)
          (card: c, auto: false, turns: at[i] == null ? null : turns[at[i]!], k: at[i])
        else if (left.isNotEmpty && data.byTag[plan!.team[left.first].id] != null)
          (card: data.byTag[plan.team[left.first].id], auto: true, turns: turns[left.first], k: left.removeAt(0))
        else
          (card: null, auto: false, turns: null, k: null),
    ];
  }

  MzPlan? _planOf(String key) {
    if (key == 'my') return _myPlan;
    final plans = _plans;
    final i = int.tryParse(key.substring(1)) ?? 0;
    return plans == null || i >= plans.length ? null : plans[i];
  }

  /// 판 중에 나온 룰렛 · 빗나감 · 급소 → 그 턴까지는 그대로, 남은 턴만 다시 짠다. 같은 칸을 다시 누르면 뺀다
  void _setRoulette(int turn, int value) =>
      _happen(turn, () => _roulette[turn] == value ? _roulette.remove(turn) : _roulette[turn] = value);

  void _setLuck(int turn, double value) => _happen(turn, () {
    final same = _luck[turn] == value || (value == 0 && _blank.contains(turn));
    _blank.remove(turn);
    same ? _luck.remove(turn) : _luck[turn] = value;
  });

  void _happen(int turn, VoidCallback set) {
    final base = _planOf(_sel), setup = _setup;
    if (base == null || setup == null) return;
    setState(() {
      var cur = _live ?? base;
      // 못 끝냈을 때의 턴에 넣었다 = 앞 턴에 정말 못 끝냈다
      while (turn >= cur.turns.length && cur.spare != null) {
        _blank.add(cur.winTurn - 1);
        cur = cur.spare!;
      }
      set(); // STATE: 이 턴에 일어난 것
      if (!_touched) {
        _live = null;
        return;
      }
      final last = [..._roulette.keys, ..._luck.keys, ..._blank].reduce(math.max);
      _live = bestForTeam(
        cur.team,
        setup,
        fixed: cur.order.take(last + 1).toList(),
        fixedGimmick: {
          for (final e in cur.gimmickTurn.entries)
            if (e.value <= last) e.value: e.key,
        },
        fixedMate: cur.mateOrder.take(last + 1).toList(),
        // 내 3장의 빈 칸을 채운 계획이면 고른 태그는 다시 짜도 꼭 친다
        use: _sel == 'my' ? _useSlots() : const [],
        roulette: {..._roulette},
        luck: {..._luck},
        blank: {..._blank},
      );
    });
  }

  /// 실제 결과 적기 — 턴 계획의 상대 HP 원을 누르면
  Future<void> _record(MzData data, TagCard foe, double before, double after) async {
    final setup = _setup;
    if (setup == null) return;
    final predicted = (before - after).clamp(0.0, 1.0);
    final actual = await showRecordSheet(
      context,
      foe: foe,
      before: before,
      predicted: predicted,
      count: _records.length,
    );
    if (actual == null || !mounted || predicted <= 0.005) return;
    final duo = setup.mode == MzMode.duo;
    // 배율 1 · 기본 보스 배수로 되돌려 남긴다 (다음 계산이 다시 곱한다)
    final raw = predicted / setup.scale * (duo ? setup.bossHp / mzDuoBossHp : 1);
    _change(data, () {
      _records.add((predicted: raw, actual: actual, duo: duo)); // STATE: 실제 결과 기록 (최근 60개)
      if (_records.length > 60) _records.removeAt(0);
    });
    if (mounted) showToast(context, trf('기록 {n}번', {'n': '${_records.length}'}));
  }

  Future<void> _pickFoe(MzData data, int i) async {
    final c = await pickMzTag(context, data.foePool, title: tr('상대 선택'), sets: data.kr.sets);
    if (c == null || !mounted) return;
    _change(data, () => _foes[i] = c); // STATE: 상대 칸
  }

  Future<void> _pickMate(MzData data, int i) async {
    final kr = data.krFighters;
    List<TagCard> shared = const [];
    try {
      final book = AccountScope.read(context).books.activeOf(bookKindMezastar);
      if (book != null) {
        final ids = {
          for (final e in book.items.entries)
            if (e.value.status == CollectStatus.owned) e.key,
        };
        shared = data.mine(ids);
      }
    } on Object {
      shared = const []; // 계정 · 같이 쓰는 도감이 아직 없음 (테스트 · 로그인 전)
    }
    final c = await pickMzTag(
      context,
      kr,
      title: tr('파트너'),
      sets: data.kr.sets,
      first: shared.isEmpty ? null : (label: tr('공유 도감'), pool: shared),
    );
    if (c == null || !mounted) return;
    _change(data, () => _mate[i] = c); // STATE: 같이 하는 사람 칸
  }

  /// RB-21 내 3장의 칸 하나 고르기 (2026-12-27 · 2027-01-02 주인) — 빈 칸 · 점선 칸 · 태그 바꾸기가 모두 이 시트.
  /// 위: 전체 · 보유 · 하트. 전체 · 보유 = 그 칸에 넣고 치게 했을 때 센 순서 (전체는 가진 태그에 민트 리본),
  /// 하트 = 「이번 판」 → 하트 셋 · 둘 · 하나 (한 장도 빠짐없이, 묶음 안은 센 순서), 오른쪽 압정 = 이번 판에 꼭 쓰기.
  /// [k] = 팀에서 그 칸의 자리 (점선 · 고른 칸), 빈 칸이면 null. 마지막 줄 = 도감 전체에서 찾기
  Future<void> _openSlot(MzData data, int i, {int? k}) {
    final store = Marks.read(context).store;
    final loved = heartsFor(store, heartBook(context), _heartWho(context), union: true);
    final copies = mzCopiesOf(store);
    final my = _myFighters();
    final plan = _myPlan;
    final setup = _foeFighters().isEmpty ? null : _makeSetup();
    // 빈 칸: 고른 태그 뒤에 더한다. 아직 하나도 안 골랐으면 지금 추천 1위의 태그와 같이 세워 본다
    final (team, at, use) = k != null && plan != null
        ? (plan.team, k, _useSlots())
        : my.isNotEmpty && my.length < 3
        ? (my, my.length, [for (var j = 0; j < my.length; j++) j])
        : (_plans?.firstOrNull?.team ?? const <MzFighter>[], -1, const <int>[]);
    var pick = _pick;
    final asks = <MzPick, Future<List<(MzFighter, MzPlan?)>>>{};
    Future<List<(MzFighter, MzPlan?)>> ask(MzPick p) => asks[p] ??= () async {
      final pool = [
        for (final c in _pool(data, store, onlyMine: p != MzPick.all))
          if (fighterOf(c) case final f? when p != MzPick.hearts || (loved[f.id] ?? 0) > 0) f,
      ];
      // 상대를 아직 안 골랐으면 계산 없이 도감 순서대로
      if (setup == null) return [for (final f in pool) (f, null)];
      final limit = MzLimit(maxSame: _rules.maxSame, copies: copies, strict: p != MzPick.all);
      return [
        for (final (f, plan) in await slotOptioner(team, at, use, pool, setup, limit, p == MzPick.hearts)) (f, plan),
      ];
    }();
    return showGpSheet<void>(
      context,
      tall: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gp.gutter - 8, 0, Gp.gutter, 4),
              child: Row(
                children: [
                  for (final p in MzPick.values)
                    _PickTab(
                      key: ValueKey('battle-slot-pick-${p.name}'),
                      pick: p,
                      selected: pick == p,
                      onTap: () => setSheet(() => pick = p), // STATE: 후보 태그 범위
                    ),
                ],
              ),
            ),
            Flexible(
              child: FutureBuilder<List<(MzFighter, MzPlan?)>>(
                key: ValueKey(pick),
                future: ask(pick),
                builder: (context, snap) {
                  final found = snap.data;
                  if (found == null) return const Padding(padding: EdgeInsets.all(24), child: LoadingView());
                  final rows = [
                    for (final (f, p) in found)
                      if (data.byTag[f.id] case final c?) (c, p),
                  ];
                  Widget row((TagCard, MzPlan?) r, int j) => _SlotRow(
                    key: ValueKey('battle-slot-$j'),
                    card: r.$1,
                    plan: r.$2,
                    owned: pick == MzPick.all && (copies[r.$1.tagId] ?? 0) > 0,
                    pinned: pick == MzPick.hearts ? _pins.contains(r.$1.tagId) : null,
                    onPin: () => setSheet(() => _togglePin(data, r.$1)),
                    onTap: () {
                      Navigator.pop(sheet);
                      _change(data, () {
                        _my[i] = r.$1; // STATE: 내 3장 칸에 후보 넣기
                        _sel = 'my';
                      });
                    },
                  );
                  final items = <Widget Function()>[];
                  if (pick == MzPick.hearts) {
                    var j = 0;
                    void group(Widget head, bool Function(TagCard) test) {
                      final part = [
                        for (final r in rows)
                          if (test(r.$1)) r,
                      ];
                      if (part.isEmpty) return;
                      items.add(() => head);
                      for (final r in part) {
                        final n = j++;
                        items.add(() => row(r, n));
                      }
                    }

                    bool pinned(TagCard c) => _pins.contains(c.tagId);
                    group(const _PinHead(), pinned);
                    for (final level in [3, 2, 1]) {
                      group(
                        Padding(
                          key: ValueKey('battle-slot-hearts-$level'),
                          padding: const EdgeInsets.only(top: 12, bottom: 2),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: HeartLevel(level, size: Gp.iS, compact: true),
                          ),
                        ),
                        (c) => !pinned(c) && loved[c.tagId]!.clamp(1, 3) == level,
                      );
                    }
                  } else {
                    for (final (j, r) in rows.indexed) {
                      items.add(() => row(r, j));
                    }
                  }
                  if (items.isEmpty) items.add(() => EmptyView(message: tr('해당 태그 없음')));
                  items.add(
                    () => ListTile(
                      key: const ValueKey('battle-slot-all'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.grid_view_outlined, color: Gp.muted),
                      title: Text(
                        tr('전체 태그'),
                        style: TextStyle(fontSize: Gp.t14, color: Gp.ink),
                      ),
                      onTap: () {
                        Navigator.pop(sheet);
                        _pickMy(data, i);
                      },
                    ),
                  );
                  return ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 16),
                    itemCount: items.length,
                    itemBuilder: (_, n) => items[n](),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMy(MzData data, int i) async {
    final c = await pickMzTag(context, data.krFighters, title: tr('내 3장'), sets: data.kr.sets);
    if (c == null || !mounted) return;
    _change(data, () {
      _my[i] = c; // STATE: 내 3장 칸
      _sel = 'my';
    });
  }

  /// 화면 찍어 상대 채우기 (기기 안 생김새 모델 — 없으면 먼저 받기)
  Future<void> _fromPhoto(MzData data) async {
    final vs = VisualSearch.instance;
    if (vs.debugEmbed == null && vs.state != VisualState.ready) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          content: Text(
            trf('생김새 모델 다운로드 ({size}, 와이파이 권장)', {
              'size': trf('약 {mb} MB', {'mb': 105}),
            }),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('취소'))),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('다운로드'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      showToast(context, tr('다운로드 중…'));
      await vs.install();
      if (!mounted || vs.state != VisualState.ready) return;
    }
    final choice = await askPhotoSource(context);
    if (choice == null || choice == PhotoChoice.remove || !mounted) return;
    final photo = await pickPhoto(context, choice == PhotoChoice.camera ? ImageSource.camera : ImageSource.gallery);
    if (photo == null || !mounted) return;
    // 지금 탄 (가장 새 탄 둘) 상대만 견준다 — 처음 한 번 그림 벡터를 만든다
    final recent = {for (final s in data.kr.sets.reversed.take(2)) s.id};
    final pool = [
      for (final c in data.foePool)
        if (c.setIds.any(recent.contains)) c,
    ];
    final got = await showGpSheet<List<TagCard?>>(
      context,
      tall: true,
      builder: (_) =>
          PhotoFoeSheet(photo: photo, slots: _slots, pool: pool.isEmpty ? data.foePool : pool, bytesOf: _imageBytes),
    );
    if (got == null || !mounted) return;
    _change(data, () {
      for (var i = 0; i < got.length && i < 3; i++) {
        if (got[i] != null) _foes[i] = got[i]; // STATE: 사진으로 맞힌 상대
      }
    });
  }

  /// 지금 상대 그대로 배틀 기록에 있나
  bool _isSaved(UserStore store) {
    final old = _playId.isEmpty ? null : store.mzPlay(_playId);
    return old != null && listEquals(old.foes, [for (final f in _foeCards()) f.tagId]);
  }

  /// RB-21 아래 붙박이 버튼 (상대를 고르기 전에는 없다)
  Widget? _recordBar(MzData data, UserStore store) {
    final foes = _foeCards();
    if (foes.isEmpty) return null;
    return RecordBar(
      saved: _isSaved(store),
      foes: foes,
      onSave: () => _saveFoes(data),
      onBall: () =>
          openPage(context, PlayEditScreen(play: Marks.read(context).store.mzPlay(_playId), foes: _foeCards())),
    );
  }

  /// 저장 → 배틀 기록에 이 판 (처음이면 새로, 다음부터는 같은 판을 고침 — 2026-12-12 주인).
  /// 볼까지 적은 판에서 상대를 바꿨으면 다음 판이다: 적은 것을 덮지 않고 새로 만든다
  void _saveFoes(MzData data) {
    final store = Marks.read(context).store;
    final foes = _foeCards();
    if (foes.isEmpty) return;
    final last = _playId.isEmpty ? null : store.mzPlay(_playId);
    final old = last == null || last.captures.isNotEmpty ? null : last;
    final id = old?.id ?? 'mz-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(1 << 20)}';
    store.saveMzPlay(
      MzPlay(
        id: id,
        at: old?.at ?? DateTime.now(),
        store: old?.store ?? (mzStores(store.mzPlays).firstOrNull ?? ''),
        startPrice: old?.startPrice ?? mzDefaultPrice,
        foes: [for (final f in foes) f.tagId],
        foeGrades: [for (final f in foes) f.grade ?? 0],
        captures: old?.captures ?? const [],
      ),
    );
    _change(data, () => _playId = id, recalc: false); // STATE: 이 판 기록 id → 버튼이 「볼 적기」로
  }

  // ── 덱 ──

  bool _hasDeck(List<MzFighter> team) {
    final key = ([for (final f in team) f.id]..sort()).join('|');
    return _decks.any((d) => ([...d.tags]..sort()).join('|') == key);
  }

  void _saveDeck(MzData data, MzPlan p) {
    if (_hasDeck(p.team)) {
      final key = ([for (final f in p.team) f.id]..sort()).join('|');
      _change(
        data,
        () => _decks.removeWhere((d) => ([...d.tags]..sort()).join('|') == key),
        recalc: false,
      ); // STATE: 덱 빼기
      return;
    }
    // 이름: 기술 타입이 가장 많은 것 + 덱
    final count = <String, int>{};
    for (final f in p.team) {
      count[f.main.type] = (count[f.main.type] ?? 0) + 1;
    }
    final type = (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    final deck = MzDeck(
      id: 'deck-${DateTime.now().microsecondsSinceEpoch}',
      name: trf('{type} 덱', {'type': tr(typeLabels[type] ?? type)}),
      tags: [for (final f in p.team) f.id],
      foes: [for (final c in _foeCards()) c.tagId],
      mode: _mode,
      at: DateTime.now(),
    );
    _change(data, () => _decks.insert(0, deck), recalc: false); // STATE: 덱 저장
    showToast(context, tr('덱에 저장했어요'));
  }

  Future<void> _openDecks(MzData data) => showDeckSheet(
    context,
    decks: _decks,
    card: (id) => data.byTag[id],
    onUse: (d) => _change(data, () {
      for (var i = 0; i < 3; i++) {
        _my[i] = i < d.tags.length ? data.byTag[d.tags[i]] : null; // STATE: 덱 → 내 3장
      }
      _sel = 'my';
    }),
    onFoes: (d) => _change(data, () {
      _mode = d.mode; // STATE: 덱의 그때 상대로
      _foes.fillRange(0, 3, null);
      for (var i = 0; i < 3 && i < d.foes.length; i++) {
        _foes[i] = data.byTag[d.foes[i]];
      }
      _order.clear();
      for (var i = 0; i < 3; i++) {
        _my[i] = i < d.tags.length ? data.byTag[d.tags[i]] : null;
      }
      _sel = 'my';
    }),
    onRename: (d, n) => _change(data, () {
      final i = _decks.indexOf(d);
      if (i >= 0) _decks[i] = d.renamed(n); // STATE: 덱 이름
    }, recalc: false),
    onDelete: (d) => _change(data, () => _decks.remove(d), recalc: false), // STATE: 덱 지우기
    onCard: (sheet, c) => _openCard(sheet, data, c),
  );

  Future<void> _openSettings(MzData data) => showGpSheet<void>(
    context,
    builder: (sheet) => StatefulBuilder(
      builder: (context, setSheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MzRuleRows(
              rules: _rules,
              onChange: (r) {
                _change(data, () => _rules = r); // STATE: 싸움 조건
                setSheet(() {});
              },
            ),
            // 추천 · 내 3장 조합을 옆으로 밀기(가로) · 예전 목록(세로) — 2026-12-27 주인
            ruleLabel(tr('추천 배열')),
            Row(
              children: [
                for (final (wide, icon, label) in [(true, Icons.swap_horiz, '가로'), (false, Icons.swap_vert, '세로')]) ...[
                  if (!wide) const SizedBox(width: 8),
                  Expanded(
                    child: _ChoiceTile(
                      key: ValueKey('battle-rows-${wide ? 'h' : 'v'}'),
                      icon: icon,
                      label: tr(label),
                      selected: (_wideRows ?? !isSplitWidth(context)) == wide,
                      onTap: () {
                        setState(() => _wideRows = wide); // STATE: 추천 배열
                        _persist();
                        setSheet(() {});
                      },
                    ),
                  ),
                ],
              ],
            ),
            if (_records.isNotEmpty) ...[
              ruleLabel(trf('기록 {n}번', {'n': '${_records.length}'})),
              TextButton.icon(
                key: const Key('battle-calib-clear'),
                icon: const Icon(Icons.delete_outline),
                label: Text(tr('기록 삭제')),
                onPressed: () {
                  _change(data, _records.clear); // STATE: 실제 결과 기록 지움
                  setSheet(() {});
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );

  void _toggleCmp(String key) => setState(() {
    // STATE: 비교 칸 — 처음 = A, 다음 = B, 셋째를 누르면 B 를 바꾼다
    if (_cmp.remove(key)) return;
    if (_cmp.length >= 2) _cmp.removeLast();
    _cmp.add(key);
  });

  void _select(String key) => setState(() {
    _sel = key; // STATE: 고른 줄 · 룰렛은 그 조합에 맞지 않아 비움
    _forget();
    _turn = 0;
  });

  /// 고를 수 있는 줄 (순위 → 내 3장)
  List<String> _keys() => [for (var i = 0; i < (_plans?.length ?? 0); i++) 'r$i', if (_myPlan != null) 'my'];

  /// 맨 위 줄을 옆으로 밀기 → 다음 · 앞 조합
  void _stepPlan(int by) {
    final keys = _keys();
    final i = keys.indexOf(_sel) + by;
    if (i >= 0 && i < keys.length) _select(keys[i]);
  }

  Widget _leadOf(String key) => key == 'my'
      ? Icon(Icons.person_outline, size: Gp.iM, color: Gp.accent)
      : RankNum((int.tryParse(key.substring(1)) ?? 0) + 1);

  /// 고르기 시트 — 맨 위 줄의 오른쪽을 누르면. 내 3장이 맨 위
  Future<void> _openRanks(MzData data) => showGpSheet<void>(
    context,
    tall: true,
    builder: (sheet) => ListenableBuilder(
      listenable: _rev,
      builder: (_, _) => ListView(
        key: const Key('battle-ranks-sheet'),
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          SectionHeader(tr('순위'), padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8)),
          ..._rankRows(data, Marks.read(context).store, sheet: sheet),
        ],
      ),
    ),
  );

  /// 추천 머리 + 순위 줄들
  /// [turn] = 폰: 고른 조합 바로 아래에 끼우는 턴 칸
  List<Widget> _rankSection(MzData data, UserStore store, {List<Widget> turn = const []}) {
    final owned = store.tagOwned;
    final status = store.tagStatus;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter - 8, 4, 8, 0),
      child: Row(
        children: [
          ..._pickTabs(data),
          const Spacer(),
          if (_busy) ...[MiniSpinner(), const SizedBox(width: 6)],
          _HeadIcon(
            key: const Key('battle-settings'),
            tip: tr('설정'),
            icon: Icons.settings_outlined,
            color: _rules.isDefault && !store.tagGoneHidden ? null : Gp.accent,
            onTap: () => _openSettings(data),
          ),
          FilterButton(
            key: const Key('battle-pool-filter'),
            count: _poolFilter.count,
            onTap: () async {
              final f = await showTagFilter(
                context,
                cards: _onlyMine ? data.mine(owned) : data.krFighters,
                status: status,
                initial: _poolFilter,
                sets: data.kr.sets,
                gens: true,
              );
              if (f != null && mounted) _change(data, () => _poolFilter = f); // STATE: 추천 태그 거르기
            },
          ),
        ],
      ),
    );
    if (_pool(data, store).isEmpty) {
      return [
        header,
        EmptyView(message: _onlyMine && data.mine(owned).isEmpty ? tr('구매함에 메자스타 태그를 넣으면 추천해 드려요') : tr('해당 태그 없음')),
      ];
    }
    if (_foeFighters().isEmpty) return [header];
    final plans = _plans;
    return [
      header,
      if (heartBook(context) case final book? when _pick == MzPick.hearts)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 6),
          child: Align(
            alignment: Alignment.centerLeft,
            // 같이 쓰는 도감 — 누구 하트로 (아바타만)
            child: HeartWhoTabs(
              book: book,
              who: _heartWho(context),
              onPick: (w) => _change(data, () => _heartWhoSet = w), // STATE: 하트 사람
            ),
          ),
        ),
      if (_pick == MzPick.hearts && !owned.any((id) => store.tagHeart(id) > 0))
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 4),
          child: Text(
            tr('구매함 태그에 하트를 달면 하트 많은 태그부터 추천해요'),
            style: TextStyle(fontSize: Gp.t12, color: Gp.faint),
          ),
        ),
      if (_pick == MzPick.hearts) ?_pinRow(data, store),
      if (_foeCards().any((c) => c.battle == null))
        Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 4),
          child: Text(
            tr('능력치 정보가 없는 상대는 계산에서 뺐어요'),
            style: TextStyle(fontSize: Gp.t12, color: Gp.danger),
          ),
        ),
      if ((plans == null || plans.isEmpty) && !_busy) EmptyView(message: tr('계산할 수 없어요')),
      ..._rankRows(data, store, turn: turn),
    ];
  }

  /// RB-22 하트 태그 한 줄 (「이번 판」 먼저 → 하트 많은 순) — 누르면 이번 판에 꼭 쓰는 태그로 꽂고, 다시 누르면 뺀다
  Widget? _pinRow(MzData data, UserStore store) {
    final who = _heartWho(context);
    final loved = heartsFor(store, heartBook(context), who, union: true);
    int rank(TagCard c) => who == HeartWho.me ? store.tagHeartRank[c.tagId] ?? 1 << 30 : 0;
    final cards = {
      for (final c in _pool(data, store))
        if ((loved[c.tagId] ?? 0) > 0 && fighterOf(c) != null) c.tagId: c,
    }.values.toList();
    if (cards.isEmpty) return null;
    final at = {for (final (i, c) in cards.indexed) c: i};
    cards.sort((a, b) {
      final pin = (_pins.contains(a.tagId) ? 0 : 1) - (_pins.contains(b.tagId) ? 0 : 1);
      if (pin != 0) return pin;
      final h = loved[b.tagId]! - loved[a.tagId]!;
      if (h != 0) return h;
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : at[a]! - at[b]!;
    });
    return SizedBox(
      key: const Key('battle-pins'),
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 8),
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = cards[i], on = _pins.contains(c.tagId);
          return Semantics(
            button: true,
            selected: on,
            label: '${c.name} · ${tr('이번 판')}',
            excludeSemantics: true,
            child: InkWell(
              key: ValueKey('battle-pin-${c.tagId}'),
              borderRadius: BorderRadius.circular(Gp.radius),
              onTap: () => _togglePin(data, c),
              child: Container(
                width: 72,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Gp.radius),
                  border: Border.all(color: on ? Gp.accent : Colors.transparent, width: 1.5),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 5),
                        child: Column(
                          children: [
                            Expanded(child: AppImage(c.image, fit: BoxFit.contain)),
                            const SizedBox(height: 2),
                            HeartLevel(loved[c.tagId]!.clamp(1, 3), size: 11, compact: true, tagId: c.id, dex: c.dex),
                          ],
                        ),
                      ),
                    ),
                    if (on)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Gp.accent,
                            borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(Gp.rSmall)),
                          ),
                          child: const Icon(Icons.push_pin, size: 12, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 추천 고르기 — 전체 · 보유 · 하트 (굵기로만)
  List<Widget> _pickTabs(MzData data) => [
    for (final p in MzPick.values)
      _PickTab(
        key: ValueKey('battle-pick-${p.name}'),
        pick: p,
        selected: _pick == p,
        onTap: () => _change(data, () => _pickSet = p), // STATE: 추천에 쓸 태그
      ),
  ];

  /// 순위 줄 · 내 3장 · A·B 버튼. [sheet] = 고르기 시트 안 — 내 3장이 먼저, 펼친 칸 없이, 고르면 닫힌다
  /// [turn] = 폰: 고른 조합 바로 아래에 끼우는 턴 칸. 가로(폰 기본)는 작은 조합 줄이 그 위에 그대로 있다
  List<Widget> _rankRows(MzData data, UserStore store, {BuildContext? sheet, List<Widget> turn = const []}) {
    final foes = _foeFighters();
    final copies = mzCopiesOf(store);
    final slotCards = _slotCards();
    final plans = _plans;
    TagCard cardOf(MzFighter f) => data.byTag[f.id]!;
    // 가로 배열(폰 기본) — 숫자 줄 + 고른 것만 크게 (고르기 시트 안은 목록)
    final strip = sheet == null && (_wideRows ?? !isSplitWidth(context));
    // 「하트」 추천이면 그림 아래 하트 (고른 사람 것 — 둘 다면 합)
    final loved = _pick == MzPick.hearts ? heartsFor(store, heartBook(context), _heartWho(context), union: true) : null;
    List<int>? heartsOf(List<MzFighter> team) => loved == null ? null : [for (final f in team) loved[f.id] ?? 0];
    void openSlot(int i) => switch (_mySlots(data)[i].card) {
      // 빈 칸 · 점선(앱이 채운) 칸 · 태그 바꾸기가 모두 같은 시트 (2027-01-02)
      null => _openSlot(data, i),
      _ when _mySlots(data)[i].auto => _openSlot(data, i, k: _mySlots(data)[i].k),
      final c => _openCard(
        context,
        data,
        c,
        onChange: () => _openSlot(data, i, k: _mySlots(data)[i].k),
        onClear: _mySlots(data)[i].auto ? null : () => _change(data, () => _my[i] = null), // STATE: 내 3장 칸 비우기
      ),
    };
    Widget? detailOf(String key, MzPlan p) => sheet != null || _sel != key
        ? null
        : BattleTeamCards(
            cards: [for (final f in p.team) cardOf(f)],
            plan: p,
            foeCards: slotCards,
            foes: foes,
            missing: _lacking([for (final f in p.team) f.id], copies),
            hearts: heartsOf(p.team),
            slot: key == 'my' && strip ? (i) => openSlot(i) : null,
            auto: key == 'my' && strip ? [for (final s in _mySlots(data)) s.auto] : const [false, false, false],
            onCard: (c) => _openCard(context, data, c),
          );
    void pick(String key) {
      _select(key);
      if (sheet != null) Navigator.pop(sheet);
    }

    int? cmpOf(String k) => _cmp.contains(k) ? _cmp.indexOf(k) : null;
    final my = _myPlan;
    final slots = _mySlots(data);
    final mine = _MyRow(
      slots: slots,
      plan: my,
      top: plans?.firstOrNull,
      selected: _sel == 'my',
      cmp: cmpOf('my'),
      saved: my != null && _hasDeck(my.team),
      missing: _lacking([for (final s in slots) s.card?.tagId ?? ''], copies),
      detail: my == null ? null : detailOf('my', my),
      foot: strip && my != null ? _turnActions(my) : null,
      onSlot: openSlot,
      onClear: (i) => _change(data, () => _my[i] = null), // STATE: 내 3장 칸 비우기
      onTap: () => pick('my'),
      onCheck: () => _toggleCmp('my'),
      onSave: my == null ? null : () => _saveDeck(data, my),
    );
    RankRow rankRow(int i, MzPlan p) => RankRow(
      key: ValueKey('battle-row-r$i'),
      id: 'r$i',
      lead: RankNum(i + 1),
      cards: [for (final f in p.team) cardOf(f)],
      missing: _lacking([for (final f in p.team) f.id], copies),
      detail: detailOf('r$i', p),
      plan: p,
      selected: _sel == 'r$i',
      cmp: cmpOf('r$i'),
      saved: _hasDeck(p.team),
      hearts: heartsOf(p.team),
      foot: strip ? _turnActions(p) : null,
      onTap: () => pick('r$i'),
      onCheck: () => _toggleCmp('r$i'),
      onSave: () => _saveDeck(data, p),
    );
    final selR = _sel.startsWith('r') ? int.tryParse(_sel.substring(1)) : null;
    final onMy = _sel == 'my';
    final alts = _myAlts;
    return [
      if (plans != null && strip) ...[
        Row(
          children: [
            Expanded(
              child: PlanStrip(
                key: const Key('battle-strip'),
                padding: const EdgeInsets.only(left: Gp.gutter, right: 4),
                children: [
                  for (final (i, p) in plans.indexed)
                    PlanCard(
                      key: ValueKey('battle-card-r$i'),
                      lead: Text(
                        '${i + 1}',
                        style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                      ),
                      plan: p,
                      selected: _sel == 'r$i',
                      onTap: () => pick('r$i'),
                    ),
                  PlanCard(
                    key: const ValueKey('battle-card-my'),
                    lead: Icon(
                      Icons.person_outline,
                      size: Gp.iM,
                      color: onMy ? Gp.accent : Gp.muted,
                      semanticLabel: tr('내 3장'),
                    ),
                    plan: my,
                    selected: onMy,
                    onTap: () => pick('my'),
                  ),
                ],
              ),
            ),
            // RB-11c 총순위 — 여섯 조합을 그림까지 한꺼번에
            IconButton(
              key: const Key('battle-ranks'),
              tooltip: tr('순위'),
              icon: const Icon(Icons.format_list_numbered),
              onPressed: () => _openRanks(data),
            ),
            const SizedBox(width: 4),
          ],
        ),
        if (selR != null && selR < plans.length) rankRow(selR, plans[selR]),
        if (onMy) mine,
      ] else if (plans != null)
        // 세로 목록 — 차례는 그대로 두고 고른 줄 바로 아래에 턴
        for (final (i, p) in plans.indexed) ...[
          rankRow(i, p),
          if (i == selR) ...[...turn, if (turn.isNotEmpty) const SizedBox(height: 16)],
        ],
      if (!strip) mine,
      // 내 3장의 다른 조합 — 채운 태그만 다름 (2026-12-27 주인: 고른 뒤 추천이 하나뿐)
      if (sheet == null && alts.length > 1 && (onMy || !strip))
        PlanStrip(
          key: const Key('battle-my-alts'),
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 0),
          children: [
            for (final (j, p) in alts.indexed)
              PlanCard(
                key: ValueKey('battle-my-alt-$j'),
                lead: Icon(Icons.auto_awesome_outlined, size: Gp.iS, color: Gp.muted),
                plan: p,
                selected: _sel == 'my' && j == _myAlt,
                onTap: () => setState(() {
                  _myAlt = j; // STATE: 내 3장 조합 바꾸기
                  _myPlan = p;
                  _sel = 'my';
                  _forget();
                  _turn = 0;
                }),
              ),
          ],
        ),
      if (_cmp.length == 2)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
            child: FilledButton.icon(
              key: const Key('battle-compare'),
              style: FilledButton.styleFrom(minimumSize: const Size(114, 42)),
              icon: const Icon(Icons.compare_arrows, size: Gp.iM),
              label: Text('A · B', semanticsLabel: tr('비교')),
              onPressed: () {
                final ps = [for (final k in _cmp) ?_planOf(k)];
                if (ps.length != 2) return;
                openPage(
                  context,
                  BattleCompareScreen(
                    plans: ps,
                    teams: [
                      for (final p in ps) [for (final f in p.team) cardOf(f)],
                    ],
                    foeCards: slotCards,
                    foes: foes,
                    onCard: (c) => _openCard(context, data, c),
                  ),
                );
              },
            ),
          ),
        ),
      // 가로 · 내 3장이면 고른 것 바로 아래
      if (strip || onMy) ...turn,
    ];
  }

  // ── 턴 ──

  /// 턴 머리의 단추 — 처음 계획(판 중에 넣은 것이 있을 때) · 이유. 가로 배열이면 고른 조합 아래 줄에 같이
  List<Widget> _turnActions(MzPlan plan) => [
    if (_touched)
      _HeadIcon(
        key: const Key('battle-roulette-clear'),
        tip: tr('초기 계획'),
        icon: Icons.restart_alt,
        onTap: () => setState(_forget), // STATE: 판 중에 넣은 것 지움 → 처음 계획
      ),
    _HeadIcon(
      key: const Key('battle-why'),
      tip: tr('이유'),
      icon: Icons.help_outline,
      onTap: () {
        final p = _live ?? plan;
        final lacking = _lacking([for (final f in p.team) f.id], mzCopiesOf(Marks.read(context).store));
        showWhySheet(context, planReasons(p, _foeFighters(), missing: lacking.where((x) => x).length));
      },
    ),
  ];

  List<Widget> _turnSection(MzData data, {bool header = true}) {
    final plan = _live ?? _planOf(_sel);
    if (plan == null || plan.turns.isEmpty) return const [];
    return [
      if (header)
        SectionHeader(
          tr('턴'),
          padding: _headPad,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: _turnActions(plan)),
        ),
      // 둘이서는 같이 치는 사람 그림이 여기에만 있다
      _tabs(data, plan, pics: header || _setup?.mode == MzMode.duo),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
        child: _arena(data, plan),
      ),
      const SizedBox(height: 10),
      TurnDots(count: _turnCount(plan), at: _turnOf(plan)),
      const SizedBox(height: 12),
      _moveBar(data, plan),
      const SizedBox(height: 8),
      ?_rouletteBar(data, plan),
      ?_luckBar(data, plan),
      SectionHeader(tr('계산'), padding: _headPad),
      _turnCalc(data, plan),
    ];
  }

  /// 보고 있는 턴 — 룰렛을 넣어 판이 짧아졌으면 마지막 턴
  int _turnOf(MzPlan plan) => _turn.clamp(0, _turnCount(plan) - 1);

  /// 계획의 턴 + 못 끝냈을 때의 턴
  int _turnCount(MzPlan plan) => plan.turns.length + plan.spareTurns.length;

  /// 보고 있는 턴의 값
  ArenaTurn _at(MzPlan plan) =>
      arenaTurns(plan, _slotCards().length, mates: (_setup?.partner ?? const []).length, spare: true)[_turnOf(plan)];

  void _showTurn(int i) => setState(() => _turn = i); // STATE: 보고 있는 턴

  List<TagCard> _mateCards(MzData data) => [for (final f in _setup?.partner ?? const <MzFighter>[]) data.byTag[f.id]!];

  Widget _tabs(MzData data, MzPlan plan, {bool pics = true}) => TurnTabs(
    plan: plan,
    pics: pics,
    teamCards: [for (final f in plan.team) data.byTag[f.id]!],
    mateCards: _mateCards(data),
    turn: _turnOf(plan),
    onPick: _showTurn,
  );

  Widget _arena(MzData data, MzPlan plan) => ArenaPager(
    plan: plan,
    foeCards: _slotCards(),
    teamCards: [for (final f in plan.team) data.byTag[f.id]!],
    mateCards: _mateCards(data),
    duo: _setup?.mode == MzMode.duo,
    turn: _turnOf(plan),
    onTurn: _showTurn,
    onRecord: (foe, before, after) => _record(data, foe, before, after),
    onCard: (c, foe) => _openCard(context, data, c, foe: foe),
  );

  /// 이 턴의 공격들 (우리 · 같이 하는 사람 · 상대)
  List<({HitView view, MzHit hit, Color color})> _hitsOf(MzData data, MzPlan plan) {
    final team = [for (final f in plan.team) data.byTag[f.id]!], mates = _mateCards(data), foes = _slotCards();
    final t = _at(plan);
    return [
      for (final (who, hit, color) in [
        (ArenaSide.ours, t.turn.ours, Gp.sideUs),
        (ArenaSide.mate, t.turn.mate, Gp.star),
        (ArenaSide.theirs, t.turn.theirs, Gp.sideFoe),
      ])
        if (hit != null)
          if (arenaHit(
                t,
                who,
                foes: foes,
                team: team,
                mates: mates,
                onRecord: (foe, before, after) => _record(data, foe, before, after),
              )
              case final v?)
            (view: v, hit: hit, color: color),
    ];
  }

  /// 쓰는 기술 · 위력 — 누르면 피해 풀이
  Widget _moveBar(MzData data, MzPlan plan) => MoveBar(
    hits: [
      for (final h in _hitsOf(data, plan))
        (card: h.view.card, hit: h.hit, color: h.color, onTap: () => showHitWhy(context, [h.view])),
    ],
  );

  Widget _turnCalc(MzData data, MzPlan plan) => TurnCalc(
    key: const Key('battle-turn-calc'),
    hits: [for (final h in _hitsOf(data, plan)) (view: h.view, color: h.color)],
  );

  /// 이 턴의 룰렛 (우리가 못 치는 턴이면 없음)
  Widget? _rouletteBar(MzData data, MzPlan plan, {bool big = false}) {
    final t = _at(plan).turn;
    final h = t.ours ?? t.mate;
    if (h == null) return null;
    final mates = _setup?.partner ?? const <MzFighter>[];
    // 이번에 치는 태그 (둘이서면 두 사람). 다이맥스 · 메가진화한 공격은 칸이 더 높은 룰렛이 나온다
    final hitters = [
      if (t.ours case final o? when !o.noWheel) (plan.team[o.attacker], o),
      if (t.mate case final m? when !m.noWheel && m.attacker < mates.length) (mates[m.attacker], m),
    ];
    if (hitters.isEmpty) return null; // Z기술 · 태그 기술은 공격 룰렛이 없다
    final dyna = hitters.any((x) => x.$1.gimmick == MzGimmick.dynamax && x.$2.move.gimmick);
    return RouletteBar(
      turn: t.turn,
      // 둘이서는 두 사람 중 높은 쪽이 걸린다 → 두 룰렛의 칸을 모아 둔다
      values: {
        for (final (f, h) in hitters) ...[
          ...f.wheelValues,
          if (h.strikes.any((s) => (s?.extra ?? 0) > 0)) ...f.evolved.wheelValues,
        ],
        if (dyna) ...mzDynaSeen,
      }.toList()..sort(),
      picked: _roulette[t.turn - 1],
      support: supportLabel(h.chance),
      supportImage: supportPick(data, _foeFighters(), _supportId).card?.image ?? '',
      chance: h.chance,
      onPick: (v) => _setRoulette(t.turn - 1, v),
      big: big,
    );
  }

  /// 이 턴 우리 공격의 빗나감 · 급소 (우리가 못 치는 턴이면 없음)
  Widget? _luckBar(MzData data, MzPlan plan) {
    final t = _at(plan).turn, i = t.turn - 1;
    if (t.ours == null) return null;
    return LuckBar(
      turn: t.turn,
      missed: _luck[i] == 0 || _blank.contains(i),
      crit: _luck[i] == mzCrit,
      onPick: (v) => _setLuck(i, v),
    );
  }

  List<Widget> _upSection(MzData data, UserStore store) {
    if (_ups.isEmpty) return const [];
    return [
      SectionHeader(tr('추가 1장'), padding: _headPad),
      for (final u in _ups)
        if (data.byTag[u.tag.id] case final card?)
          _UpgradeRow(
            key: ValueKey('battle-up-${u.tag.id}'),
            card: card,
            up: u,
            liked: store.tagStatus(card.id) == CollectStatus.wanted,
            onTap: () => _openCard(context, data, card),
            onLike: () {
              final store = Marks.read(context).store;
              store.setTagStatus(
                card.id,
                store.tagStatus(card.id) == CollectStatus.wanted ? CollectStatus.none : CollectStatus.wanted,
              ); // 갖고 싶음 ↔ 없음 (가진 태그는 여기 안 나온다)
            },
          ),
    ];
  }

  CoachTour _tour() => CoachTour('battle', tr('배틀 추천'), [
    CoachStep(Icons.format_list_numbered, tr('순서'), tr('빨리 이기는 조합이 위에 있고 그다음은 많이 쓰러뜨리는 조합이에요.'), card: true),
    CoachStep(Icons.flag_outlined, tr('일반'), tr('가장 높은 등급 상대가 쓰러지면 판이 끝나요.'), card: true),
    CoachStep(Icons.favorite, tr('남은 HP'), tr('하트 숫자는 못 이길 때 상대에게 남는 HP예요.'), card: true),
    CoachStep(Icons.star_border, tr('별'), tr('별을 켜면 등급이 가장 높은 상대만 노려요.')),
    CoachStep(Icons.bar_chart, tr('총피해'), tr('빨간 숫자를 누르면 턴마다 준 피해가 나와요.'), card: true),
    CoachStep(Icons.bedtime, tr('턴 숫자'), tr('숫자는 그 태그가 치는 턴이고 휴식은 한 번도 치지 않는 태그예요.'), card: true),
    CoachStep(Icons.touch_app_outlined, tr('카드'), tr('카드를 누르면 도감 정보와 주는 피해를 보고 가진 장 수도 바꿀 수 있어요.'), card: true),
    CoachStep(Icons.bolt_outlined, tr('휴식 턴'), tr('친 태그는 다음 턴에 쉬고 그다음 턴에 다시 칠 수 있어요.'), card: true),
    CoachStep(Icons.support_outlined, tr('서포트'), tr('서포트는 처음 한 번 그리고 상대를 쓰러뜨릴 때마다 다시 나와요.'), card: true),
    CoachStep(Icons.people_outline, tr('태그 배틀'), tr('태그 배틀에서는 왼쪽이 나이고 오른쪽이 파트너예요.'), card: true),
    CoachStep(Icons.swap_vert, tr('꺾은줄'), tr('파란 줄은 우리가 먼저 치고 빨간 줄은 상대가 먼저 쳐요.'), card: true),
    CoachStep(Icons.looks_3_outlined, tr('주황 숫자'), tr('앞 턴에 못 끝냈을 때 치는 태그예요.'), card: true),
    CoachStep(Icons.gps_off, tr('명중 실패 · 급소'), tr('누르면 남은 턴을 다시 짜 줘요.')),
    CoachStep(Icons.casino_outlined, tr('룰렛 칸'), tr('판 중에 나온 룰렛 칸을 누르면 남은 턴을 다시 짜 줘요.'), card: true),
    CoachStep(Icons.calculate_outlined, tr('피해 숫자'), tr('숫자나 기술을 누르면 왜 이만큼 깎였는지 볼 수 있어요.'), card: true),
    CoachStep(Icons.track_changes, tr('HP 막대'), tr('실제로 깎인 만큼 적으면 계산이 맞춰져요.'), card: true),
    CoachStep(Icons.check_box_outlined, tr('A · B 비교'), tr('네모 두 개를 고르면 두 조합을 나란히 비교할 수 있어요.')),
    CoachStep(Icons.bookmark_border, tr('보유'), tr('구매함에 있는 태그만으로 짜 줘요.')),
    CoachStep(Icons.push_pin_outlined, tr('이번 판'), tr('하트 태그를 누르면 이번 판 추천에 꼭 들어가고 직접 공격해요.'), card: true),
    CoachStep(Icons.auto_awesome_outlined, tr('1회 제한'), tr('메가진화와 다이맥스 그리고 Z기술은 한 판에 한 번만 쓸 수 있어요.'), card: true),
    CoachStep(Icons.info_outline, tr('추정'), tr('피해 계산은 비공식 추정이라 실제와 조금 다를 수 있어요.'), card: true),
  ]);
}

/// 계획 설명 줄 — 이긴 턴 · 쓰러뜨린 수 · 평균 깎은 HP · 우리 기절 · 굉장한 타입 · 없는 태그 (왜? 시트 · 테스트)
List<String> planReasons(MzPlan p, List<MzFighter> foes, {int missing = 0}) {
  final avg = p.dealt * 100;
  final strong = p.team.where((f) => foes.any((foe) => typeMult(f.main.type, foe.types) > 1.05)).length;
  return [
    if (p.winTurn > 0) trf('{n}턴 종료', {'n': '${p.winTurn}'}),
    if (p.sure) tr('룰렛 최소 시 승리'),
    if (p.foesDown > 0)
      trf('상대 {n}마리 기절', {'n': '${p.foesDown}'})
    else
      trf('상대 HP 평균 {p}% 감소', {'p': '${avg.round()}'}),
    if (p.oursDown > 0) trf('우리 {n}마리 기절', {'n': '${p.oursDown}'}) else tr('우리 기절 없음'),
    if (strong > 0) trf('유리 타입 {n}장', {'n': '$strong'}),
    if (missing > 0) trf('미보유 태그 {n}장', {'n': '$missing'}),
  ];
}

/// 서포트: 잘 맞는 순 · 그중 1위(상대가 있을 때) · 지금 쓰는 것 (고른 것 → 1위 → 첫 번째)
({List<TagCard> ranked, TagCard? best, TagCard? card}) supportPick(MzData data, List<MzFighter> foes, String? picked) {
  final supports = data.supports;
  final byId = {for (final s in supports) s.id: s};
  final ranked = [
    for (final (s, _) in rankSupports([
      for (final s in supports)
        if (s.types.isNotEmpty) MzSupport(id: s.id, type: s.types.first),
    ], foes))
      ?byId[s.id],
    for (final s in supports)
      if (s.types.isEmpty) s,
  ];
  final best = foes.isEmpty ? null : ranked.firstOrNull;
  return (ranked: ranked, best: best, card: byId[picked] ?? best ?? supports.firstOrNull);
}

/// RB-0 트레이너 ID (누르면 크게) · 서포트 티켓 그림(누르면 크게) + ▾(바꾸기) — 판 종류 탭과 한 줄
class _TopTools extends StatelessWidget {
  const _TopTools({
    required this.data,
    required this.foes,
    required this.supportId,
    required this.showSupport,
    required this.onSupport,
  });
  final MzData data;
  final List<MzFighter> foes;
  final String? supportId;
  final bool showSupport;
  final ValueChanged<String> onSupport;

  @override
  Widget build(BuildContext context) {
    final (:ranked, :best, :card) = supportPick(data, foes, supportId);
    return ListenableBuilder(
      listenable: MzQrStore.instance,
      builder: (context, _) {
        final id = MzQrStore.instance[mzAccountQr];
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Tile(
              key: const Key('battle-id-qr'),
              tooltip: tr('내 트레이너 ID'),
              width: 40,
              onTap: () =>
                  id == null ? addQrPhoto(context, mzAccountQr) : openQrFull(context, mzAccountQr, tr('내 트레이너 ID')),
              child: id == null
                  ? Icon(Icons.qr_code_2, color: Gp.stageInk, size: 28)
                  : ColoredBox(color: Colors.white, child: CroppedImage(id.bytes, id.box)),
            ),
            if (showSupport && card != null) ...[
              _Tile(
                key: const Key('battle-support'),
                tooltip: card.id == best?.id ? tr('추천 서포트') : tr('서포트'),
                width: 44,
                onTap: () => openTicketFull(context, card),
                child: AppImage(card.image, fit: BoxFit.contain),
              ),
              PopupMenuButton<String>(
                key: const Key('battle-support-pick'),
                tooltip: tr('서포트 변경'),
                padding: EdgeInsets.zero,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  minimumSize: WidgetStatePropertyAll(Size(28, 40)),
                ),
                icon: Icon(Icons.expand_more, color: Gp.stageInk),
                onSelected: onSupport,
                itemBuilder: (_) => [
                  for (final s in ranked)
                    PopupMenuItem(
                      key: ValueKey('battle-support-${s.id}'),
                      value: s.id,
                      child: _TicketItem(s, best: s.id == best?.id),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TicketItem extends StatelessWidget {
  const _TicketItem(this.card, {this.best = false});
  final TagCard card;
  final bool best;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(dimension: 32, child: AppImage(card.image, fit: BoxFit.contain)),
      const SizedBox(width: 6),
      if (card.types.isNotEmpty) ...[typeIcon(card.types.first, size: 14), const SizedBox(width: 4)],
      Expanded(
        child: Text(
          card.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
        ),
      ),
      if (best) Icon(Icons.thumb_up_alt_outlined, size: 14, color: Gp.accent),
    ],
  );
}

/// 작은 그림 칸 (ID · 서포트)
class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.tooltip, required this.onTap, required this.child, this.width = 48});
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(Gp.rSmall),
      child: InkWell(
        borderRadius: BorderRadius.circular(Gp.rSmall),
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: 48,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

/// 섹션 머리 오른쪽 아이콘 한 칸 (40)
class _HeadIcon extends StatelessWidget {
  const _HeadIcon({super.key, required this.tip, required this.icon, required this.onTap, this.color});
  final String tip;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: Gp.iL, color: color ?? Gp.ink),
    onPressed: onTap,
  );
}

/// 둥근 번호 (치는 순서 · 턴)
class _NumDot extends StatelessWidget {
  const _NumDot(this.n);
  final int n;
  static const size = 24.0;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Gp.accent, shape: BoxShape.circle),
    child: Text(
      '$n',
      style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Colors.white),
    ),
  );
}

/// RB-2 상대 칸 ([count] 칸) — 칸 = 상대 고르기, 왼쪽 위 숫자 = 상대가 치는 순서 (누르면 1 · 2 · 3 중 고름)
class _FoeSlots extends StatelessWidget {
  const _FoeSlots({
    super.key,
    required this.count,
    required this.foes,
    required this.order,
    required this.onTap,
    required this.onClear,
    required this.onOrder,
    this.top,
  });

  /// ★ 높은 쪽만 — 노리는 칸 (금색 테두리, 나머지는 흐리게). null = 다 쓰러뜨리기
  final int? top;
  final int count;
  final List<TagCard?> foes;
  final List<int> order;
  final ValueChanged<int> onTap, onClear;

  /// (칸, 새 번호 1부터)
  final void Function(int slot, int n) onOrder;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
    child: TileRow(children: [for (var i = 0; i < count; i++) _slot(i, foes[i])]),
  );

  Widget _slot(int i, TagCard? c) {
    final n = order.indexOf(i);
    return Column(
      children: [
        TagTile(
          tapKey: ValueKey('battle-foe-$i'),
          card: c,
          onTap: () => onTap(i),
          frame: c != null && top == i ? Gp.star : null,
          dim: top != null && top != i,
          corner: c == null ? null : TileClear(key: ValueKey('battle-foe-clear-$i'), onTap: () => onClear(i)),
        ),
        if (c != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (n >= 0 && count > 1)
                  PopupMenuButton<int>(
                    key: ValueKey('battle-foe-order-$i'),
                    tooltip: tr('상대 공격 순서'),
                    padding: EdgeInsets.zero,
                    onSelected: (k) => onOrder(i, k),
                    itemBuilder: (_) => [
                      for (var k = 1; k <= order.length; k++)
                        PopupMenuItem(
                          key: ValueKey('battle-foe-order-$i-$k'),
                          value: k,
                          child: Row(
                            children: [
                              _NumDot(k),
                              const SizedBox(width: 8),
                              Text(trf('{n}번째', {'n': '$k'})),
                            ],
                          ),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                      child: Text(
                        '${n + 1}',
                        style: TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w700, color: Gp.stageInk),
                      ),
                    ),
                  ),
                for (final t in c.types)
                  Padding(padding: const EdgeInsets.only(right: 4), child: typeIcon(t, size: 20)),
              ],
            ),
          ),
      ],
    );
  }
}

/// 점선 + 칸 (고르기)
class _DashSlot extends StatelessWidget {
  const _DashSlot({super.key, required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  // 빈 칸은 앱 전체 한 모양: 회색 바탕 · 테두리 없음 · 회색 + · 글자 없음 (순위 상대 칸과 같게, 2026-12-28)
  Widget build(BuildContext context) => Material(
    color: Gp.soft,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        width: size * 1.2,
        height: size * 0.74,
        child: Icon(Icons.add, color: Gp.muted, size: Gp.iM),
      ),
    ),
  );
}

/// 내 3장 칸 하나 — [auto] = 빈 칸을 채운 태그, [turns] = 치는 턴
typedef _MySlot = ({TagCard? card, bool auto, TagTurns? turns, int? k});

/// RB-5 내 3장 — 비었으면 점선 칸, 고르면 순위 줄과 같은 모양 + 1위와 차이 (길게 누르면 칸 비우기).
/// 1–2장만 고르면 나머지는 채운 태그 (점선 테)
class _MyRow extends StatelessWidget {
  const _MyRow({
    required this.slots,
    required this.plan,
    required this.top,
    required this.selected,
    required this.cmp,
    required this.saved,
    required this.missing,
    required this.onSlot,
    required this.onClear,
    required this.onTap,
    required this.onCheck,
    required this.onSave,
    this.detail,
    this.foot,
  });
  final Widget? detail;

  /// 가로 배열이고 세 칸이 찼을 때 — 작은 칸 줄 없이 큰 그림 하나로 (누르면 그 칸을 바꾼다)
  final List<Widget>? foot;
  final List<_MySlot> slots;
  final MzPlan? plan, top;
  final bool selected, saved;
  final int? cmp;
  final List<bool> missing;
  final ValueChanged<int> onSlot, onClear;
  final VoidCallback onTap, onCheck;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final t = top;
    final gap = p == null || t == null ? '' : joinDot(planGap(p, t));
    return Container(
      key: const Key('battle-my'),
      decoration: BoxDecoration(border: foot == null ? Border(bottom: Gp.bandLine) : null),
      child: InkWell(
        key: const ValueKey('battle-rank-my'),
        onTap: p == null ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gp.gutter, 8, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p != null && foot == null)
                Row(
                  children: [
                    Icon(Icons.person_outline, size: Gp.iM, color: Gp.accent),
                    const SizedBox(width: 4),
                    TotalHit(p, label: false),
                    const SizedBox(width: 10),
                    WinTag(p),
                    const Spacer(),
                    CmpBox(key: const ValueKey('battle-cmp-my'), slot: cmp, onTap: onCheck),
                    IconButton(
                      key: const ValueKey('battle-deck-save-my'),
                      visualDensity: VisualDensity.compact,
                      tooltip: tr('덱에 저장'),
                      icon: Icon(
                        saved ? Icons.bookmark : Icons.bookmark_border,
                        size: Gp.iM,
                        color: saved ? Gp.accent : Gp.muted,
                      ),
                      onPressed: onSave,
                    ),
                  ],
                )
              else
                const SizedBox(height: 6),
              if (foot == null)
                Row(
                  children: [
                    if (p == null) ...[
                      Icon(Icons.person_outline, size: Gp.iM, color: Gp.accent),
                      const SizedBox(width: 10),
                    ],
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      if (slots[i].card case final c?)
                        GestureDetector(
                          key: ValueKey('battle-my-$i'),
                          onTap: () => onSlot(i),
                          onLongPress: slots[i].auto ? null : () => onClear(i),
                          child: slots[i].auto
                              ? CustomPaint(
                                  key: ValueKey('battle-my-auto-$i'),
                                  foregroundPainter: DashPainter(Gp.faint),
                                  child: BattlePic(c, size: 54, missing: missing[i], turns: slots[i].turns),
                                )
                              : BattlePic(c, size: 54, missing: missing[i], turns: slots[i].turns),
                        )
                      else
                        _DashSlot(key: ValueKey('battle-my-$i'), size: 54, onTap: () => onSlot(i)),
                    ],
                  ],
                ),
              if (gap.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    key: const Key('battle-my-gap'),
                    trf('1위보다 {gap}', {'gap': gap}),
                    style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                  ),
                ),
              ?detail,
              if (foot case final f? when p != null)
                PlanFoot(id: 'my', plan: p, cmp: cmp, saved: saved, onCheck: onCheck, onSave: onSave, children: f),
            ],
          ),
        ),
      ),
    );
  }
}

/// RB-7 한 장만 더 — 그림 · 🏳 3 → 2 · 총피해 196 → 245 · ♡
class _UpgradeRow extends StatelessWidget {
  const _UpgradeRow({
    super.key,
    required this.card,
    required this.up,
    required this.liked,
    required this.onLike,
    required this.onTap,
  });
  final VoidCallback onTap;
  final TagCard card;
  final MzUpgrade up;
  final bool liked;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final b = up.base, p = up.plan;
    final faster = p.winTurn > 0 && (b.winTurn == 0 || p.winTurn < b.winTurn);
    final red = TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w700, color: Gp.danger);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, 4, 4),
      child: Row(
        children: [
          BattlePic(card, size: 54, missing: true, onTap: onTap),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                if (faster) ...[
                  Icon(Icons.flag_outlined, size: Gp.iS, color: Gp.danger),
                  const SizedBox(width: 2),
                  Text('${b.winTurn > 0 ? b.winTurn : '–'} → ${p.winTurn}', style: red),
                  const SizedBox(width: 12),
                ],
                Text(
                  '${tr('총피해')} ',
                  style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                ),
                Text('${b.total} → ${p.total}', style: red),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('battle-up-like-${card.tagId}'),
            tooltip: tr('구매 희망'),
            icon: WantIcon(filled: liked, color: liked ? Gp.accent : Gp.muted),
            onPressed: onLike,
          ),
        ],
      ),
    );
  }
}

/// 서포트 확률 글자 (1/3 · 2/4 · 3/5)
String supportLabel(double chance) {
  if (chance <= 0) return '';
  final k = ((3 * chance - 1) / (1 - chance)).round();
  return '${1 + k}/${3 + k}';
}

/// 설정의 고르기 칸 — 아이콘 + 글자, 고르면 파란 테두리 (알약 모양 아님)
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({super.key, required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gp.radius),
          border: Border.all(color: selected ? Gp.accent : Gp.line, width: selected ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? Gp.accent : Gp.muted),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: Gp.t14,
                color: selected ? Gp.ink : Gp.muted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
