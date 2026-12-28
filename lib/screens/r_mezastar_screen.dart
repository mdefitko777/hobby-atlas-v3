// 화면 R: 포켓몬 메자스타 · 프렌다 태그 도감 — 지역 · 탄을 고르고, 상품처럼 ♡ 좋아요 · 구매함을 켠다.
//
// ┌──────── 디자인 가이드 대응표: R 태그 도감 ─────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ R-1  │ TagGameCards (CategoryTile)        │ 도감 › 포켓몬 '태그' 줄: MEZASTAR · Frienda 입구 (그림 + 이름만) │ P06 │
// │ R-2  │ UnderlineTab (KR · JP · HK · TW)    │ 메자스타 지역 고르기 — 홈 탭 줄과 같은 작은 글자, 밑줄 없음 │ P04 │
// │ R-3  │ ToolRow [지역 탭 … 🔍][격자 · 목록][필터] │ 홈과 같은 한 줄 — 🔍 를 누르면 탭 자리가 검색창 (✕ = 닫고 지우기) │ P04 · P07 │
// │ R-4  │ 가로 탄 칸 (이름만)                  │ 탄 · 시리즈 고르기 (수 · 진행 막대 없이 — 진행은 칸 표시로) │ P06 │
// │ R-4a │ 탄 머리 오른쪽 ⬇ (_TagListSaveButton) │ 태그 리스트 저장 (공식 그림 · PDF 를 받아 기기에) │ P07 · P09 │
// │ R-4b │ _TagListPreview (그림 맨 위만)       │ 고른 탄의 태그 리스트 미리보기 (아래로 흐려짐) │ P02 · P06 │
// │ R-4c │ _TagListViewer (검은 바탕)           │ 태그 리스트 크게 보기: 세로로 내려 읽기 · 두 손가락 확대 · ⬇ │ P02 · P08 │
// │ R-4d │ 대만 PDF 줄 (문서 아이콘 · ›)         │ 태그 리스트 PDF 를 앱 밖에서 열기        │ P09           │
// │ R-5  │ TagCell 격자 (TierCell, 늘 컬러)     │ 아직 = 그림 그대로 · ♡ = 좋아요 · 리본 + 옅은 민트 테두리 = 구매함 │ P01 · P04 │
// │ R-5b │ 칸 누르기 → 태그 상세 (R-6)           │ 상품 칸과 같음: 누르면 상세              │ P07 · P08     │
// │ R-5c │ FriendaImages (기기에서 공식 페이지)  │ 프렌다 픽 그림: 탄을 열면 받아 7일 보관     │ P02 · P01     │
// │ R-5d │ 칸 위 MarkOverlay (리본 · ♡)        │ 바로 구매함 · 좋아요 → 토스트(되돌리기)   │ P03 · P07     │
// │ R-6  │ 바텀 시트 showTagSheet (칸 · 줄)    │ 태그 상세: 큰 그림 · 이름 · 번호 · 탄 · 등급 │ P07 · P10   │
// │ R-6a │ 시트의 TogglePill 2개 (♡ · 리본)     │ 좋아요 · 구매함 (상품 상세와 같은 버튼)   │ P03 · P07     │
// │ R-6d │ TagCountStepper (− n장 +)          │ 가진 장 수: 0 = 없음 → + 로 구매함, 2장 이상은 배틀 추천에서 그만큼 중복 사용 │ P07 · P01 │
// │ R-6e │ TagStats (여섯 능력치 막대)          │ 메자스타 태그의 배틀 능력치              │ P01           │
// │ R-6b │ 시트 그림 누르기 → openImageViewer  │ 공식 그림 크게 (앞 · 뒤 넘기기, 확대)     │ P02 · P08     │
// │ R-13 │ MzToolRow (r_mezastar_tools)        │ 메자스타 도구: 배틀 추천 · 배틀 기록 · 통계 · QR │ P07 │
// │ R-6c │ 시트 ↗ 공식 페이지 (앱 밖 브라우저)  │ 프렌다 픽 목록 · 태그스타 팝업            │ P09           │
// │ R-7  │ 필터 시트 (전체 · ♡ · 리본 · 아직 없음 · 등급 · 타입) │ 상품 필터와 같은 상태 줄(MineStateLabel) + 네모 체크 칸 │ P04 · P08 │
// │ R-8  │ TagSearchSection (B 검색 결과 위)    │ 검색 탭에서 태그 · 게임 이름 찾기         │ P07 · P06     │
// │ R-8b │ TagRow + TagMarkButtons (♡ · 리본)  │ 목록 · 검색 · 컬렉션 줄의 좋아요 · 구매함  │ P03 · P07     │
// │ R-9  │ LoadingView / ErrorView / EmptyView │ 불러오는 중 · 오류 · 맞는 태그 없음       │ P01 · P09     │
// │ R-10 │ AppBar 오른쪽 ? (HelpButton)       │ 칸 색 · 누르기 · 아이콘 뜻 한 줄씩        │ P10           │
// │ R-11 │ TagCollectionSection (F 컬렉션 안)  │ 좋아요 · 구매함 탭 끝의 "태그 · 픽" 줄    │ P06 · P01     │
// │ R-14 │ 태그 시트 SoftTag 「{이름} 표시」     │ 친구와 같이 쓰는 도감에서 친구가 표시한 칸 (u_books.dart UB-4) │ P01 │
// │ R-15 │ TogglePill · _SetGoneButton · 👁 │ 지금 못 구함: 태그 하나 · 탄 전체 · 숨기기       │ P01 · P04     │
// │ R-12 │ TagEdge (r_tag_edge.dart)           │ 화면 오른쪽 끝 손잡이 → 태그 도감 입구 판 (포켓몬 채널) │ P07 · P06 │
// │ R-12b│ TagEdgeIntroButton (위 줄, 빨간 점)    │ 손잡이 소개: 무엇이 열리는지 · 켜기 / 끄기(→ 설정에서 켠다고 알림). 고르면 사라짐 │ P01 · P10 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 도감 카드 → R(쌓기) → 태그 시트(덮기). 검색 결과 · 컬렉션 줄 → 태그 시트(덮기) → R(쌓기).
// 태그 리스트 미리보기 → 크게 보기(전체 화면 덮기).
// 구매함 = UserStore.tagOwned · 좋아요 = tagLiked (기기 · 계정 기기 기록, payload 밖). 키 = Gunpula atlas 의 인쇄 id · 픽 id.
// 한 태그에 상태 하나 (상품과 같음): 구매함을 켜면 좋아요에서 빠지고, 좋아요를 켜면 구매함에서 빠진다.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../channels.dart' show lineCoverStyles, lineCovers;
import '../data/frienda_images.dart';
import '../data/tag_atlas.dart';
import '../data/user_store.dart' show UserStore;
import '../detail_pane.dart';
import '../l10n/l10n.dart';
import '../level.dart';
import '../logic/mezastar_play.dart' show mzTagOf;
import '../marks.dart';
import '../models.dart' show CollectStatus;
import '../sync/account.dart' show AccountScope;
import '../sync/books_service.dart' show bookKindMezastar;
import '../theme.dart';
import '../widgets.dart';
import 'guide/guide_parts.dart' show guideRowOf, flipGuideRow, guideDirOpen, setGuideDirOpen;
import 'c_channel_screen.dart' show allChannelId;
import 'r_heart_parts.dart' show HeartBulkBar, applyHearts, heartBook;
import 'r_heart_style_screen.dart' show openHeartStyle;
import 'u_social.dart' show FriendAvatar, MyAvatar;
import 'r_mezastar_tools.dart' show MzToolRow;
import 'r_tag_facts.dart';

/// R 열기 (도감 카드 · 검색 결과)
void openTagAtlas(BuildContext context, TagGame game, {String? region, String query = '', String? setId}) =>
    openPage(context, TagAtlasScreen(game: game, region: region, query: query, setId: setId));

/// 태그 수 (게임별) — 데이터를 풀지 않고 id 머리로 센다. 구매함 · 좋아요 모음 어느 쪽이든
int ownedTagCount(Set<String> ids, TagGame game) =>
    ids.where((id) => game == TagGame.frienda ? id.startsWith('frienda:') : id.startsWith('mz-')).length;

/// 좋아요만 (구매함이 이긴다 — 두 기기에서 따로 켜 둘 다 든 것은 구매함)
Set<String> likedOnlyTags(Set<String> liked, Set<String> owned) => liked.difference(owned);

/// 칸 단계 — 상품 도감 칸과 같다 (늘 컬러 · ♡ · 리본)
CellTier tagTier(CollectStatus s) => switch (s) {
  CollectStatus.owned => CellTier.owned,
  CollectStatus.wanted => CellTier.liked,
  CollectStatus.none => CellTier.none,
};

/// 장바구니(갖고 싶음) 누르기 + 토스트(되돌리기). 태그의 ♡ 는 하트(호감도) — [cycleHeart] (2026-12-26)
void toggleTagLike(BuildContext context, TagCard c) {
  final store = Marks.read(context).store;
  final before = store.tagStatus(c.id);
  store.setTagMark(c.id, liked: before != CollectStatus.wanted); // STATE: 좋아요 → 칸 ♡ · 컬렉션 좋아요
  showToast(
    context,
    before == CollectStatus.wanted
        ? tr('갖고 싶음에서 뺐어요')
        : before == CollectStatus.owned
        ? trf('「{name}」 구매함 → 갖고 싶음으로 옮겼어요', {'name': c.name})
        : trf('「{name}」 갖고 싶음', {'name': c.name}),
    onUndo: () => store.setTagStatus(c.id, before),
  );
}

/// 하트 누르기: 1 → 2 → 3 → 없음 (구매함 · 갖고 싶음과 따로). 되돌리기 토스트
void cycleHeart(BuildContext context, TagCard c) {
  final store = Marks.read(context).store;
  final before = store.tagHeart(c.id);
  store.cycleTagHeart(c.id); // STATE: 하트 → 하트 모음 · 배틀 추천 「하트」
  final now = store.tagHeart(c.id);
  showToast(
    context,
    now == 0 ? tr('하트를 뺐어요') : trf('「{name}」 하트 {n}', {'name': c.name, 'n': '$now'}),
    onUndo: () => store.setTagHeart(c.id, before),
  );
}

