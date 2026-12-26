// 도감 쪽 기기 기록 — 베이 부품 · 베이 연결 · 베이 조합 · 덱 · 도감 손으로 켜기 · 메자스타 · 프렌다 태그 (payload 에 넣지 않음)
part of '../user_store.dart';

/// 태그 하트 단계 수
const maxTagHearts = 3;

mixin _AtlasLocal on ChangeNotifier {
  void _changed();
  String _now();

  // 옛 앱에서 기기에만 있던 값 (백업 · 클라우드에 없음)
  final Set<String> bbxOwnedParts = {};
  final Map<String, String> bbxManualMap = {};
  final Set<int> guideManualLit = {};

  /// 베이 조합 만들기(lib/screens/t_bbx_builder_screen.dart)에서 저장한 조합 — 최근 저장한 것부터. 기기에만
  final List<Combo> bbxCombos = [];

  /// 3on3 덱 — comboIds 는 늘 3칸, 빈 칸은 ''. 기기에만
  final List<Deck> bbxDecks = [];

  /// 베이 배틀 기록 (lib/bbx/battle.dart) — 새 판부터. 계정 기기끼리 맞춘다 (device_state bbx_battles)
  final List<BbxBattle> bbxBattles = [];

  /// 구매함 메자스타 태그 · 프렌다 픽 (Gunpula atlas 의 인쇄 id `mz-intl:1-1-001@KR` · 픽 id `frienda:1-1-001`). 기기에만
  final Set<String> tagOwned = {};

  /// 좋아요 태그 · 픽 (같은 id). 상품처럼 한 태그에 상태 하나 — 둘 다 들어 있으면(두 기기에서 따로) 구매함이 이긴다
  final Set<String> tagLiked = {};

  /// 같은 태그를 2장 이상 가졌을 때 장 수 (id → n). 1장이면 안 적는다 — 있고 없고는 [tagOwned] 가 정한다
  final Map<String, int> tagCounts = {};

  /// 지금 못 구하는 태그 (끝난 이벤트 · 안 나오는 탄) — 주인이 손으로 켠다. 인쇄를 가리지 않게 @ 앞 id.
  /// 구매함 · 좋아요와 따로 (좋아하지만 지금은 못 구할 수 있다). 2026-12-13
  final Set<String> tagGone = {};

  /// 위 태그를 도감 · 배틀 추천 · 순위에서 숨길까 (가진 태그는 늘 보인다). 기기에만
  bool tagGoneHidden = false;

  /// 하트 (호감도 1 ~ 3) — 인쇄를 가리지 않게 @ 앞 id → 하트 수. 0 은 안 적는다.
  /// 구매함 · 갖고 싶음과 따로 (가진 태그에도 하트). 하트 모음 · 배틀 추천 「하트」 가 쓴다. 2026-12-26
  final Map<String, int> tagHearts = {};

  /// 하트 수 (0 ~ 3)
  int tagHeart(String id) => tagHearts[mzTagOf(id)] ?? 0;

  /// 하트 단계 안 순서 (작을수록 앞) — 하트 모음에서 끌어 정한다. 없는 태그는 순서 있는 것 뒤 · 번호 순.
  /// 배틀 추천 「하트」 는 같은 하트 수면 이 순서대로. 단계가 바뀌면 지운다. 2026-12-27
  final Map<String, int> tagHeartRank = {};

  void setTagHeart(String id, int n) {
    if (_putHeart(mzTagOf(id), n)) _changed();
  }

  /// 여러 장을 한 번에 (하트 모음 추가 · 도감 여러 장 고르기) — 0 은 하트 빼기
  void setTagHearts(Iterable<String> ids, int n) {
    var any = false;
    for (final id in ids) {
      any = _putHeart(mzTagOf(id), n) || any;
    }
    if (any) _changed();
  }

  /// 되돌리기 — 태그 id → 하트 수 (0 = 없음) 그대로, 순서도
  void restoreTagHearts(Map<String, int> hearts, Map<String, int> ranks) {
    for (final e in hearts.entries) {
      _putHeart(mzTagOf(e.key), e.value);
    }
    for (final e in ranks.entries) {
      tagHeartRank[mzTagOf(e.key)] = e.value;
    }
    _changed();
  }

  bool _putHeart(String key, int n) {
    final v = n.clamp(0, maxTagHearts);
    if (v == (tagHearts[key] ?? 0)) return false;
    v == 0 ? tagHearts.remove(key) : tagHearts[key] = v;
    tagHeartRank.remove(key);
    return true;
  }

  /// 한 단계의 순서를 이 차례로 (태그 id 목록)
  void setTagHeartOrder(List<String> ids) {
    for (final (i, id) in ids.indexed) {
      tagHeartRank[mzTagOf(id)] = i;
    }
    _changed();
  }

  /// 하트 누르기: 1 → 2 → 3 → 없음
  void cycleTagHeart(String id) => setTagHeart(id, (tagHeart(id) + 1) % (maxTagHearts + 1));

  /// 하트 모양 (lib/logic/heart_style.dart 의 id) — null = 아직 안 고름(기본). 한 번 고르면 기본으로 돌려도 'base' 로 적는다:
  /// 값이 빠지면 기기 기록 동기화가 지움으로 보고, 다른 기기에서 고른 모양이 그대로 남아서. 2026-12-27
  String? heartStyle;

  /// 태그마다 따로 고른 하트 모양 (@ 앞 id → 모양 id) — 전체 모양보다 이긴다
  final Map<String, String> heartStyleTags = {};

  /// 내 하트 모양 한 벌 (그리기 · 같이 쓰는 도감에 싣기)
  HeartStyleSet get heartStyles => HeartStyleSet(theme: heartStyle ?? '', tags: heartStyleTags);

  void setHeartStyle(String id) {
    if (!heartStyleIdOk(id) || id == heartStyle) return;
    heartStyle = id;
    _changed();
  }

  /// 이 태그만 따로 — null 이면 전체 모양을 따른다
  void setTagHeartStyle(String id, String? style) {
    final key = mzTagOf(id);
    if (style == null ? heartStyleTags.remove(key) == null : !heartStyleIdOk(style) || heartStyleTags[key] == style) {
      return;
    }
    if (style != null) heartStyleTags[key] = style;
    _changed();
  }

  bool isTagGone(String id) => tagGone.contains(mzTagOf(id));

  /// 숨긴 태그인가 — 켜 두었고, 못 구하고, 어느 지역 인쇄로도 안 가졌을 때
  bool tagHidden(String id) => tagGoneHidden && isTagGone(id) && tagCountAll(mzTagOf(id)) == 0;

  void setTagGone(String id, bool on) {
    if (on ? tagGone.add(mzTagOf(id)) : tagGone.remove(mzTagOf(id))) _changed();
  }

  /// 한꺼번에 (탄 전체 · 되돌리기)
  void setTagsGone(Iterable<String> ids, bool on) {
    var changed = false;
    for (final id in ids) {
      if (on ? tagGone.add(mzTagOf(id)) : tagGone.remove(mzTagOf(id))) changed = true;
    }
    if (changed) _changed();
  }

  void setTagGoneHidden(bool on) {
    if (on == tagGoneHidden) return;
    tagGoneHidden = on;
    _changed();
  }

  /// 가진 장 수 (없으면 0)
  int tagCount(String id) => tagOwned.contains(id) ? (tagCounts[id] ?? 1) : 0;

  /// 같은 태그의 인쇄(한국 · 홍콩 …)를 모두 더한 장 수 — [tagId] = 인쇄 id 의 @ 앞
  int tagCountAll(String tagId) => tagOwned.fold(0, (n, id) => mzTagOf(id) == tagId ? n + tagCount(id) : n);

  /// 장 수 정하기 (0 = 구매함에서 뺌 · 최대 99)
  void setTagCount(String id, int n) {
    final v = n.clamp(0, 99);
    if (v == tagCount(id)) return;
    if (v == 0) return setTagMark(id, owned: false);
    tagOwned.add(id);
    tagLiked.remove(id);
    v > 1 ? tagCounts[id] = v : tagCounts.remove(id);
    _changed();
  }

  void setBbxPart(String partId, bool have) {
    if (have ? bbxOwnedParts.add(partId) : bbxOwnedParts.remove(partId)) _changed();
  }

  /// 태그 · 픽 상태 (구매함 > 좋아요 > 없음) — 상품의 statusOf 와 같은 뜻
  CollectStatus tagStatus(String id) => tagOwned.contains(id)
      ? CollectStatus.owned
      : tagLiked.contains(id)
      ? CollectStatus.wanted
      : CollectStatus.none;

  /// 상태 통째로 (되돌리기). 구매함이면 좋아요에서 빼고, 좋아요면 구매함에서 뺀다
  void setTagStatus(String id, CollectStatus s) {
    final a = s == CollectStatus.owned ? tagOwned.add(id) : tagOwned.remove(id);
    final b = s == CollectStatus.wanted ? tagLiked.add(id) : tagLiked.remove(id);
    final c = s != CollectStatus.owned && tagCounts.remove(id) != null;
    if (a || b || c) _changed();
  }

  /// 상품 Marks.set 과 같은 규칙: owned 가 liked 보다 우선, 끄는 쪽은 그 상태일 때만 지운다
  void setTagMark(String id, {bool? liked, bool? owned}) {
    final now = tagStatus(id);
    var next = now;
    if (liked == true) next = CollectStatus.wanted;
    if (liked == false && now == CollectStatus.wanted) next = CollectStatus.none;
    if (owned == true) next = CollectStatus.owned;
    if (owned == false && now == CollectStatus.owned) next = CollectStatus.none;
    // 같아도 한 번 정리 (두 기기에서 따로 켜 둘 다 든 것 → 하나로)
    setTagStatus(id, next);
  }

  /// 구매함 켜기 · 끄기 (옛 이름 — 테스트 · 동기화 쪽)
  void setTagOwned(String id, bool have) => setTagMark(id, owned: have);

  void setManualLit(int unitId, bool lit) {
    if (lit ? guideManualLit.add(unitId) : guideManualLit.remove(unitId)) _changed();
  }

  // ── 베이 조합 · 덱 ──
  Combo? bbxCombo(String id) => bbxCombos.where((c) => c.id == id).firstOrNull;

  /// 같은 id 가 있으면 그 자리에서 바꾸고, 없으면 맨 앞에 넣는다
  void saveBbxCombo(Combo c) {
    final i = bbxCombos.indexWhere((x) => x.id == c.id);
    i < 0 ? bbxCombos.insert(0, c) : bbxCombos[i] = c;
    _changed();
  }

  void renameBbxCombo(String id, String name) {
    final i = bbxCombos.indexWhere((x) => x.id == id);
    if (i < 0) return;
    final n = name.trim();
    final old = bbxCombos[i];
    // copyWith 는 null 을 "그대로"로 읽어 이름 지우기를 못 한다 → 새로 만든다
    bbxCombos[i] = Combo.fromJson({...old.toJson(), 'nickname': n.isEmpty ? null : n, 'updated_at': _now()})!;
    _changed();
  }

  /// 조합을 지우면 그 조합을 넣은 덱 칸도 비운다
  void deleteBbxCombo(String id) {
    final before = bbxCombos.length;
    bbxCombos.removeWhere((c) => c.id == id);
    if (bbxCombos.length == before) return;
    for (final (i, d) in bbxDecks.indexed) {
      if (d.comboIds.contains(id)) bbxDecks[i] = _withIds(d, [for (final c in d.comboIds) c == id ? '' : c]);
    }
    _changed();
  }

  /// 같은 id 가 있으면 그 자리에서 바꾸고, 없으면 끝에 넣는다
  void saveBbxDeck(Deck d) {
    final i = bbxDecks.indexWhere((x) => x.id == d.id);
    i < 0 ? bbxDecks.add(_deck3(d)) : bbxDecks[i] = _deck3(d);
    _changed();
  }

  void deleteBbxDeck(String id) {
    final before = bbxDecks.length;
    bbxDecks.removeWhere((d) => d.id == id);
    if (bbxDecks.length != before) _changed();
  }

  // ── 베이 배틀 기록 ──
  BbxBattle? bbxBattle(String id) => bbxBattles.where((b) => b.id == id).firstOrNull;

  /// 같은 id 면 고치고, 없으면 시각 순서 자리에 넣는다 (새 판이 앞)
  void saveBbxBattle(BbxBattle b) {
    final stamped = BbxBattle(
      id: b.id,
      at: b.at,
      comboId: b.comboId,
      win: b.win,
      finish: b.finish,
      foe: b.foe.trim(),
      updatedAt: _now(),
    );
    bbxBattles.removeWhere((x) => x.id == b.id);
    final i = bbxBattles.indexWhere((x) => x.at.isBefore(stamped.at));
    i < 0 ? bbxBattles.add(stamped) : bbxBattles.insert(i, stamped);
    _changed();
  }

  /// 지우기 → 지운 판 (되돌리기용)
  BbxBattle? deleteBbxBattle(String id) {
    final b = bbxBattle(id);
    if (b == null) return null;
    bbxBattles.remove(b);
    _changed();
    return b;
  }

  /// 되돌리기: 지우기 전 목록 그대로
  void restoreBbx(List<Combo> combos, List<Deck> decks) {
    bbxCombos
      ..clear()
      ..addAll(combos);
    bbxDecks
      ..clear()
      ..addAll(decks);
    _changed();
  }
}

Deck _withIds(Deck d, List<String> ids) => Deck(id: d.id, name: d.name, rulesProfile: d.rulesProfile, comboIds: ids);

/// 덱 칸은 늘 3개 (모자라면 '' · 넘치면 자름)
Deck _deck3(Deck d) =>
    d.comboIds.length == 3 ? d : _withIds(d, [for (var i = 0; i < 3; i++) i < d.comboIds.length ? d.comboIds[i] : '']);

/// 저장 파일의 guide_manual_lit (숫자 · 숫자 글자) → gget unit_id
Iterable<int> _manualLitFrom(Object? raw) => jList(raw).map((v) => v is num ? v.toInt() : int.tryParse('$v')).nonNulls;