/// 리본 누르기 + 토스트(되돌리기) — 상품 Marks.toggleOwn 과 같은 말
void toggleTagOwn(BuildContext context, TagCard c) {
  final store = Marks.read(context).store;
  final before = store.tagStatus(c.id);
  final count = store.tagCount(c.id);
  store.setTagMark(c.id, owned: before != CollectStatus.owned); // STATE: 구매함 → 칸 리본 · 수집 수
  showToast(
    context,
    before == CollectStatus.owned ? tr('구매함에서 뺐어요') : trf('「{name}」 구매함에 넣었어요', {'name': c.name}),
    onUndo: () => count > 0 ? store.setTagCount(c.id, count) : store.setTagStatus(c.id, before),
  );
}

/// 태그 id → 나오는 탄들. 레귤러처럼 여러 탄에서 나오는 태그는 한 탄이 끝나도 다른 탄에서 구할 수 있다
Map<String, Set<String>> _setsOfTag(TagBook b) {
  final m = <String, Set<String>>{};
  for (final c in b.cards) {
    if (!c.isSupport) (m[c.tagId] ??= {}).addAll(c.setIds);
  }
  return m;
}

/// 탄 전체가 「지금 못 구함」 인가 — 그 탄에만 있는 태그가 다 켜졌을 때
bool isSetGone(UserStore store, TagBook b, String setId) {
  if (store.tagGone.isEmpty) return false;
  final only = [
    for (final e in _setsOfTag(b).entries)
      if (e.value.length == 1 && e.value.contains(setId)) e.key,
  ];
  return only.isNotEmpty && only.every(store.isTagGone);
}

/// 탄 전체를 지금 못 구함으로 켜고 끄기 + 토스트(되돌리기). 여러 탄에 있는 태그는 그 탄들이 모두 꺼졌을 때만 켠다
void toggleSetGone(BuildContext context, TagBook b, TagSet set) {
  final store = Marks.read(context).store;
  final before = {...store.tagGone};
  final on = !isSetGone(store, b, set.id);
  final sets = _setsOfTag(b);
  if (on) {
    store.setTagsGone([
      for (final e in sets.entries)
        if (e.value.contains(set.id) && e.value.every((s) => s == set.id || isSetGone(store, b, s))) e.key,
    ], true); // STATE: 탄 전체 지금 못 구함
  } else {
    store.setTagsGone([
      for (final e in sets.entries)
        if (e.value.contains(set.id)) e.key,
    ], false);
  }
  final now = {...store.tagGone};
  showToast(
    context,
    on ? trf('「{name}」 지금 못 구함', {'name': set.name}) : tr('지금 못 구함을 껐어요'),
    onUndo: () =>
        on ? store.setTagsGone(now.difference(before), false) : store.setTagsGone(before.difference(now), true),
  );
}

/// 지금 못 구함 단추 — 이 태그만 / 탄 전체를 고른다 (2026-12-13 주인: 1탄은 이제 통째로 못 구한다).
/// 켜진 태그인데 탄 전체가 켜진 것이 아니면 바로 끈다
Future<void> pickTagGone(BuildContext context, TagCard c, TagBook? b) async {
  final store = Marks.read(context).store;
  final on = store.isTagGone(c.id);
  final sets = [
    for (final id in c.setIds)
      if (b?.set(id) case final s? when !on || isSetGone(store, b!, id)) s,
  ];
  if (sets.isEmpty) return toggleTagGone(context, c);
  final pick = await showPickSheet<int>(
    context,
    title: tr('지금 못 구함'),
    values: [-1, for (final (i, _) in sets.indexed) i],
    current: -2,
    label: (i) => i < 0 ? tr('이 태그만') : trf('{name} 전체', {'name': sets[i].name}),
  );
  if (pick == null || !context.mounted) return;
  pick < 0 ? toggleTagGone(context, c) : toggleSetGone(context, b!, sets[pick]);
}

/// 태그 하나 지금 못 구함 켜고 끄기 + 토스트(되돌리기)
void toggleTagGone(BuildContext context, TagCard c) {
  final store = Marks.read(context).store;
  final on = !store.isTagGone(c.id);
  store.setTagGone(c.id, on); // STATE: 지금 못 구함 → 칸 자물쇠 · 숨기기
  showToast(
    context,
    on ? trf('「{name}」 지금 못 구함', {'name': c.name}) : tr('지금 못 구함을 껐어요'),
    onUndo: () => store.setTagGone(c.id, !on),
  );
}

/// R-15 지금 못 구하는 태그 — 칸 오른쪽 아래 자물쇠 시계
class GoneIcon extends StatelessWidget {
  const GoneIcon({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tr('지금 못 구함'),
    child: Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(color: Gp.ink.withValues(alpha: 0.72), shape: BoxShape.circle),
      child: Icon(Icons.lock_clock, size: 13, color: Gp.bg),
    ),
  );
}

/// 그림 왼쪽 아래 「없음」 — 지금 못 구하는 태그면 자물쇠 시계도 (배틀 추천 · 순위)
class MissingTag extends StatelessWidget {
  const MissingTag(this.card, {super.key});
  final TagCard card;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(color: Gp.danger, borderRadius: BorderRadius.circular(Gp.rSmall)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('없음'),
          textScaler: TextScaler.noScaling,
          style: const TextStyle(fontSize: Gp.t11 - 1, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        if (Marks.of(context).store.isTagGone(card.id)) ...[
          const SizedBox(width: 2),
          Icon(Icons.lock_clock, size: 11, color: Colors.white, semanticLabel: tr('지금 못 구함')),
        ],
      ],
    ),
  );
}

/// R-6d 가진 장 수 — [−] n장 [+]. 0장이면 「없음」(빨강)이고 + 를 누르면 구매함에 들어간다.
/// [allPrints] = 다른 지역 인쇄까지 더한 수 (배틀 추천: 같은 태그로 친다). − 는 이 인쇄 먼저, 없으면 다른 인쇄에서 뺀다
class TagCountStepper extends StatelessWidget {
  const TagCountStepper(this.card, {super.key, this.allPrints = false, this.height = 32});
  final TagCard card;
  final bool allPrints;
  final double height;

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store;
    final n = allPrints ? store.tagCountAll(card.tagId) : store.tagCount(card.id);
    void add(int d) {
      var id = card.id;
      if (d < 0 && store.tagCount(id) == 0) {
        id = store.tagOwned.firstWhere((x) => mzTagOf(x) == card.tagId, orElse: () => id);
      }
      final before = store.tagStatus(id), count = store.tagCount(id);
      store.setTagCount(id, count + d); // STATE: 가진 장 수
      // 처음 넣을 때 · 다 뺄 때만 토스트 (장 수만 바꿀 때는 숫자가 바로 보인다)
      if (count + d > 0 && count > 0) return;
      showToast(
        context,
        d > 0 ? trf('「{name}」 구매함에 넣었어요', {'name': card.name}) : tr('구매함에서 뺐어요'),
        onUndo: () => count > 0 ? store.setTagCount(id, count) : store.setTagStatus(id, before),
      );
    }

    Widget button(String key, IconData icon, String tip, VoidCallback? onTap) => Expanded(
      child: Tooltip(
        message: tip,
        child: InkWell(
          key: ValueKey('$key-${card.tagId}'),
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Icon(icon, size: Gp.iS, color: onTap == null ? Gp.faint : Gp.ink),
          ),
        ),
      ),
    );
    return Material(
      color: Gp.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Gp.rSmall),
        side: BorderSide(color: Gp.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          button('tag-count-minus', Icons.remove, tr('한 장 제외'), n > 0 ? () => add(-1) : null),
          Text(
            key: ValueKey('tag-count-${card.tagId}'),
            n > 0 ? trf('{n}장', {'n': '$n'}) : tr('없음'),
            style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: n > 0 ? Gp.own : Gp.danger),
          ),
          button('tag-count-plus', Icons.add, tr('한 장 추가'), n < 99 ? () => add(1) : null),
        ],
      ),
    );
  }
}

/// R-6e 여섯 능력치 막대 (두 칸 × 세 줄)
class TagStats extends StatelessWidget {
  const TagStats(this.battle, {super.key});
  final TagBattle battle;

  @override
  Widget build(BuildContext context) {
    final b = battle;
    Widget cell(String label, int v, Color c) => Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (v / 230).clamp(0.0, 1.0), // 가장 큰 공격이 226
              minHeight: 6,
              color: c,
              backgroundColor: Gp.soft,
            ),
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            '$v',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.ink),
          ),
        ),
      ],
    );
    final rows = [
      (cell('HP', b.hp, Gp.own), cell(tr('스피드'), b.spe, Gp.star)),
      (cell(tr('공격'), b.atk, Gp.danger), cell(tr('방어'), b.def, Gp.accent)),
      (cell(tr('특공'), b.spa, Gp.danger), cell(tr('특방'), b.spd, Gp.accent)),
    ];
    return Column(
      children: [
        for (final (l, r) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: l),
                const SizedBox(width: 14),
                Expanded(child: r),
              ],
            ),
          ),
      ],
    );
  }
}

// ── R-1 입구 카드 ─────────────────────────────────────────────────────────────────

/// R-1 태그 도감 입구 — 분류 칸(CategoryTile) 한 벌: 그림 + 이름만 (숫자 없음)
class TagGameCards extends StatelessWidget {
  const TagGameCards({super.key, this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 0), this.only, this.onPicked});
  final EdgeInsets padding;

  /// 고른 뒤 (태그 도감을 열기 전에) — 오른쪽 끝 손잡이 판이 자기를 닫는다 (r_tag_edge.dart)
  final VoidCallback? onPicked;

  /// 하나만 (검색에서 게임 이름을 썼을 때)
  final TagGame? only;

  @override
  Widget build(BuildContext context) => CategoryGrid(
    padding: padding,
    children: tagGameTiles(context, only: only, onPicked: onPicked),
  );
}

/// 태그 게임 입구 칸들 — [TagGameCards] 와 손잡이 판(베이블레이드 X 칸과 한 격자)이 쓴다
List<Widget> tagGameTiles(BuildContext context, {TagGame? only, VoidCallback? onPicked}) => [
  for (final g in only == null ? TagGame.values : [only])
    CategoryTile(
      image: tagGameCover(g),
      // 다른 분류 칸과 같이: 로고는 그 브랜드 바탕색 위, 그림이 없으면 포켓몬 채널 색 위 아이콘
      style: lineCoverStyles['pokemon']?[g.label],
      color: Gp.channelColor('pokemon'),
      icon: g == TagGame.mezastar ? Icons.style_outlined : Icons.catching_pokemon,
      name: g.label,
      onTap: () {
        onPicked?.call();
        openTagAtlas(context, g); // STATE: 입구 → R 태그 도감
      },
    ),
];

/// 태그 게임 공식 그림 — atlas-groups.json line_covers.pokemon 에 게임 이름(MEZASTAR · Frienda)이 있으면, 없으면 빈 값(아이콘)
String tagGameCover(TagGame g) => lineCovers['pokemon']?[g.label] ?? '';

// ── R-7 필터 ──────────────────────────────────────────────────────────────────────

/// 상태 거르기 — 전체 · 좋아요 · 구매함 · 아직 없음 (상품 필터 MineState 와 같은 순서 · 같은 말)
enum TagMarkFilter {
  any,
  liked,
  owned,
  none;

  MineState get mine => switch (this) {
    any => MineState.any,
    liked => MineState.liked,
    owned => MineState.owned,
    none => MineState.none,
  };

  bool hit(CollectStatus s) => switch (this) {
    any => true,
    liked => s == CollectStatus.wanted,
    owned => s == CollectStatus.owned,
    none => s == CollectStatus.none,
  };
}

/// 포켓몬 세대 (전국 도감 번호) — 0 = 모름
int pokemonGen(int dex) {
  const ends = [151, 251, 386, 493, 649, 721, 809, 905];
  if (dex <= 0) return 0;
  for (final (i, e) in ends.indexed) {
    if (dex <= e) return i + 1;
  }
  return 9;
}

/// 도감 안 필터 (도감은 저장하지 않음 · 배틀 추천은 기기에 남김). 탄 · 세대는 배틀 추천 · 태그 고르기만
/// (2026-12-12 주인: 아직 한국에 안 나온 세대를 쓰지 않게)
class TagFilter {
  TagFilter({
    Set<String>? rarities,
    Set<String>? types,
    this.mark = TagMarkFilter.any,
    Set<String>? sets,
    Set<int>? gens,
    Set<int>? stars,
  }) : rarities = rarities ?? {},
       types = types ?? {},
       sets = sets ?? {},
       gens = gens ?? {},
       stars = stars ?? {};
  final Set<String> rarities;
  final Set<String> types;
  TagMarkFilter mark;

  /// 탄 id (mz-intl:stardust-1) · 포켓몬 세대 1–9
  final Set<String> sets;
  final Set<int> gens;

  /// 별 수 (★2–★6, 2026-12-13 주인)
  final Set<int> stars;

  int get count =>
      rarities.length + types.length + sets.length + gens.length + stars.length + (mark == TagMarkFilter.any ? 0 : 1);

  TagFilter copy() => TagFilter(
    rarities: {...rarities},
    types: {...types},
    mark: mark,
    sets: {...sets},
    gens: {...gens},
    stars: {...stars},
  );

  bool hit(TagCard c, CollectStatus s) =>
      mark.hit(s) &&
      (rarities.isEmpty || rarities.contains(c.rarity)) &&
      (types.isEmpty || c.types.any(types.contains)) &&
      (sets.isEmpty || c.setIds.any(sets.contains)) &&
      (gens.isEmpty || gens.contains(pokemonGen(c.dex))) &&
      (stars.isEmpty || stars.contains(c.grade));

  Map<String, Object?> toJson() => {
    if (rarities.isNotEmpty) 'rarities': [...rarities],
    if (types.isNotEmpty) 'types': [...types],
    if (mark != TagMarkFilter.any) 'mark': mark.name,
    if (sets.isNotEmpty) 'sets': [...sets],
    if (gens.isNotEmpty) 'gens': [...gens],
    if (stars.isNotEmpty) 'stars': [...stars],
  };

  static TagFilter fromJson(Object? raw) {
    final m = raw is Map ? raw : const {};
    Set<String> strs(Object? v) => {if (v is List) ...v.whereType<String>()};
    Set<int> ints(Object? v) => {if (v is List) ...v.whereType<int>()};
    return TagFilter(
      rarities: strs(m['rarities']),
      types: strs(m['types']),
      mark: TagMarkFilter.values.where((v) => v.name == m['mark']).firstOrNull ?? TagMarkFilter.any,
      sets: strs(m['sets']),
      gens: ints(m['gens']),
      stars: ints(m['stars']),
    );
  }
}

Future<TagFilter?> showTagFilter(
  BuildContext context, {
  required List<TagCard> cards,
  required CollectStatus Function(String id) status,
  required TagFilter initial,
  List<TagSet> sets = const [],
  bool gens = false,
}) => showGpSheet<TagFilter>(
  context,
  heightFactor: gpSheetHeight,
  builder: (_) => _TagFilterSheet(cards: cards, status: status, initial: initial, sets: sets, gens: gens),
);

class _TagFilterSheet extends StatefulWidget {
  const _TagFilterSheet({
    required this.cards,
    required this.status,
    required this.initial,
    this.sets = const [],
    this.gens = false,
  });
  final List<TagCard> cards;
  final CollectStatus Function(String id) status;
  final TagFilter initial;

  /// 탄 칸 (비면 안 보임) · 세대 칸을 보일까
  final List<TagSet> sets;
  final bool gens;

  @override
  State<_TagFilterSheet> createState() => _TagFilterSheetState();
}

class _TagFilterSheetState extends State<_TagFilterSheet> {
  late final TagFilter _draft = widget.initial.copy();

  int _hits(TagFilter f) => widget.cards.where((c) => f.hit(c, widget.status(c.id))).length;

  void _toggle(Set<String> s, String v) => setState(() => s.contains(v) ? s.remove(v) : s.add(v));

  @override
  Widget build(BuildContext context) {
    final rarities = {for (final c in widget.cards) c.rarity}.where((r) => r.isNotEmpty).toList()
      ..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final types = [
      for (final t in typeLabels.keys)
        if (widget.cards.any((c) => c.types.contains(t))) t,
    ];
    final sets = [
      for (final t in widget.sets)
        if (widget.cards.any((c) => c.setIds.contains(t.id))) t,
    ];
    final gens = !widget.gens
        ? const <int>[]
        : ({
            for (final c in widget.cards)
              if (pokemonGen(c.dex) > 0) pokemonGen(c.dex),
          }.toList()..sort());
    final stars = {for (final c in widget.cards) ?c.grade}.where((n) => n > 0).toList()..sort();
    final hits = _hits(_draft);
    Widget title(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 0, 8),
      child: Text(
        s,
        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
      ),
    );
    return GpPickSheet(
      title: tr('필터'),
      hits: hits,
      noHitLabel: tr('맞는 태그 없음'),
      onApply: () => Navigator.pop(context, _draft),
      onReset: () => setState(() {
        _draft
          ..rarities.clear()
          ..types.clear()
          ..sets.clear()
          ..gens.clear()
          ..stars.clear()
          ..mark = TagMarkFilter.any;
      }),
      children: [
        SquareSegments<TagMarkFilter>(
          values: TagMarkFilter.values,
          current: _draft.mark,
          child: (v) => MineStateLabel(v.mine), // 상품 필터와 같은 줄
          onPick: (v) => setState(() => _draft.mark = v),
        ),
        if (sets.isNotEmpty) ...[
          title(tr('탄')),
          _SquareChecks(
            values: [for (final t in sets) t.id],
            label: (id) => sets.firstWhere((t) => t.id == id).name,
            selected: _draft.sets,
            count: (id) => widget.cards.where((c) => c.setIds.contains(id)).length,
            onToggle: (id) => _toggle(_draft.sets, id),
          ),
        ],
        if (gens.isNotEmpty) ...[
          title(tr('세대')),
          _SquareChecks(
            values: [for (final g in gens) '$g'],
            label: (g) => trf('{n}세대', {'n': g}),
            selected: {for (final g in _draft.gens) '$g'},
            count: (g) => widget.cards.where((c) => pokemonGen(c.dex) == int.parse(g)).length,
            onToggle: (g) => setState(() {
              final n = int.parse(g);
              _draft.gens.contains(n) ? _draft.gens.remove(n) : _draft.gens.add(n);
            }),
          ),
        ],
        if (stars.isNotEmpty) ...[
          title(tr('별')),
          _SquareChecks(
            key: const Key('tag-filter-stars'),
            values: [for (final n in stars) '$n'],
            label: (n) => '★$n',
            selected: {for (final n in _draft.stars) '$n'},
            count: (n) => widget.cards.where((c) => '${c.grade}' == n).length,
            onToggle: (v) => setState(() {
              final n = int.parse(v);
              _draft.stars.contains(n) ? _draft.stars.remove(n) : _draft.stars.add(n);
            }),
          ),
        ],
        title(tr('등급')),
        _SquareChecks(
          values: rarities,
          label: (r) => tr(rarityLabels[r] ?? r),
          selected: _draft.rarities,
          count: (r) => widget.cards.where((c) => c.rarity == r).length,
          onToggle: (r) => _toggle(_draft.rarities, r),
        ),
        if (types.isNotEmpty) ...[
          title(tr('타입')),
          _SquareChecks(
            values: types,
            label: (t) => tr(typeLabels[t] ?? t),
            icon: (t) => typeIcon(t, size: 16),
            selected: _draft.types,
            count: (t) => widget.cards.where((c) => c.types.contains(t)).length,
            onToggle: (t) => _toggle(_draft.types, t),
          ),
        ],
      ],
    );
  }
}

int _rank(String rarity) {
  final i = rarityOrder.indexOf(rarity);
  return i < 0 ? rarityOrder.length : i;
}

/// 네모 체크 칸 (글자 + 개수) — 여러 개 고름
/// 공식 타입 아이콘 (포켓몬 공식 도감 zukan.pokemon.co.jp 의 SVG — assets/gp/types/<영어 타입>.svg)
Widget typeIcon(String type, {double size = 18}) => SvgPicture.asset(
  'assets/gp/types/${type.toLowerCase()}.svg',
  width: size,
  height: size,
  placeholderBuilder: (_) => SizedBox.square(dimension: size),
);

/// 타입 아이콘의 바탕색 (assets/gp/types 의 그림과 같은 값) — [onWhiteText] 면 흰 글자가 읽히게 밝은 색만 어둡게
Color typeColor(String type, {bool onWhiteText = false}) {
  final c = _typeColors[type.toLowerCase()] ?? const Color(0xFF949495);
  if (!onWhiteText) return c;
  final l = c.computeLuminance();
  return l <= 0.27 ? c : Color.lerp(c, Colors.black, ((l - 0.27) * 0.9).clamp(0.08, 0.4))!;
}

const _typeColors = {
  'bug': Color(0xFF9FA244),
  'dark': Color(0xFF4C4948),
  'dragon': Color(0xFF535CA8),
  'electric': Color(0xFFF6D851),
  'fairy': Color(0xFFDAB4D4),
  'fighting': Color(0xFFE09C40),
  'fire': Color(0xFFE56C3E),
  'flying': Color(0xFFA2C3E7),
  'ghost': Color(0xFF684870),
  'grass': Color(0xFF66A945),
  'ground': Color(0xFF9C7743),
  'ice': Color(0xFF6DC8EB),
  'normal': Color(0xFF949495),
  'poison': Color(0xFF735198),
  'psychic': Color(0xFFDD6B7B),
  'rock': Color(0xFFBFB889),
  'steel': Color(0xFF69A9C7),
  'water': Color(0xFF5185C5),
};

/// 타입 하나 = 공식 아이콘 + 이름
class TypeBadge extends StatelessWidget {
  const TypeBadge(this.type, {super.key});
  final String type;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      typeIcon(type),
      const SizedBox(width: 4),
      Text(
        tr(typeLabels[type] ?? type),
        style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
      ),
    ],
  );
}

class _SquareChecks extends StatelessWidget {
  const _SquareChecks({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.count,
    required this.onToggle,
    this.icon,
  });
  final List<String> values;
  final String Function(String) label;

  /// 칸 앞의 그림 (타입 = 공식 아이콘)
  final Widget Function(String)? icon;
  final Set<String> selected;
  final int Function(String) count;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in values)
        Material(
          color: selected.contains(v) ? Gp.accent.withValues(alpha: 0.12) : Gp.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gp.rSmall),
            side: BorderSide(color: selected.contains(v) ? Gp.accent : Gp.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Gp.rSmall),
            onTap: () => onToggle(v),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[icon!(v), const SizedBox(width: 5)],
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: label(v)),
                        TextSpan(
                          text: ' ${count(v)}',
                          style: TextStyle(fontSize: Gp.t11, color: Gp.faint),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: Gp.t12,
                      fontWeight: selected.contains(v) ? FontWeight.w700 : FontWeight.w400,
                      color: selected.contains(v) ? Gp.accent : Gp.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

// ── R 태그 도감 화면 ───────────────────────────────────────────────────────────────

class TagAtlasScreen extends StatefulWidget {
  const TagAtlasScreen({
    super.key,
    required this.game,
    this.region,
    this.query = '',
    this.setId,
    this.embedded = false,
  });
  final TagGame game;

  /// 도감 탭 안에 바로 (위 줄 없이 — 탭 줄이 로고, 2026-12-28 대개편 §4)
  final bool embedded;

  /// KR · JP · HK · TW (메자스타)
  final String? region;

  /// 처음 검색어 (검색 탭에서 넘어올 때) — 있으면 전체 탄에서 찾는다
  final String query;
  final String? setId;

  @override
  State<TagAtlasScreen> createState() => _TagAtlasScreenState();
}

class _TagAtlasScreenState extends State<TagAtlasScreen> {
  late TagRegion _region = widget.game.regions.firstWhere(
    (r) => r.id == widget.region,
    orElse: () => widget.game.regions.first,
  );
  late Future<TagBook> _future = TagAtlas.book(widget.game, _region);

  /// 고른 탄 (null = 전체). [_setChosen] 이 false 면 처음 값(가장 새 탄 · 검색어가 있으면 전체)
  String? _set;
  bool _setChosen = false;

  late final _ctrl = TextEditingController(text: widget.query);
  late String _query = widget.query.trim();

  /// 🔍 를 눌러 검색창을 펼쳤나 (검색어를 받고 열렸으면 처음부터 펼침)
  late bool _searching = widget.query.trim().isNotEmpty;
  TagFilter _filter = TagFilter();
  bool _list = false;

  /// R-5c 프렌다 그림을 마지막으로 부탁한 탄 (같은 탄은 한 번만)
  String? _imagesFor;

  /// R-5e 여러 장 고르기 (메자스타 · 격자에서 길게 누르기) → 아래 줄로 하트 한 번에. null = 고르기 아님. 2026-12-27
  Set<String>? _picked;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _pickRegion(TagRegion r) {
    if (r.id == _region.id) return;
    setState(() {
      _region = r; // STATE: 지역 → 그 지역 도감 다시 읽기
      _future = TagAtlas.book(widget.game, r);
      _setChosen = false;
      _set = null;
    });
  }

  String? _setOf(TagBook b) {
    if (_setChosen) return _set;
    if (widget.setId != null && b.set(widget.setId!) != null) return widget.setId;
    return _query.isNotEmpty ? null : b.defaultSet;
  }

  /// R-3 지역 KR ▾ (메자스타 4지역) — 작은 탭 줄 맨 왼쪽
  Widget _regionMenu() => PopupMenuButton<TagRegion>(
    key: const ValueKey('tag-region'),
    tooltip: tr('지역'),
    onSelected: _pickRegion,
    itemBuilder: (_) => [
      for (final r in widget.game.regions)
        PopupMenuItem(
          key: ValueKey('tag-region-${r.id}'),
          value: r,
          child: Text('${r.id}  ${tr(r.label)}', style: TextStyle(color: r.id == _region.id ? Gp.accent : Gp.ink)),
        ),
    ],
    child: Container(
      key: ValueKey('tag-region-now-${_region.id}'),
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
      decoration: BoxDecoration(
        border: Border.all(color: Gp.line),
        borderRadius: BorderRadius.circular(Gp.rSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _region.id,
            style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700),
          ),
          Icon(Icons.arrow_drop_down, size: Gp.iS, color: Gp.muted),
        ],
      ),
    ),
  );

  /// 탄 순서 — 본편은 새것부터, 그다음 특별 탄
  List<TagSet> _setOrder(TagBook book) => [
    ...book.sets.where((s) => !s.extra).toList().reversed,
    ...book.sets.where((s) => s.extra),
  ];

  /// 탄 하나의 둥근 단추 둘: 🔒 지금 못 구함 (R-15b) · ⬇ 태그 리스트 저장 (R-4a)
  Widget _setActions(TagBook book, TagSet s) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _RoundAction(
        child: _SetGoneButton(book: book, set: s),
      ),
      if (s.hasList) ...[
        const SizedBox(width: 6),
        _RoundAction(
          child: _TagListSaveButton(key: ValueKey('tag-list-save-${s.id}'), set: s),
        ),
      ],
    ],
  );

  /// 불러오는 중 · 오류일 때도 도감 탭 줄(합친 한 줄)은 남긴다 — 다른 도감으로 갈 길이 없어지지 않게
  Widget _withSlots(Widget child) {
    final slots = widget.embedded ? SideRowSlots.of(context) : null;
    if (slots?.leading == null) return child;
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: 6),
              slots!.leading!,
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: slots.tail),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  Widget _content(UserStore store) => FutureBuilder<TagBook>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return _withSlots(const LoadingView()); // R-9
      if (snap.hasError) {
        return _withSlots(
          ErrorView(
            message: '${snap.error}',
            onRetry: () => setState(() => _future = TagAtlas.book(widget.game, _region)),
          ),
        );
      }
      // R-5c 프렌다 그림이 도착하면 칸을 다시 그린다
      return ListenableBuilder(listenable: FriendaImages.instance, builder: (context, _) => _body(snap.data!, store));
    },
  );

  @override
  Widget build(BuildContext context) {
    final store = Marks.of(context).store; // 좋아요 · 구매함이 바뀌면 다시 그린다
    final picked = _picked;
    if (widget.embedded) {
      // 도감 탭 안: 위 줄 없이 내용 + (하트 고르는 중이면) 아래 하트 줄
      return Column(
        children: [
          Expanded(child: _content(store)),
          if (picked != null)
            HeartBulkBar(
              count: picked.length,
              onPick: (n) {
                applyHearts(context, picked, n);
                setState(() => _picked = null); // STATE: 하트 → 고르기 끝
              },
            ),
        ],
      );
    }
    return PopScope(
      canPop: picked == null,
      onPopInvokedWithResult: (did, _) {
        if (!did) setState(() => _picked = null); // STATE: 뒤로 = 고르기 끝
      },
      child: Scaffold(
        appBar: AppBar(
          leading: picked == null
              ? null
              : IconButton(
                  key: const ValueKey('tag-pick-close'),
                  tooltip: tr('닫기'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _picked = null), // STATE: 고르기 끝
                ),
          // 수집 n / m 은 두지 않는다 (2026-11-20 주인: 도감 화면에 숫자 · 진행 없이 — 칸의 ♡ · 리본으로)
          // 위 줄 = 공식 로고 (+ 메자스타는 지역) — 공통화면2_d.png
          title: picked != null
              ? BarTitle(trf('{n}개', {'n': '${picked.length}'}))
              : LogoBarTitle(
                  image: tagGameCover(widget.game),
                  label: widget.game.label,
                  suffix: widget.game == TagGame.mezastar ? _region.id : '',
                ),
          actions: [
            if (picked == null) HelpButton(tour: tagTour(widget.game.label)),
            const SizedBox(width: 6),
          ], // R-10
        ),
        bottomNavigationBar: picked == null
            ? null
            : HeartBulkBar(
                count: picked.length,
                onPick: (n) {
                  applyHearts(context, picked, n);
                  setState(() => _picked = null); // STATE: 하트 → 고르기 끝
                },
              ),
        body: _content(store),
      ),
    );
  }

  Widget _body(TagBook book, UserStore store) {
    final setId = _setOf(book);
    final images = FriendaImages.instance;
    final raw = book.inSet(setId);
    if (book.game == TagGame.frienda && _imagesFor != (setId ?? '')) {
      _imagesFor = setId ?? '';
      images.ensureFor(raw); // STATE: 이 탄의 공식 페이지 → 그림 (기기 캐시 7일)
    }
    final inSet = [for (final c in raw) images.apply(c)];
    final cards = [
      for (final c in inSet)
        if (c.matches(_query) && _filter.hit(c, store.tagStatus(c.id)) && !store.tagHidden(c.id)) c,
    ];
    final s = setId == null ? null : book.set(setId);
    final bottom = MediaQuery.paddingOf(context).bottom + 32;
    final tools = <Widget>[
      if (!widget.embedded || _searching)
        ToolIcon(
          key: const ValueKey('tag-search-toggle'),
          icon: _searching ? Icons.close : Icons.search,
          tip: _searching ? tr('검색 종료') : tr('검색'),
          onTap: () => setState(() {
            // STATE: 🔍 펼치기 · ✕ 닫고 검색어 지우기
            _searching = !_searching;
            if (!_searching) {
              _ctrl.clear();
              _query = '';
            }
          }),
        ),
      // R-15 못 구하는 태그가 하나라도 있을 때만 — 숨길 것이 없으면 단추도 없다
      if (store.tagGone.any((id) => id.startsWith('frienda:') == (book.game == TagGame.frienda)))
        ToolIcon(
          key: const ValueKey('tag-gone-hide'),
          icon: store.tagGoneHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: store.tagGoneHidden ? Gp.accent : null,
          tip: store.tagGoneHidden ? tr('지금 못 구하는 태그 표시') : tr('지금 못 구하는 태그 숨김'),
          onTap: () => store.setTagGoneHidden(!store.tagGoneHidden), // STATE: 못 구하는 태그 숨기기
        ),
      ViewIconToggle(
        mine: _list,
        onChanged: (v) => setState(() => _list = v), // STATE: 보기 방식
        allIcon: Icons.grid_view_outlined,
        mineIcon: Icons.view_list_outlined,
        allTip: tr('격자'),
        mineTip: tr('목록'),
      ),
      FilterButton(
        count: _filter.count,
        onTap: () async {
          final f = await showTagFilter(context, cards: inSet, status: store.tagStatus, initial: _filter);
          if (f != null) setState(() => _filter = f); // STATE: 필터 → 칸 거르기
        },
      ),
    ];
    final slots = widget.embedded ? SideRowSlots.of(context) : null;
    final searchBar = GpSearchBar(
      controller: _ctrl,
      autofocus: _query.isEmpty,
      hint: tr('이름 · 번호 검색'),
      onChanged: (v) => setState(() => _query = v.trim()), // STATE: 찾기 → 칸 거르기
    );
    final setTabs = SubTabRow(
      // R-4 탄 = 작은 탭 (전체 · 새 탄부터), 맨 왼쪽 지역 KR ▾ (2026-12-28 대개편 §4 — 탄 네모 줄 대신)
      lead: widget.game.regions.length > 1 ? _regionMenu() : null,
      labels: [('', tr('전체')), for (final t in _setOrder(book)) (t.id, t.name)],
      selected: setId ?? '',
      onSelect: (id) => setState(() {
        _setChosen = true; // STATE: 탄 → 그 탄의 칸
        _set = id.isEmpty ? null : id;
      }),
      tail: slots?.tail ?? const [],
    );
    final rest = <Widget>[
      if (widget.game == TagGame.mezastar)
        const SliverToBoxAdapter(
          // R-13 배틀 추천 · 배틀 기록 · 통계 · QR (한국 도감 기준)
          child: MzToolRow(padding: EdgeInsets.fromLTRB(16, 2, 16, 4)),
        ),
      // R-4b 태그 리스트 카드 — 오른쪽 위 둥근 ⬇ 저장 · 🔒 지금 못 구함 (탄 이름 · 날짜 줄은 없앴다, 2026-12-28)
      if (s != null && s.listImages.isNotEmpty)
        SliverToBoxAdapter(
          child: _TagListPreview(set: s, actions: _setActions(book, s)),
        )
      else if (s != null && s.listPdf.isNotEmpty)
        SliverToBoxAdapter(
          child: ListTile(
            // R-4d 대만은 PDF 만 내서 그림 대신 줄 하나 (앱 밖 PDF 보기로)
            key: const ValueKey('tag-list-pdf'),
            dense: true,
            leading: Icon(Icons.description_outlined, size: Gp.iM, color: Gp.muted),
            title: Text(tr('태그 리스트'), style: const TextStyle(fontSize: Gp.t14)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _setActions(book, s),
                Icon(Icons.chevron_right, color: Gp.muted),
              ],
            ),
            onTap: () => _openOutside(context, s.listPdf),
          ),
        )
      else if (s != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gp.gutter, 0, Gp.gutter, 4),
            child: Align(alignment: Alignment.centerRight, child: _setActions(book, s)),
          ),
        ),
      if (cards.isEmpty)
        SliverToBoxAdapter(
          child: EmptyView(
            // R-9 P09
            icon: Icons.search_off,
            message: tr('이 조건의 태그가 없어요'),
            action: setId != null && _query.isNotEmpty
                ? OutlinedButton(
                    onPressed: () => setState(() {
                      _setChosen = true;
                      _set = null;
                    }),
                    child: Text(tr('전체 탄 검색')),
                  )
                : null,
          ),
        )
      else if (_list)
        SliverPadding(
          padding: EdgeInsets.only(bottom: bottom),
          sliver: SliverList.builder(
            itemCount: cards.length,
            itemBuilder: (context, i) {
              final c = cards[i];
              return TagRow(
                // R-8b 상품 줄과 같은 ♡ · 리본
                card: c,
                title: c.name,
                subtitle: joinDot([c.number, tr(c.badge)]), // 지역 이름(local)은 찾기에만
                size: 56,
                onTap: () => showTagSheet(context, c, book: book), // R-6
              );
            },
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 118,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.66,
            ),
            itemCount: cards.length,
            itemBuilder: (context, i) {
              final c = cards[i];
              final picked = _picked;
              return TagCell(
                // R-5 P01
                key: ValueKey('tag-cell-${c.id}'),
                card: c,
                status: store.tagStatus(c.id),
                selected: picked?.contains(c.id),
                onTap: picked != null
                    ? () => setState(() => picked.contains(c.id) ? picked.remove(c.id) : picked.add(c.id))
                    : () => showTagSheet(context, c, book: book), // R-5b → R-6
                onLike: () => toggleTagLike(context, c), // R-5d
                onOwn: () => toggleTagOwn(context, c),
                // R-5e 길게 누르면 여러 장 고르기 (메자스타 — 하트는 메자스타만)
                onLongPress: book.game == TagGame.mezastar && picked == null
                    ? () =>
                          setState(() => _picked = {c.id}) // STATE: 고르기 시작
                    : null,
              );
            },
          ),
        ),
    ];
    // R-4c 가로 = 위 탄 작은 탭 줄 (도감 탭 안이면 맨 앞에 지금 태그 탭 고정), 세로 = 왼쪽 탄 목록 — 맨 앞 탭 · 고른 탄 두 번 누르기
    final key = 'tag:${widget.game.name}';
    if (!guideRowOf(context, key, listen: true) && !_searching) {
      return SideDirectory(
        directoryKey: const ValueKey('tag-set-dir'),
        handleKey: const ValueKey('tag-set-dir-handle'),
        initialOpen: guideDirOpen(context),
        onOpenChanged: (open) => setGuideDirOpen(context, open),
        onFlip: () => flipGuideRow(context, key),
        rows: [
          if (widget.game.regions.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
              child: Align(alignment: Alignment.centerLeft, child: _regionMenu()),
            ),
          SideDirItem(
            key: const ValueKey('sub-tab-'),
            label: tr('전체'),
            selected: setId == null,
            onTap: () => setState(() {
              _setChosen = true; // STATE: 탄 → 그 탄의 칸
              _set = null;
            }),
          ),
          for (final t in _setOrder(book))
            SideDirItem(
              key: ValueKey('sub-tab-${t.id}'),
              label: t.name,
              selected: t.id == setId,
              onTap: () => setState(() {
                _setChosen = true; // STATE: 탄 → 그 탄의 칸
                _set = t.id;
              }),
            ),
        ],
        pane: (context, pane) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: pane.head('', actions: tools)),
            ...rest,
          ],
        ),
      );
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ToolRow(
            // R-2 · R-3 홈과 같은 줄: [탄 탭] … [🔍][격자 · 목록][필터] — 필터는 늘 오른쪽 끝. 🔍 를 누르면 탭 자리가 검색창
            leading: _searching
                ? searchBar
                : slots?.leading == null
                ? setTabs
                : Row(
                    children: [
                      slots!.leading!,
                      Container(width: 1, height: 22, color: Gp.line),
                      const SizedBox(width: 6),
                      Expanded(child: setTabs),
                    ],
                  ),
            tools: tools,
          ),
        ),
        ...rest,
      ],
    );
  }
}

/// 태그 리스트 카드 위 흰 원 단추 (⬇ · 🔒)
class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: Gp.bg,
      shape: BoxShape.circle,
      border: Border.all(color: Gp.line, width: 0.5),
      boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1))],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Center(child: child),
    ),
  );
}

/// R-5 태그 칸 — 상품 도감 칸과 같은 TierCell (늘 컬러): 좋아요 = ♡ · 구매함 = 리본 + 옅은 민트 테두리.
/// [onLike] · [onOwn] 을 주면 칸 위에 상품 칸과 같은 누르는 ♡ · 리본 (R-5d), 없으면 켜진 표시만
class TagCell extends StatelessWidget {
  const TagCell({
    super.key,
    required this.card,
    required this.status,
    required this.onTap,
    this.onLike,
    this.onOwn,
    this.onLongPress,
    this.selected,
    this.friendHeart = 0,
    this.unownedMark = false,
  });
  final TagCard card;
  final CollectStatus status;
  final VoidCallback onTap;
  final VoidCallback? onLike;
  final VoidCallback? onOwn;
  final VoidCallback? onLongPress;

  /// 여러 장 고르기 중 — null 이 아니면 오른쪽 위 동그라미 ✓ (등급 대신), ♡ · 리본 단추 대신 그림만
  final bool? selected;

  /// 같이 쓰는 도감 상대의 하트 (0 = 없음) — 내 하트 아래 흐린 색, 상대 아바타 없이 (칸이 좁다)
  final int friendHeart;

  /// 하트 모음: 구매함이 아니면 오른쪽 아래 장바구니 — 배틀 추천 「하트」 에 안 쓰이는 태그 (2026-12-27)
  final bool unownedMark;

  bool get owned => status == CollectStatus.owned;
  bool get liked => status == CollectStatus.wanted;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected ?? (owned || liked),
    label: '${card.name} ${card.number}',
    child: TierCell(
      image: card.image,
      tier: tagTier(status),
      square: false,
      gap: 4,
      onTap: onTap,
      onLongPress: onLongPress,
      overlays: [
        if (Marks.of(context).store.isTagGone(card.id) && !owned)
          const Positioned(right: 4, bottom: 4, child: GoneIcon()) // R-15 지금 못 구함
        else if (unownedMark && !owned)
          Positioned(
            right: 4,
            bottom: 4,
            child: Tooltip(message: tr('구매함 아님'), child: WantIcon(size: 16)),
          ),
        // 등급은 오른쪽 위 (왼쪽은 리본 · ♡ 자리 — GuideCell 과 같음)
        if (selected case final on?)
          Positioned(right: 4, top: 4, child: _PickDot(on: on))
        else if (card.badge.isNotEmpty)
          Positioned(right: 4, top: 4, child: TagPill(tr(card.badge), filled: true)),
        if (onLike != null && onOwn != null && selected == null)
          Positioned.fill(
            child: MarkOverlay(size: 22, liked: liked, owned: owned, onLike: onLike!, onOwn: onOwn!, want: true),
          )
        else
          tierMarks(tagTier(status)),
      ],
      caption: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (card.game == TagGame.mezastar && Marks.of(context).store.tagHeart(card.id) > 0)
            Center(
              child: HeartLevel(
                Marks.of(context).store.tagHeart(card.id),
                size: 11,
                compact: true,
                tagId: mzTagOf(card.id),
                dex: card.dex,
              ),
            ), // 하트만 (내 모양)
          if (friendHeart > 0)
            Center(
              child: HeartLevel(
                friendHeart,
                size: 11,
                compact: true,
                tagId: mzTagOf(card.id),
                dex: card.dex,
                friend: true,
              ),
            ), // 상대 하트 (그 사람 모양 · 흐리게)
          Text(
            card.number,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: Gp.t11, color: Gp.faint),
          ),
          Text(
            card.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
          ),
        ],
      ),
    ),
  );
}

/// 여러 장 고르기 동그라미 — 고르면 파란 ✓
class _PickDot extends StatelessWidget {
  const _PickDot({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? Gp.accent : Gp.panel,
      border: Border.all(color: on ? Gp.accent : Gp.muted, width: 1.5),
    ),
    child: on ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
  );
}

// ── R-6 태그 시트 ─────────────────────────────────────────────────────────────────

/// 태그 상세 — 큰 그림 · 이름 · 번호 · 탄 · 등급 + 하트 · 갖고 싶음 · 구매함.
/// [onOpenBook] = 검색 · 컬렉션에서 열었을 때 "도감에서 보기"
/// [extra] = 배틀 추천이 아래에 붙이는 것 (기술 · 상대마다 피해)
Future<void> showTagSheet(
  BuildContext context,
  TagCard card, {
  TagBook? book,
  VoidCallback? onOpenBook,
  List<Widget> extra = const [],
}) => showGpSheet<void>(
  context,
  tall: true,
  builder: (_) => _TagSheet(card: card, book: book, onOpenBook: onOpenBook, extra: extra),
);

class _TagSheet extends StatelessWidget {
  const _TagSheet({required this.card, this.book, this.onOpenBook, this.extra = const []});
  final TagCard card;
  final TagBook? book;
  final VoidCallback? onOpenBook;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final status = Marks.of(context).store.tagStatus(card.id); // 바뀌면 시트도 다시 그린다
    final tier = tagTier(status);
    final sets = [for (final id in card.setIds) book?.set(id)?.name ?? id.substring(id.indexOf(':') + 1)];
    final where = card.game == TagGame.mezastar ? '${card.game.label} ${card.region}' : card.game.label;
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // R-6b 앞면 · 뒷면을 나란히 (누르면 크게, 그 면부터)
            SizedBox(
              height: 240,
              child: Row(
                children: [
                  for (final (i, src) in (card.large.isNotEmpty ? card.large : [card.image]).indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        key: i == 0 ? const ValueKey('tag-image') : null,
                        onTap: () => openImageViewer(
                          context,
                          card.large.isNotEmpty ? card.large : [card.image],
                          index: i,
                          label: card.name,
                        ),
                        child: Column(
                          children: [
                            Expanded(child: tierFrame(tier, cellImage(tier, src, null))),
                            if (card.large.length > 1) ...[
                              const SizedBox(height: 4),
                              Text(
                                i == 0 ? tr('앞면') : tr('뒷면'),
                                style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    card.name,
                    style: const TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  card.number,
                  style: TextStyle(fontSize: Gp.t14, color: Gp.muted, fontWeight: FontWeight.w600),
                ),
                if (card.url.isNotEmpty)
                  IconButton(
                    // R-6c
                    tooltip: tr('공식 페이지'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _openOutside(context, card.url),
                    icon: Icon(Icons.open_in_new, size: Gp.iM, color: Gp.muted),
                  ),
              ],
            ),
            if (card.local.isNotEmpty && card.local != card.name && _readable(card.local))
              Text(
                card.local,
                style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                SoftTag(where, color: Gp.ink),
                if (card.badge.isNotEmpty) SoftTag(tr(card.badge), color: Gp.star),
                if (card.supportSet > 0) SoftTag(trf('{n}탄', {'n': '${card.supportSet}'}), color: Gp.ink),
                // UB-4 같이 쓰는 도감에서 친구가 마지막으로 표시한 칸 (u_books.dart)
                if (AccountScope.of(context).books.activeOf(bookKindMezastar) case final b? when b.byFriend(card.id))
                  SoftTag(trf('{name} 표시', {'name': b.friend.name}), color: Gp.channelColor('pokemon')),
                if (card.grade != null && card.rarityLabel.isNotEmpty) SoftTag(tr(card.rarityLabel), color: Gp.star),
                for (final t in card.types) TypeBadge(t),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              joinDot([...sets, ...card.variant.split(' · ').where(_readable)]),
              style: TextStyle(fontSize: Gp.t12, color: Gp.faint),
            ),
            if (card.battle case final b?) ...[const SizedBox(height: 10), TagStats(b), TagFacts(card)],
            const SizedBox(height: 14),
            // R-6h 하트 (호감도) — 누를 때마다 1 → 2 → 3 → 없음. 아이콘 + 글자는 여기서만 (다른 곳은 하트만)
            if (card.game == TagGame.mezastar) ...[_HeartRow(card: card), const SizedBox(height: 8)],
            Row(
              children: [
                Expanded(
                  child: TogglePill(
                    // R-6a 갖고 싶음 · 구매함 (태그의 ♡ 는 하트가 쓴다)
                    key: const ValueKey('tag-want'),
                    label: tr('갖고 싶음'),
                    icon: Icons.shopping_bag_outlined,
                    activeIcon: Icons.shopping_bag,
                    active: status == CollectStatus.wanted,
                    onTap: () => toggleTagLike(context, card),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TogglePill(
                    label: tr('구매함'),
                    icon: Icons.bookmark_add_outlined, // 리본 + = 구매함 (칸 위 리본과 같은 모양)
                    activeIcon: Icons.bookmark_added,
                    color: Gp.own,
                    active: status == CollectStatus.owned,
                    onTap: () => toggleTagOwn(context, card),
                  ),
                ),
              ],
            ),
            if (!card.isSupport && status != CollectStatus.owned) ...[
              const SizedBox(height: 8),
              TogglePill(
                // R-15 (2026-12-13 주인)
                key: const ValueKey('tag-gone'),
                label: tr('지금 못 구함'),
                icon: Icons.lock_clock_outlined,
                activeIcon: Icons.lock_clock,
                color: Gp.ink,
                active: Marks.of(context).store.isTagGone(card.id),
                onTap: () => pickTagGone(context, card, book),
              ),
            ],
            if (card.game == TagGame.mezastar && status == CollectStatus.owned) ...[
              const SizedBox(height: 8),
              TagCountStepper(card, height: 40),
            ],
            ...extra,
            if (onOpenBook != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gp.radius)),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  onOpenBook!();
                },
                icon: const Icon(Icons.grid_view_outlined, size: Gp.iM),
                label: Text(tr('도감')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 앱 밖(브라우저 · PDF 보기)으로 열기
Future<void> _openOutside(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) showToast(context, tr('열지 못했어요'));
}

// ── R-4a~d 태그 리스트 ───────────────────────────────────────────────────────────────
// 메모리: 한국 리스트는 4584×15563 px 한 장이라 원본으로 풀면 약 285 MB(RGBA)다. 그래서 늘 줄여서 푼다 —
// 미리보기는 폭 1024 px · 크게 보기는 폭 1408 px 까지 (AppImage 가 64 px 단위로 올려 풀어도 1080 · 1440 을 넘지 않게).
// 원본은 저장할 때 바이트로만 받고 풀지 않는다.

/// [child] 의 AppImage 가 폭 [maxPx](물리 px)보다 크게 풀지 않게 — AppImage 는 칸 폭 × 화면 배율로 풀어서, 배율을 낮춰 준다
Widget _decodeCap(double maxPx, Widget child) => LayoutBuilder(
  builder: (context, box) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (!box.maxWidth.isFinite || box.maxWidth * dpr <= maxPx) return child;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(devicePixelRatio: maxPx / box.maxWidth),
      child: child,
    );
  },
);

/// R-4b 고른 탄의 태그 리스트 — 그림 맨 위만 보이고 아래로 흐려져 더 있다는 것을 보인다. 홍콩은 앞 · 뒤 나란히. 누르면 R-4c
class _TagListPreview extends StatelessWidget {
  const _TagListPreview({required this.set, this.actions});
  final TagSet set;

  /// 오른쪽 위에 뜨는 둥근 단추들 (⬇ · 🔒)
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Gp.radius);
    Widget tile(String src) => GestureDetector(
      onTap: () => openTagList(context, set),
      child: Container(
        height: 200,
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: Gp.line, width: 0.5),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Gp.soft),
              // 세로로 긴 그림이라 폭에 맞춰 그리고 맨 위만 남긴다 (아래는 잘림)
              OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: _decodeCap(1024, AppImage(src, fit: BoxFit.fitWidth)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Gp.bg.withValues(alpha: 0), Gp.bg],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      key: const ValueKey('tag-list-preview'),
      padding: const EdgeInsets.fromLTRB(Gp.gutter, 4, Gp.gutter, 12),
      child: Stack(
        children: [
          Row(
            children: [
              for (final (i, src) in set.listImages.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: tile(src)),
              ],
            ],
          ),
          if (actions case final a?) Positioned(top: 8, right: 8, child: a),
        ],
      ),
    );
  }
}

/// R-4c 태그 리스트 크게 보기 (상품 · 태그 그림 크게 보기와 같은 검은 바탕)
Future<void> openTagList(BuildContext context, TagSet set) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => _TagListViewer(set: set)));

/// 세로로 긴 그림을 폭에 맞춰 위에서부터 — 손가락으로 내려 읽고 두 손가락으로 5배까지. 홍콩은 앞 · 뒤를 이어서.
/// 옆으로 넘기는 openImageViewer 는 원본 크기로 풀어서(fullSize) 이 그림에는 쓰지 않는다
class _TagListViewer extends StatelessWidget {
  const _TagListViewer({required this.set});
  final TagSet set;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(set.name, style: const TextStyle(fontSize: Gp.t14)),
      actions: [
        _TagListSaveButton(set: set, color: Colors.white),
        const SizedBox(width: 6),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, box) => InteractiveViewer(
        key: const ValueKey('tag-list-viewer'),
        constrained: false, // 화면 높이에 가두지 않고 그림 높이만큼 내려 읽게
        maxScale: 5,
        child: SizedBox(
          width: box.maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, src) in set.listImages.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                _decodeCap(1408, AppImage(src, fit: BoxFit.fitWidth, placeholder: set.name)),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// R-15b 탄 머리의 자물쇠 시계 — 이 탄 전체를 지금 못 구함으로
class _SetGoneButton extends StatelessWidget {
  const _SetGoneButton({required this.book, required this.set});
  final TagBook book;
  final TagSet set;

  @override
  Widget build(BuildContext context) {
    final on = isSetGone(Marks.of(context).store, book, set.id);
    return IconButton(
      key: const ValueKey('tag-set-gone'),
      tooltip: trf('{name} 전체', {'name': '${tr('지금 못 구함')} · ${set.name}'}),
      visualDensity: VisualDensity.compact,
      onPressed: () => toggleSetGone(context, book, set),
      icon: Icon(on ? Icons.lock_clock : Icons.lock_clock_outlined, size: Gp.iM, color: on ? Gp.ink : Gp.muted),
    );
  }
}

/// R-4a 태그 리스트 저장 — 공식 파일을 받아 저장 창으로 (공유 카드 저장과 같은 길). 홍콩은 두 장을 차례로.
/// 받는 동안은 도는 표시 · 다시 눌러도 무시
class _TagListSaveButton extends StatefulWidget {
  const _TagListSaveButton({super.key, required this.set, this.color});
  final TagSet set;
  final Color? color;

  @override
  State<_TagListSaveButton> createState() => _TagListSaveButtonState();
}

class _TagListSaveButtonState extends State<_TagListSaveButton> {
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    final files = tagListFiles(widget.set, '${widget.set.name} 태그리스트');
    if (kIsWeb) {
      // 웹: 공식 사이트가 CORS 를 열지 않아 바이트로 못 받고, saveFile 도 늘 null 을 돌려준다 — 새 탭으로 열어 브라우저에서 저장
      await Future.wait([for (final f in files) launchUrl(Uri.parse(f.url), webOnlyWindowName: '_blank')]);
      return;
    }
    setState(() => _busy = true); // STATE: 받는 중 → 버튼 잠금
    try {
      var saved = false;
      for (final f in files) {
        final bytes = await TagAtlas.download(f.url);
        final uri = await FilePicker.saveFile(fileName: f.name, bytes: bytes, mimeType: f.mime);
        if (uri == null) break; // 저장 창을 닫았다 — 남은 장도 그만
        saved = true;
      }
      if (mounted && saved) showToast(context, tr('저장했어요'));
    } on Object {
      if (mounted) showToast(context, tr('저장하지 못했어요'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Gp.muted;
    return IconButton(
      key: const ValueKey('tag-list-save'),
      tooltip: tr('태그 리스트 저장'),
      visualDensity: VisualDensity.compact,
      onPressed: _busy ? null : _save,
      icon: _busy
          ? SizedBox.square(
              dimension: Gp.iM,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(Icons.download_outlined, size: Gp.iM, color: color),
    );
  }
}

// ── R-8b 태그 줄 (목록 보기 · 검색 · 컬렉션) ─────────────────────────────────────────────

/// 줄 오른쪽 하트 · 장바구니 · 리본 — 상품 줄의 KitMarkButtons 와 같은 모양 (켜짐 = 채운 색, 꺼짐 = 회색 테두리)
class TagMarkButtons extends StatelessWidget {
  const TagMarkButtons({super.key, required this.card});
  final TagCard card;

  @override
  Widget build(BuildContext context) {
    final s = Marks.of(context).store.tagStatus(card.id);
    final liked = s == CollectStatus.wanted;
    final owned = s == CollectStatus.owned;
    final hearts = Marks.of(context).store.tagHeart(card.id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (card.game == TagGame.mezastar)
          IconButton(
            tooltip: tr('하트'),
            visualDensity: VisualDensity.compact,
            onPressed: () => cycleHeart(context, card),
            icon: hearts == 0
                ? Icon(Icons.favorite_border, size: Gp.iM, color: Gp.muted)
                : HeartLevel(hearts, size: Gp.iS, compact: true, tagId: mzTagOf(card.id), dex: card.dex),
          ),
        IconButton(
          tooltip: tr('갖고 싶음'),
          visualDensity: VisualDensity.compact,
          onPressed: () => toggleTagLike(context, card),
          icon: WantIcon(filled: liked, size: Gp.iM, color: liked ? Gp.accent : Gp.muted),
        ),
        IconButton(
          tooltip: tr('구매함'),
          visualDensity: VisualDensity.compact,
          onPressed: () => toggleTagOwn(context, card),
          icon: OwnedIcon(filled: owned, size: Gp.iM, color: owned ? Gp.own : Gp.muted),
        ),
      ],
    );
  }
}

/// 태그 한 줄 — 그림 · 이름 · 부제 + 오른쪽 ♡ · 리본. 누르면 [onTap] (보통 태그 상세)
class TagRow extends StatelessWidget {
  const TagRow({
    super.key,
    required this.card,
    required this.title,
    required this.onTap,
    this.subtitle = '',
    this.size = 48,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
  });
  final TagCard card;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double size;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ThumbRow(
    image: card.image,
    title: title,
    subtitle: subtitle,
    size: size,
    padding: padding,
    onTap: onTap,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (Marks.of(context).store.isTagGone(card.id) && !Marks.of(context).store.tagOwned.contains(card.id))
          const GoneIcon(),
        TagMarkButtons(card: card),
      ],
    ),
  );
}

/// 검색 · 컬렉션 줄의 부제: 게임(지역) · 탄 · 등급
String _tagWhere(TagCard c, TagBook? b) => joinDot([
  c.game == TagGame.mezastar ? '${c.game.label} ${c.region}' : c.game.label,
  c.setIds.isEmpty ? '' : (b?.set(c.setIds.first)?.name ?? ''),
  tr(c.badge),
]);

/// 이 카드가 든 도감 (게임 · 지역이 같은 것)
TagBook? _bookOf(List<TagBook> books, TagCard c) =>
    books.where((b) => b.game == c.game && b.region.id == c.region).firstOrNull;

/// 검색 · 컬렉션 줄 누르기 → 태그 상세 (+ 도감에서 보기)
void _openTagFrom(BuildContext context, TagCard c, TagBook? b) => showTagSheet(
  context,
  c,
  book: b,
  onOpenBook: () => openTagAtlas(context, c.game, region: c.region, query: c.number),
);

/// 태그 · 픽 상자 (둥근 판 + 머리 줄 "태그 · 픽  n개") — 검색 결과 · 컬렉션이 같은 모양
class _TagBox extends StatelessWidget {
  const _TagBox({required this.count, required this.children});
  final String count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
    decoration: BoxDecoration(
      color: Gp.panel,
      borderRadius: BorderRadius.circular(Gp.rLarge),
      border: Border.all(color: Gp.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
          child: Row(
            children: [
              Icon(Icons.style_outlined, size: Gp.iM, color: Gp.accent),
              const SizedBox(width: 6),
              Text(tr('태그 · 픽'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(
                count,
                style: TextStyle(color: Gp.faint, fontSize: Gp.t12),
              ),
            ],
          ),
        ),
        ...children,
      ],
    ),
  );
}

// ── R-8 검색 탭의 태그 결과 ─────────────────────────────────────────────────────────

/// B 검색 결과 위: 게임 이름(메자스타 · 프렌다 …)을 쓰면 입구 카드, 태그 이름 · 번호가 맞으면 태그 줄.
/// [tags] = false 면 입구 카드만 (포켓몬이 아닌 채널에서 찾는 중)
class TagSearchSection extends StatefulWidget {
  const TagSearchSection({super.key, required this.query, this.tags = true});
  final String query;
  final bool tags;

  @override
  State<TagSearchSection> createState() => _TagSearchSectionState();
}

class _TagSearchSectionState extends State<TagSearchSection> {
  Future<List<TagBook>>? _books;
  bool _more = false;
  bool _empty = false;
  String _lastQuery = '';

  static const _few = 5;

  @override
  Widget build(BuildContext context) {
    final q = widget.query.trim();
    if (q != _lastQuery) {
      _lastQuery = q;
      _more = false;
      if (_empty) _books = null; // 아직 못 받았으면 다음 검색어에서 다시
    }
    if (q.isEmpty) return const SizedBox.shrink();
    final game = gameInQuery(q);
    if (!widget.tags) return game == null ? const SizedBox.shrink() : TagGameCards(only: game.$1);
    _books ??= TagAtlas.all(); // 검색어를 처음 쓸 때 한 번 읽는다
    return FutureBuilder<List<TagBook>>(
      future: _books,
      builder: (context, snap) {
        final books = snap.data ?? const <TagBook>[];
        _empty = snap.connectionState == ConnectionState.done && books.isEmpty;
        final hits = searchTags(books, q, limit: 40);
        if (game == null && hits.isEmpty) return const SizedBox.shrink();
        final shown = _more ? hits : hits.take(_few).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (game != null) TagGameCards(only: game.$1),
            if (hits.isNotEmpty)
              _TagBox(
                count: trf('{n}개', {'n': '${hits.length}${hits.length >= 40 ? '+' : ''}'}),
                children: [
                  for (final c in shown.map(FriendaImages.instance.apply))
                    TagRow(
                      // R-8b
                      card: c,
                      title: '${c.name}  ${c.number}',
                      subtitle: _tagWhere(c, _bookOf(books, c)),
                      onTap: () => _openTagFrom(context, c, _bookOf(books, c)),
                    ),
                  if (hits.length > _few && !_more)
                    TextButton(
                      onPressed: () => setState(() => _more = true), // STATE: 태그 결과 더 보기
                      child: Text(trf('나머지 {n}개', {'n': hits.length - _few}), style: const TextStyle(fontSize: Gp.t12)),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

// ── R-11 컬렉션 탭의 태그 ──────────────────────────────────────────────────────────

/// F 컬렉션 좋아요 · 구매함 탭 끝: 내 태그 · 픽 줄 (검색 결과와 같은 상자 · 같은 줄).
/// [owned] = 구매함 탭(아니면 좋아요 탭) · [query] = 컬렉션 찾기 글자 · [channel] = 고른 채널 (전체 · 포켓몬만 보인다).
/// 없으면 아무것도 그리지 않는다. 최근에 켠 것부터
class TagCollectionSection extends StatefulWidget {
  const TagCollectionSection({super.key, required this.owned, this.query = '', this.channel = allChannelId});
  final bool owned;
  final String query;
  final String channel;

  /// 태그가 들어갈 채널인가 (전체 · 포켓몬)
  static bool showsIn(String channel) => channel == allChannelId || channel == 'pokemon';

  @override
  State<TagCollectionSection> createState() => _TagCollectionSectionState();
}

class _TagCollectionSectionState extends State<TagCollectionSection> {
  Future<List<TagBook>>? _books;
  bool _more = false;

  static const _few = 10;

  @override
  Widget build(BuildContext context) {
    if (!TagCollectionSection.showsIn(widget.channel)) return const SizedBox.shrink();
    final store = Marks.of(context).store;
    final ids = widget.owned ? store.tagOwned : likedOnlyTags(store.tagLiked, store.tagOwned);
    if (ids.isEmpty) return const SizedBox.shrink();
    _books ??= TagAtlas.all(); // 내 태그가 있을 때만 한 번 읽는다
    return FutureBuilder<List<TagBook>>(
      future: _books,
      builder: (context, snap) {
        final books = snap.data ?? const <TagBook>[];
        final byId = {
          for (final b in books)
            for (final c in b.cards) c.id: c,
        };
        final q = widget.query.trim();
        final cards = [
          for (final id in ids.toList().reversed) // 나중에 켠 것부터
            if (byId[id] case final c? when c.matches(q)) FriendaImages.instance.apply(c),
        ];
        if (cards.isEmpty) return const SizedBox.shrink();
        final shown = _more ? cards : cards.take(_few).toList();
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _TagBox(
            count: trf('{n}개', {'n': cards.length}),
            children: [
              for (final c in shown)
                TagRow(
                  // R-8b
                  card: c,
                  title: '${c.name}  ${c.number}',
                  subtitle: _tagWhere(c, _bookOf(books, c)),
                  onTap: () => _openTagFrom(context, c, _bookOf(books, c)),
                ),
              if (cards.length > _few && !_more)
                TextButton(
                  onPressed: () => setState(() => _more = true), // STATE: 컬렉션 태그 더 보기
                  child: Text(trf('나머지 {n}개', {'n': cards.length - _few}), style: const TextStyle(fontSize: Gp.t12)),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// R-10 태그 도감 안내 — 칸 색 (상품 도감 칸과 같은 그림) · 누르기 · 찾기 줄 아이콘 · 지갑 · 한 판 기록
CoachTour tagTour(String title) => CoachTour('tag-atlas', title, [
  CoachStep.widget(tierHelpCell(CellTier.none), tr('칸 그림'), tr('칸 그림은 늘 컬러이고 표시로 모은 정도를 알 수 있어요.')),
  CoachStep(Icons.bookmark_add_outlined, tr('칸 리본'), tr('칸 왼쪽 위 리본을 눌러 구매함을 켜고 끌 수 있어요.'), color: Gp.own),
  CoachStep(Icons.favorite_border, tr('칸 하트'), tr('칸 왼쪽 아래 하트를 눌러 좋아요를 켜고 끌 수 있어요.'), color: Gp.accent),
  CoachStep(Icons.touch_app_outlined, tr('칸'), tr('칸을 누르면 태그 정보를 크게 볼 수 있어요.'), card: true),
  CoachStep(Icons.lock_clock, tr('자물쇠 시계'), tr('지금은 구할 수 없는 태그예요.'), card: true),
  CoachStep(Icons.visibility_outlined, tr('눈'), tr('지금 구할 수 없는 태그를 보이거나 숨길 수 있어요.')),
  CoachStep(Icons.zoom_out_map, tr('큰 그림'), tr('상세에서 그림을 누르면 앞뒤를 크게 볼 수 있어요.'), card: true),
  CoachStep(Icons.open_in_new, tr('공식 페이지'), tr('공식 페이지를 브라우저로 열 수 있어요.')),
  CoachStep(Icons.download_outlined, tr('태그 리스트'), tr('탄 이름 옆 화살표로 태그 리스트를 저장할 수 있어요.')),
  CoachStep(Icons.tune, tr('필터'), tr('별과 등급 그리고 타입으로 태그를 줄여 보세요.')),
  CoachStep(Icons.grid_view_outlined, tr('격자 · 목록'), tr('태그를 격자나 목록으로 볼 수 있어요.')),
  CoachStep(Icons.account_balance_wallet_outlined, tr('지갑'), tr('태그의 QR을 찍어 지갑에 모아 둘 수 있어요.')),
  CoachStep(Icons.edit_note, tr('한 판 기록'), tr('한 판이 끝나면 쓴 태그와 결과를 적어 보세요.')),
]);

/// 지금 화면 언어로 읽히는 이름인가 — 데이터에 일본어(가나 · 한자)뿐인 변형 · 그림 · 지역 이름은 감춘다
/// (한국어 화면에 가나 · 한자 없음, 중국어 화면에 가나 · 한글 없음 — docs/writing/data-names.md 태그 변형)
bool _readable(String s) => !(L10n.isZh ? _notZh : _notKo).hasMatch(s);
final _notKo = RegExp(r'[\u3040-\u30ff\u3400-\u9fff]');
final _notZh = RegExp(r'[\u3040-\u30ff\uac00-\ud7a3]');

/// R-6h 하트 줄 — ♥♥♡ + 「하트」. 누를 때마다 1 → 2 → 3 → 없음
class _HeartRow extends StatelessWidget {
  const _HeartRow({required this.card});
  final TagCard card;

  @override
  Widget build(BuildContext context) {
    final n = Marks.of(context).store.tagHeart(card.id);
    // 같이 쓰는 도감 상대 하트 — 보기만, 아바타 + 흐린 하트 (2026-12-27)
    final book = heartBook(context);
    final theirs = book?.friendHearts?[mzTagOf(card.id)] ?? 0;
    final mine = _mine(context, n, book != null);
    if (book == null) return mine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        mine,
        Semantics(
          label: '${book.friend.name} ${trf('하트 {n}', {'n': '$theirs'})}',
          child: ExcludeSemantics(
            child: Padding(
              key: const ValueKey('tag-heart-friend'),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                children: [
                  FriendAvatar(handle: book.friend.handle, name: book.friend.name, size: 24),
                  const SizedBox(width: 10),
                  HeartLevel(theirs, size: 18, tagId: mzTagOf(card.id), dex: card.dex, friend: true),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _mine(BuildContext context, int n, bool shared) {
    final own = Marks.of(context).store.heartStyleTags.containsKey(mzTagOf(card.id));
    return Row(
      children: [
        Expanded(child: _cycle(context, n, shared)),
        // 이 태그만 하트 모양 — 따로 골랐으면 파란 아이콘 (2026-12-27)
        IconButton(
          key: const ValueKey('tag-heart-style'),
          tooltip: tr('하트 모양'),
          icon: Icon(Icons.palette_outlined, color: own ? Gp.accent : Gp.muted),
          onPressed: () => openHeartStyle(context, tag: card),
        ),
      ],
    );
  }

  Widget _cycle(BuildContext context, int n, bool shared) {
    return Semantics(
      button: true,
      label: trf('하트 {n}', {'n': '$n'}),
      child: InkWell(
        key: const ValueKey('tag-heart'),
        borderRadius: BorderRadius.circular(Gp.radius),
        onTap: () => cycleHeart(context, card),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Gp.radius),
            border: Border.all(color: n > 0 ? Gp.accent : Gp.line),
          ),
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (shared) ...[const MyAvatar(size: 24, ringWidth: 1.5), const SizedBox(width: 10)],
                HeartLevel(n, size: 20, tagId: mzTagOf(card.id), dex: card.dex),
                const SizedBox(width: 10),
                Text(
                  tr('하트'),
                  style: TextStyle(fontSize: Gp.t14, color: n > 0 ? Gp.accent : Gp.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
