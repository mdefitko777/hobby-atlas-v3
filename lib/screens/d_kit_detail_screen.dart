// 화면 D: 상품 상세 — 공식 사진 · 정가 · 정확한 버전 · 출처, 그리고 좋아요/구매함
//
// ┌──────── 디자인 가이드 대응표: D 상품 상세 ─────────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명                     │ 비즈니스 명칭(한글)                    │ 원칙(P번호)   │
// │ D-1  │ RaisedCircleButton(‹)              │ 뒤로 (보던 화면 그대로)                 │ P03           │
// │ D-2  │ PageView + 점 표시                 │ 공식 사진 (여러 장 넘기기)              │ P02 · P08     │
// │ D-2b │ 사진 누르기 → openImageViewer       │ 크게 보기 (확대 · 넘기기)               │ P02 · P08     │
// │ D-2c │ SoftTag "참고 그림 · 같은 기체"       │ 공식 사진이 없는 상품 — 같은 기체 상품 사진  │ P02 · P09     │
// │ D-2d │ BrokenImages.keep                  │ 열리지 않는 사진은 빼기 (장 · 점 함께)    │ P09           │
// │ D-4  │ 제목 (일본어 이름은 공식 정보 시트) │ 상품명 (공식 사이트 검색용 원문)        │ P02           │
// │ D-5  │ Text(₩ · ¥) + 발매일 + 한정 표시     │ 한국 · 일본 정가 · 발매 · 한정/PB        │ P02 · P01     │
// │ D-5i │ 둘째 정가 줄 + ↗ (짝 상품만)          │ 같은 바코드의 다른 나라 정가 · 각 가게 페이지 │ P02 · P10   │
// │ D-5a │ 세 칸 Row(_Cell) 정가 아래          │ 시세 · 조립 설명서 · 내 것 (2026-12-28 대개편) │ P08 · P07 │
// │ D-5b │ ChipButton(show_chart) → 바텀 시트 │ 국내 시세 찾아보기 (시세는 이 한 곳에만 · ↗ 는 공식 · 바깥 링크만) │ P01 · P08 │
// │ D-5c │ 구매함: 적었으면 MyRecordRow, 아니면 칩 → 적는 시트 (d_my_record.dart) │ 내 기록: 구매가 · 구매일 · 보관 장소 · 메모 │ P01 · P03 │
// │ D-5d │ KitPhotoStrip (T-8)                │ 구매함이면 이 상품의 내 사진 + 넣기       │ P07           │
// │ D-5e │ 리본 · ♡ 아이콘 + @아이디              │ 이 상품을 가진 · 좋아요한 친구 (선물 · 겹침) │ P01 · P07   │
// │ D-5g │ 적었으면 PreorderRow, 아니면 칩 → 예약 시트 · 📥 도착 │ 예약: 가게 · 낸 돈 · 결제 · 도착 예정 → 구매함으로 │ P01 · P03 │
// │ D-5h │ SoftTag 재판매 + 재판매 줄(날짜 · ↗)  │ 재판매(再販) 소식 (restocks.json, 없으면 숨김) │ P01 · P10   │
// │ D-6  │ 하단 고정 바: ♡ 좋아요 · 리본 구매함 ×n │ 좋아요 · 구매함 (따로 켜고 끔, 앱 전체 한 벌) · 켜진 쪽에 수량 │ P03 · P04 │
// │ D-7  │ 버튼 길게 → − n + 시트 · n>1 이면 같은 줄 │ 수량 (1–99): 좋아요 = 갖고 싶은 수 · 구매함 = 보유 수 │ P03 · P01 │
// │ D-8  │ 가로 스크롤 요약 줄 → 바텀 시트       │ 공식 정보 (요약 → 전체 표)              │ P08 · P06     │
// │ D-9  │ 시세 시트: 모은 시세 없음 · 플랫폼 3칸 │ 국내 시세 찾아보기 (Gunpula 에 시세 없음) │ P01 · P08   │
// │ D-10 │ 가로 ProductTile (이름 두 줄)        │ 같은 작품의 다른 상품                   │ P06           │
// │ D-11 │ 세로 사진 목록                      │ 상품 상세 (공식 사진 전부)              │ P02           │
// │ D-12 │ TextButton → reportDataIssue 시트   │ 정보 오류 제보 → GitHub 이슈(미리 채움)  │ P05 · P09     │
// │ D-13 │ LayoutBuilder ≥720dp                │ 넓은 화면: 사진 왼쪽 · 정보 오른쪽      │ 적응형        │
// │ D-14 │ 하단 고정 바 왼쪽: 복사 · 공식        │ 상품명 복사 · 공식 상품 페이지(출처)    │ P07 · P10     │
// │ D-15 │ 오른쪽 위 ? (뒤로 맞은편, 떠 있는 원) │ 아이콘 뜻 한 줄씩 (♡ · 리본 · 수량 · 제보) │ P10        │
// │ D-16 │ _GuideLink 줄 (기체 그림 · 이름 ›)    │ 도감에서 보기 → 그 작품 도감의 기체 시트   │ P07 · P06     │
// │ D-18 │ 오른쪽 위 공유 (떠 있는 원)           │ 이 상품 링크 보내기 → 앱이 있으면 상세로   │ P07           │
// │ D-17 │ _Cell 조립 설명서 (세 칸 가운데)       │ 공식 조립 설명서 → X 화면 (있는 상품만)   │ P10 · P07     │
// │ D-19 │ _Cell 내 것 → MyKitScreen            │ 내 기록 · 예약 · 내 사진 · 친구 (없으면 점선 + 칸) │ P01 · P07 │
// └──────────────────────────────────────────────────────────────────────────────────┘
// 전환: 홈 · 검색 · 설명 후보 · 바코드에서 쌓기(push, 오른쪽에서). 공식 정보 · 시세 · 내 기록 → 덮기(바텀 시트).
// 좋아요 · 구매함은 화면 아래에 고정 — 길게 내려 읽어도 바로 누를 수 있다 (쇼핑 앱 상세와 같은 위치).
// 왜 이렇게: 내부 코드(GUNDAM_MERCH) · "보완 필요" · 수정 폼은 보이지 않게 — 정가 · 버전 · 출처만, 고칠 것은 "제보" 한 줄로.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../logic/data_labels.dart';
import '../logic/friends.dart';
import '../logic/kit_link.dart';
import '../logic/kit_rules.dart' show kitCellLine, kitPrice, kitWorkTitle, shopUrl;
import '../logic/market.dart';
import '../logic/restock.dart';
import '../marks.dart';
import '../detail_pane.dart';
import '../channels.dart';
import '../l10n/l10n.dart';
import '../data/catalog.dart';
import '../sync/account.dart';
import '../data/user_store.dart';
import '../models.dart';
import '../report.dart';
import '../theme.dart';
import '../widgets.dart';
import 'd_my_record.dart';
import 'guide/guide_search.dart' show openUnitInGuide;
import 't_photo_screen.dart' show KitPhotoStrip;
import 'v_share_sheet.dart' show openKitShare;
import 'x_manual_screen.dart' show openManual;

/// 상품 상세 열기 — 폰: 오른쪽에서 밀려 들어옴 / 넓은 화면: 오른쪽 칸 (detail_pane.dart)
/// [list] 를 주면 그 목록 안에서 좌우로 밀어 이전 · 다음 상품 (최근 추가 · 좋아요 · 검색 결과 …)
/// 한국 · 일본 짝 중 내 기록(좋아요 · 구매함)이 다른 쪽에 있으면 그쪽 상세를 연다 — 수량 · 구매가 · 예약 · 사진이
/// 그 id 에 붙어 있어서 (lib/marks.dart holderId)
void openKitDetail(BuildContext context, Kit kit, {Loaders loaders = const Loaders(), List<Kit> list = const []}) {
  final holder = Marks.maybeRead(context)?.holderId(kit) ?? kit.id;
  if (holder != kit.id) {
    if (Catalog.instance.byId[holder] case final h?) {
      list = [for (final k in list) k.id == kit.id ? h : k];
      kit = h;
    }
  }
  final i = list.indexWhere((k) => k.id == kit.id);
  openPage(
    context,
    i < 0 || list.length < 2
        ? KitDetailScreen(kit: kit, loaders: loaders)
        : KitPager(kits: list, index: i, loaders: loaders),
    id: kit.id,
  );
}

/// 상세를 좌우로 넘기기 — 사진 넘기기(안쪽)는 사진 위에서, 상품 넘기기는 사진 밖에서
class KitPager extends StatefulWidget {
  const KitPager({super.key, required this.kits, required this.index, this.loaders = const Loaders()});
  final List<Kit> kits;
  final int index;
  final Loaders loaders;

  @override
  State<KitPager> createState() => _KitPagerState();
}

class _KitPagerState extends State<KitPager> {
  late final _controller = PageController(initialPage: widget.index);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _controller,
    itemCount: widget.kits.length,
    itemBuilder: (context, i) =>
        KitDetailScreen(key: ValueKey(widget.kits[i].id), kit: widget.kits[i], loaders: widget.loaders),
  );
}

/// 상세 정가 한 줄: 이름(한국 정가) · 짧은 이름(한국) · ₩ · ¥ 값 · 그 나라 가게 주소 · 테스트 열쇠(kr · jp)
typedef _PriceLine = ({String label, String short, String price, String url, String key});

/// 넓은 화면 기준 (사진 왼쪽 · 정보 오른쪽)
const detailWideBreakpoint = 720.0;

class KitDetailScreen extends StatefulWidget {
  const KitDetailScreen({super.key, required this.kit, this.loaders = const Loaders()});

  final Kit kit;
  final Loaders loaders;

  @override
  State<KitDetailScreen> createState() => _KitDetailScreenState();
}

class _KitDetailScreenState extends State<KitDetailScreen> {
  // 좋아요 · 구매함은 따로 켜고 끈다 (둘 다 켤 수 있음)
  // 앱 전체 한 벌(Marks)에서 읽고 바꾼다 — 홈 카드 · 컬렉션과 같이 바뀜
  bool get _wanted => Marks.of(context).liked(k);
  bool get _owned => Marks.of(context).owned(k);
  late final Future<List<Kit>> _related = widget.loaders.kits([widget.kit.franchiseId]);

  Kit get k => widget.kit;

  /// 사진 아래로 내려갔나 — 그러면 뒤로 · 공유 · ? 뒤에 바탕 띠를 깐다 (글자가 단추 밑으로 지나가 겹치던 것, 2026-12-25)
  final _scrolled = ValueNotifier(false);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  /// D-5h 이 상품의 재판매 소식 (파일이 없으면 빈 목록 → 칸 숨김)
  List<RestockEvent> _restocks = const [];

  @override
  void initState() {
    super.initState();
    // 최근 본 상품 (홈 맨 아래 줄) — 그리는 중에 알리지 않게 다음 프레임에
    WidgetsBinding.instance.addPostFrameCallback((_) => UserStore.instance.markViewed(widget.kit.id));
    widget.loaders.restocks().then((r) {
      if (mounted && r.of(k.id).isNotEmpty) setState(() => _restocks = r.of(k.id)); // STATE: 재판매 소식 → 꼬리표 · 줄
    }, onError: (Object _) {});
  }

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) showToast(context, tr('열지 못했어요'));
  }

  /// D-9 국내 시세 자세히 (바텀 시트) — 시세는 이 한 곳에서만 보여 준다
  void _openMarket() {
    showGpSheet<void>(
      context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(tr('국내 시세'), padding: const EdgeInsets.fromLTRB(0, 0, 0, 12)),
              _MarketCard(onOpen: _external),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleWanted() => Marks.read(context).toggleLike(context, k); // STATE: 좋아요 (앱 전체)

  void _toggleOwned() => Marks.read(context).toggleOwn(context, k); // STATE: 구매함 (앱 전체)

  void _copy(String text, String what) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(context, trf('{what} 복사했어요', {'what': what}));
  }

  /// 공식 상품 페이지 · 국내 시세 검색을 브라우저로. [url] 을 주면 그 주소 (짝 상품의 다른 나라 가게)
  Future<void> _external(String where, {String? url}) async {
    url ??= where == '공식 상품 페이지'
        ? k.officialUrl
        : marketSearchUrl(where, marketSearchName(nameKo: k.nameKo, nameJa: k.nameJa));
    if (url.isEmpty) {
      showToast(context, tr('공식 페이지 주소가 없는 상품이에요'));
      return;
    }
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) showToast(context, trf('{where} 열지 못했어요', {'where': tr(where)}));
  }

  /// D-5 · D-5i 정가 줄 — 그 나라 돈 그대로 (₩ 한국 · ¥ 일본, 환산하지 않음). 상품 나라의 정가가 먼저 크게.
  /// 짝 상품(같은 바코드)은 둘째 나라 정가도 작게, 줄마다 ↗ 로 그 나라 가게 페이지
  List<_PriceLine> get _priceLines {
    final twin = Catalog.instance.byId[k.twinId];
    final jp = k.region == 'jp';
    // 두 나라 출처 상품(both)은 제 주소 안에 두 나라 가게가 다 있다
    final krSide = jp ? twin : k;
    final jpSide = jp || k.region == 'both' ? k : twin;
    final lines = [
      if (k.priceKrw case final w?)
        (
          label: '한국 정가',
          short: '한국',
          price: wonSign(w),
          url: krSide == null ? '' : shopUrl(krSide, kr: true),
          key: 'kr',
        ),
      if (k.priceJpy case final p?)
        (label: '일본 정가', short: '일본', price: yen(p), url: jpSide == null ? '' : shopUrl(jpSide, kr: false), key: 'jp'),
    ];
    if (lines.isEmpty) {
      return [(label: k.region == 'kr' ? '한국 정가' : '일본 정가', short: '', price: tr('가격 미정'), url: '', key: '')];
    }
    return jp ? lines.reversed.toList() : lines;
  }

  /// D-12 정보 오류 제보 — 무엇이 틀렸나 고르고 GitHub 이슈로 (lib/report.dart)
  Future<void> _report() => reportDataIssue(context, kit: k);

  /// D-7 수량 (좋아요 · 구매함일 때) — 한 번 누를 때마다 저장 (동기화 · 컬렉션 합계)
  void _setQty(int q) => Marks.read(context).store.setQuantity(k.id, q); // STATE: 수량 (UserStore → Marks 다시 그림)

  /// D-7 아래 버튼 길게 누르기 → 수량 시트. 늘 보이던 수량 줄은 거의 1 이라 빼고(2026-11-20), 2 개 이상일 때만 화면에 둔다
  void _openQty() {
    Feedback.forLongPress(context);
    showGpSheet<void>(
      context,
      builder: (_) => _QtySheet(kitId: k.id, owned: _owned, onChanged: _setQty),
    );
  }

  /// 공식 정보 (요약 줄과 바텀 시트가 같은 목록을 쓴다)
  List<(String, String)> get _specs => [
    (tr('판매'), k.pb ? tr('PB 한정') : (k.limited ? tr('한정') : tr('일반 판매'))),
    (tr('채널'), tr(channelOf(k.franchiseId).label)),
    (tr(kitWorkTitle([k])), k.seriesLabel),
    (tr('라인'), dataLabel(k.line)),
    (tr('종류'), dataLabel(k.type)),
    (tr('스케일'), k.scale),
    (tr('발매'), dateDot(k.date)),
    (tr('정가'), kitPrice(k)),
    (tr('브랜드'), k.brands.map(tr).join(' · ')),
    if (k.pbOpens.isNotEmpty || k.pbCloses.isNotEmpty)
      (tr('PB 예약 기간'), '${dateDot(k.pbOpens)} – ${dateDot(k.pbCloses)}'),
    (tr('일본어 이름'), k.nameJa), // 제목 아래 줄 대신 여기 (복사 · 시세 찾기는 그대로 nameJa)
    (tr('바코드'), k.jan),
  ].where((e) => e.$2.isNotEmpty).toList();

  void _openSpecs() {
    showGpSheet<void>(
      // D-8 덮기
      context,
      tall: true,
      builder: (context) => _SpecSheet(specs: _specs),
    );
  }

  List<String> get _images => k.gallery.isEmpty ? [k.image] : k.gallery;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: _BottomActions(
        // D-6 · D-7 · D-14
        wanted: _wanted,
        owned: _owned,
        qty: Marks.of(context).store.quantityOf(k.id),
        onWanted: _toggleWanted,
        onOwned: _toggleOwned,
        onQty: _openQty,
        onCopy: () => _copy(k.name, tr('상품명')),
        onOfficial: () => _external('공식 상품 페이지'),
      ),
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= detailWideBreakpoint; // D-13
          // D-2 · D-2b · D-2c · D-2d (예고 상품 소개 J-8 과 같은 사진 넘기기)
          final gallery = ImagePager(images: _images, label: dataLabel(k.line), reference: k.imageRef);
          final info = _info(context);
          return Stack(
            children: [
              NotificationListener<ScrollUpdateNotification>(
                onNotification: (n) {
                  if (n.depth == 0 && n.metrics.axis == Axis.vertical) _scrolled.value = n.metrics.pixels > 24;
                  return false;
                },
                child: wide ? _wideBody(box, gallery, info) : _narrowBody(gallery, info),
              ),
              // 내려간 뒤에는 단추 뒤에 바탕 띠 (사진 위에서는 투명)
              ValueListenableBuilder<bool>(
                valueListenable: _scrolled,
                builder: (context, on, _) => IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: on ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Gp.bg,
                        border: Border(bottom: BorderSide(color: Gp.line)),
                      ),
                      child: SafeArea(bottom: false, child: const SizedBox(height: 56, width: double.infinity)),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: IconButton(
                    // D-1 P03 — 떠 있는 원 없이 납작하게 (2026-12-23 주인)
                    tooltip: tr('뒤로'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.arrow_back_ios_new, size: Gp.iM, color: Gp.ink),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        IconButton(
                          // D-18 P07
                          key: const ValueKey('share-kit'),
                          tooltip: tr('공유'),
                          onPressed: _share,
                          icon: Icon(Icons.share_outlined, size: Gp.iM, color: Gp.ink),
                        ),
                        HelpButton(tour: detailTour, color: Gp.ink), // D-15
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// D-13 넓은 칸: 왼쪽 사진 · 오른쪽 정보
  Widget _wideBody(BoxConstraints box, Widget gallery, List<Widget> info) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ColoredBox(
          color: Gp.panel,
          child: SafeArea(child: Center(child: gallery)),
        ),
      ),
      SizedBox(
        width: (box.maxWidth * 0.46).clamp(360.0, 560.0),
        child: ListView(padding: const EdgeInsets.only(top: 56), children: info),
      ),
    ],
  );

  /// 좁은 칸: 사진 아래로 정보
  Widget _narrowBody(Widget gallery, List<Widget> info) => ListView(
    padding: EdgeInsets.zero,
    children: [
      ColoredBox(
        color: Gp.panel,
        child: SafeArea(bottom: false, child: gallery),
      ),
      ...info,
    ],
  );

  /// D-18 상품 카드 (사진 + QR) — 시트에서 공유 · 저장 · 링크만 보내기 (2026-12-15)
  Future<void> _share() => openKitShare(context, k, onLink: _shareLink, loaders: widget.loaders);

  /// 이 상품 링크 보내기 — 받은 사람이 Hobby Atlas 가 있으면 이 상세로, 없으면 Gunpula 웹에서
  Future<void> _shareLink() async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: kitShareText(name: k.name, kitId: k.id),
          subject: k.name,
        ),
      );
    } on Object {
      if (mounted) showToast(context, tr('공유하지 못했어요'));
    }
  }

  /// ↗ 그 나라 가게의 상품 페이지 (주소가 없으면 자리만)
  Widget _shopLink(_PriceLine p) => p.url.isEmpty
      ? const SizedBox(width: 8)
      : InkWell(
          key: ValueKey('price-link-${p.key}'),
          borderRadius: BorderRadius.circular(Gp.rSmall),
          onTap: () => _external('공식 상품 페이지', url: p.url),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(Icons.north_east, size: Gp.iS, color: Gp.muted, semanticLabel: tr('공식 상품 페이지')),
          ),
        );

  List<Widget> _info(BuildContext context) {
    final hasPreorder = Marks.of(context).store.preorderOf(k.id) != null;
    final qty = Marks.of(context).store.quantityOf(k.id);
    final prices = _priceLines;
    final record = myRecordOf(Marks.of(context).store, k); // D-5c
    return [
      // 기본 정보: 이름 → 정가 → 시세 한 줄
      SectionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              k.name, // D-4 P02
              style: const TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w600, height: 1.3),
            ),
            const SizedBox(height: 14),
            // 정가 = ₩ · ¥ 기호, 내 구매가 · 시세 = "…원" (섞여 보여도 무엇인지 알게)
            Text(
              tr(prices.first.label),
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
            const SizedBox(height: 2),
            // 좁은 화면에서는 다음 줄로 넘어가게 (Wrap)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      prices.first.price, // D-5 P02
                      style: const TextStyle(fontSize: Gp.t24, fontWeight: FontWeight.w700),
                    ),
                    if (prices.length > 1) _shopLink(prices.first),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    trf('발매 {date}', {'date': dateDot(k.date)}),
                    style: TextStyle(color: Gp.muted, fontSize: Gp.t12),
                  ),
                ),
                if (k.limited) TagPill(tr('한정'), strong: true),
                if (k.pb) const TagPill('PB', strong: true),
                if (_restocks.any((e) => !e.quiet)) SoftTag(tr('재판매'), color: Gp.resale), // D-5h
              ],
            ),
            // D-5i 짝 상품의 다른 나라 정가 (한국 상품이면 "일본 ¥1,650 ↗")
            for (final p in prices.skip(1))
              Row(
                children: [
                  Text(
                    '${tr(p.short)} ${p.price}',
                    style: TextStyle(fontSize: Gp.t14, color: Gp.muted),
                  ),
                  _shopLink(p),
                ],
              ),
            const SizedBox(height: 14),
            // D-5a 세 칸: 시세 · 조립 설명서 · 내 것 (2026-12-28 대개편 §14 — 상품 상세에는 상품 이야기만,
            // 내 기록 · 예약 · 내 사진 · 친구는 「내 것」 안으로)
            Row(
              key: const ValueKey('detail-chips'),
              children: [
                Expanded(
                  child: _Cell(
                    key: const ValueKey('chip-market'),
                    icon: marketIcon,
                    label: tr('시세'),
                    onTap: _openMarket, // D-5b
                  ),
                ),
                if (k.manualId > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Cell(
                      key: const ValueKey('manual-link'),
                      icon: Icons.menu_book_outlined,
                      label: tr('조립 설명서'),
                      onTap: () => openManual(context, id: k.manualId, kitName: k.name), // D-17
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Expanded(
                  child: _Cell(
                    key: const ValueKey('detail-mine'),
                    icon: Icons.inventory_2_outlined,
                    label: tr('내 것'),
                    dot: hasPreorder || hasMyRecord(record),
                    onTap: () => openPage(context, MyKitScreen(kit: k)), // D-19
                  ),
                ),
              ],
            ),
            // D-7 1 개면 아래 버튼의 ×1 로 충분 — 2 개 이상일 때만 줄로 (길게 누르기를 몰라도 고칠 수 있게)
            if ((_owned || _wanted) && qty > 1) ...[
              const SizedBox(height: 8),
              _QtyRow(owned: _owned, qty: qty, onChanged: _setQty),
            ],
            if (_restocks.isNotEmpty) _RestockList(events: _restocks, onOpen: _openUrl), // D-5h
          ],
        ),
      ),
      // 공식 정보: 가로 요약 줄 → 누르면 전체 표
      SectionPanel(
        padding: EdgeInsets.zero,
        child: _SpecStrip(specs: _specs, onTap: _openSpecs), // D-8 P08
      ),
      if (k.franchiseId == 'gundam') _GuideLink(kit: k, loaders: widget.loaders), // D-16
      // 같은 작품의 다른 상품
      SectionPanel(
        padding: const EdgeInsets.only(bottom: 18),
        child: FutureBuilder<List<Kit>>(
          future: _related,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(height: 120, child: LoadingView()); // P01
            }
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(tr('관련 상품을 불러오지 못했어요'), style: TextStyle(color: Gp.muted)),
              );
            }
            // 이 상품 · 그 짝(같은 상품의 다른 나라 쪽)은 빼고
            bool other(Kit r) => r.id != k.id && r.id != k.twinId;
            final same = snap.data!.where((r) => other(r) && r.series == k.series).toList();
            final rest = same.isNotEmpty ? same : snap.data!.where(other).toList();
            if (rest.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(same.isNotEmpty ? tr('같은 작품의 다른 상품') : tr('같은 채널의 다른 상품')), // D-10 P06
                SizedBox(
                  height: productTileHeight(context, 148, subtitle: true), // 사진 + 이름 두 줄 + 가격
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Gp.gutter),
                    itemCount: rest.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) => ProductTile(
                      image: rest[i].image,
                      title: rest[i].name,
                      subtitle: kitCellLine(rest[i]),
                      imageWidth: 148,
                      onTap: () => openKitDetail(context, rest[i], loaders: widget.loaders),
                      marks: QuickMarks(kit: rest[i]),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      // 상품 상세: 공식 사진을 세로로 전부
      SectionPanel(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(tr('상품 상세')), // D-11 P02
            for (final img in _images)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Gp.radius),
                  child: AppImage(img, fit: BoxFit.fitWidth, placeholder: dataLabel(k.line)),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        child: Center(
          child: TextButton.icon(
            onPressed: _report, // D-12 P09
            icon: Icon(Icons.flag_outlined, size: Gp.iM, color: Gp.muted),
            label: Text(tr('정보 오류 제보'), style: TextStyle(color: Gp.muted)),
          ),
        ),
      ),
    ];
  }
}

/// D-8 공식 정보 요약 줄 — 아이콘 + (값 / 이름) 칸들이 가로로 넘어가고, 누르면 전체 표
class _SpecStrip extends StatelessWidget {
  const _SpecStrip({required this.specs, required this.onTap});
  final List<(String, String)> specs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 72,
        child: Row(
          children: [
            Padding(
              padding: EdgeInsets.only(left: 16, right: 6),
              child: Icon(Icons.assignment_outlined, size: Gp.iM, color: Gp.ink),
            ),
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: specs.length,
                separatorBuilder: (_, _) => const VerticalDivider(width: 1, indent: 18, endIndent: 18),
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(specs[i].$2, style: const TextStyle(fontSize: Gp.t14)),
                      const SizedBox(height: 3),
                      Text(
                        specs[i].$1,
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(right: 10),
              child: Icon(Icons.chevron_right, color: Gp.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// D-8 공식 정보 전체 (바텀 시트): 위 4칸은 회색 카드 2열, 나머지는 줄
class _SpecSheet extends StatelessWidget {
  const _SpecSheet({required this.specs});
  final List<(String, String)> specs;

  @override
  Widget build(BuildContext context) {
    final top = specs.take(4).toList();
    final rest = specs.skip(4).toList();
    Widget cell((String, String) e) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            e.$1,
            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
          ),
          const SizedBox(height: 6),
          Text(e.$2, style: const TextStyle(fontSize: Gp.t14)),
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                tr('공식 정보'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: Gp.t19, fontWeight: FontWeight.w600),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(color: Gp.soft, borderRadius: BorderRadius.circular(Gp.radius)),
              child: Column(
                children: [
                  for (var r = 0; r < top.length; r += 2)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cell(top[r])),
                          const VerticalDivider(width: 1, indent: 12, endIndent: 12),
                          Expanded(child: r + 1 < top.length ? cell(top[r + 1]) : const SizedBox()),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final e in rest)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(e.$1, style: TextStyle(color: Gp.muted)),
                    ),
                    Expanded(
                      child: Text(e.$2, style: const TextStyle(fontSize: Gp.t14)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// D-9 시세 카드 — Gunpula 는 국내 시세를 모으지 않는다 → 그렇다고 말하고 플랫폼 3칸(상품명 검색)으로
class _MarketCard extends StatelessWidget {
  const _MarketCard({required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.info_outline, size: Gp.iS, color: Gp.faint),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                tr('모은 시세가 없어요. 상품명으로 찾아보세요.'), // P09
                style: TextStyle(color: Gp.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        IntrinsicHeight(
          child: Row(
            children: [
              for (final (i, p) in marketPlatforms.indexed) ...[
                if (i > 0) const VerticalDivider(width: 1, indent: 12, endIndent: 12),
                Expanded(
                  child: InkWell(
                    onTap: () => onOpen(p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            tr(p), // p 는 시세 검색 주소를 고르는 값 — 보이는 곳에서만 번역
                            style: const TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.north_east, size: Gp.iXS, color: Gp.muted),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// D-7 − n + (1–99) — 화면 줄과 길게 누르기 시트가 같이 쓴다
class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.qty, required this.onChanged});
  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String tip, int to) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: to < 1 || to > 99 ? null : () => onChanged(to),
      icon: Icon(icon, size: Gp.iM),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        step(Icons.remove, tr('하나 제외'), qty - 1),
        SizedBox(
          width: 28,
          child: Text(
            '$qty',
            key: const ValueKey('kit-qty'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: Gp.t16, fontWeight: FontWeight.w600),
          ),
        ),
        step(Icons.add, tr('하나 더'), qty + 1),
      ],
    );
  }
}

/// D-7 수량 줄 (2 개 이상일 때만): 보유 수 · 갖고 싶은 수 + − n +
class _QtyRow extends StatelessWidget {
  const _QtyRow({required this.owned, required this.qty, required this.onChanged});
  final bool owned;
  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('qty-row'),
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gp.radius),
        border: Border.all(color: Gp.line),
      ),
      child: Row(
        children: [
          Text(
            owned ? tr('보유 수') : tr('갖고 싶은 수'),
            style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
          ),
          const Spacer(),
          _QtyStepper(qty: qty, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// D-7 수량 시트 (아래 버튼 길게 누르기) — 누를 때마다 시트 안 숫자도 바뀌게 Marks 를 직접 읽는다
class _QtySheet extends StatelessWidget {
  const _QtySheet({required this.kitId, required this.owned, required this.onChanged});
  final String kitId;
  final bool owned;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      key: const ValueKey('qty-sheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionHeader(owned ? tr('보유 수') : tr('갖고 싶은 수'), padding: const EdgeInsets.fromLTRB(0, 0, 0, 8)),
          _QtyStepper(qty: Marks.of(context).store.quantityOf(kitId), onChanged: onChanged),
        ],
      ),
    ),
  );
}

/// D-6 · D-7 · D-14 하단 고정 바 — 왼쪽: 복사 · 공식 / 오른쪽: 좋아요 · 구매함 (켜진 쪽 ×n, 길게 누르면 수량)
class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.wanted,
    required this.owned,
    required this.qty,
    required this.onWanted,
    required this.onOwned,
    required this.onQty,
    required this.onCopy,
    required this.onOfficial,
  });

  final bool wanted;
  final bool owned;
  final int qty;
  final VoidCallback onWanted;
  final VoidCallback onOwned;
  final VoidCallback onQty;
  final VoidCallback onCopy;
  final VoidCallback onOfficial;

  @override
  Widget build(BuildContext context) {
    Widget small(IconData icon, String label, VoidCallback onTap) => InkResponse(
      onTap: onTap,
      radius: 28,
      child: SizedBox(
        width: 52,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: Gp.iM, color: Gp.ink),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
            ),
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Gp.panel,
        border: Border(top: BorderSide(color: Gp.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                small(Icons.content_copy_rounded, tr('복사'), onCopy), // P07
                small(Icons.north_east, tr('공식'), onOfficial), // P10 출처
                const SizedBox(width: 6),
                // 켜진 쪽만 길게 누르기 — 꺼진 쪽은 수량이 없다 (한 상품에 상태는 하나).
                // 꺼진 쪽도 빈 길게 누르기를 둔다: 없으면 길게 눌렀다 뗀 것이 누르기로 잡혀 상태가 바뀐다
                Expanded(
                  child: GestureDetector(
                    key: const ValueKey('detail-like'),
                    onLongPress: wanted ? onQty : () {},
                    child: TogglePill(
                      // P03
                      label: wanted ? trf('좋아요 ×{n}', {'n': qty}) : tr('좋아요'),
                      icon: Icons.favorite_border,
                      activeIcon: Icons.favorite,
                      active: wanted,
                      onTap: onWanted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    key: const ValueKey('detail-own'),
                    onLongPress: owned ? onQty : () {},
                    child: TogglePill(
                      // ×1 도 붙인다 — 길게 눌러 바꿀 수 있는 수라는 표시
                      label: owned ? trf('구매함 ×{n}', {'n': qty}) : tr('구매함'),
                      icon: Icons.bookmark_add_outlined, // 리본 + = 구매함 (도감 칸 리본과 같은 모양)
                      activeIcon: Icons.bookmark_added,
                      color: Gp.own,
                      active: owned,
                      onTap: onOwned,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// D-5h 재판매 소식 줄 — 날짜 · 종류 · 출처(↗). 지난 것(quiet)은 옅게
class _RestockList extends StatelessWidget {
  const _RestockList({required this.events, required this.onOpen});
  final List<RestockEvent> events;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      key: const ValueKey('restock-list'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in events)
          InkWell(
            onTap: e.sourceUrl.isEmpty ? null : () => onOpen(e.sourceUrl),
            borderRadius: BorderRadius.circular(Gp.rSmall),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(restockIcon, size: Gp.iS, color: e.quiet ? Gp.faint : Gp.resale),
                  const SizedBox(width: 8),
                  Text(
                    e.dateEstimated ? trf('{date}쯤', {'date': dateDot(e.date)}) : dateDot(e.date),
                    style: TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600, color: e.quiet ? Gp.faint : Gp.ink),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(e.label),
                      style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                    ),
                  ),
                  if (e.sourceUrl.isNotEmpty) Icon(Icons.north_east, size: Gp.iXS, color: Gp.muted),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// D-5e 이 상품을 가진 · 좋아요한 친구 (받아 둔 친구 컬렉션에서, 없으면 아무것도 안 보인다)
class _FriendsWithKit extends StatelessWidget {
  const _FriendsWithKit({required this.kitId});
  final String kitId;

  @override
  Widget build(BuildContext context) {
    final a = AccountScope.of(context);
    if (!a.signedIn) return const SizedBox.shrink();
    final f = friendsWithKit(a.friends.collections, kitId);
    if (f.owned.isEmpty && f.liked.isEmpty) return const SizedBox.shrink();
    Widget line(Widget icon, List<String> who) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              who.map((h) => '@$h').join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (f.owned.isNotEmpty)
            Tooltip(
              message: tr('구매함에 있는 친구'),
              child: line(OwnedIcon(size: Gp.iS, filled: true), f.owned),
            ),
          if (f.liked.isNotEmpty)
            Tooltip(
              message: tr('좋아요한 친구'),
              child: line(LikedIcon(size: Gp.iS, filled: true), f.liked),
            ),
        ],
      ),
    );
  }
}

/// D-16 도감에서 보기 — 이 상품의 대표 기체 → 그 작품 도감의 기체 시트 (기체가 없으면 아무것도 안 보인다)
class _GuideLink extends StatefulWidget {
  const _GuideLink({required this.kit, required this.loaders});
  final Kit kit;
  final Loaders loaders;

  @override
  State<_GuideLink> createState() => _GuideLinkState();
}

class _GuideLinkState extends State<_GuideLink> {
  late final Future<GuideIndex> _index = widget.loaders.guideIndex().catchError((Object _) => GuideIndex.empty);

  @override
  Widget build(BuildContext context) => FutureBuilder<GuideIndex>(
    future: _index,
    builder: (context, snap) {
      final index = snap.data;
      final u = index?.unitOf(widget.kit.id);
      if (index == null || u == null || index.work(u.workId) == null) return const SizedBox.shrink();
      return SectionPanel(
        padding: EdgeInsets.zero,
        child: ThumbRow(
          key: const ValueKey('guide-link'),
          image: u.image,
          title: tr('도감'),
          subtitle: joinDot([u.name, index.work(u.workId)!.name]),
          size: 44,
          trailing: Icon(Icons.chevron_right, size: Gp.iM, color: Gp.muted),
          onTap: () => openUnitInGuide(context, index, u.id, loaders: widget.loaders),
        ),
      );
    },
  );
}

/// D-5a 세 칸 하나 — 회색 둥근 칸, 아이콘 위 · 이름 아래 (태그스타 도구 칸과 같은 모양)
class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.icon, required this.label, required this.onTap, this.dot = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// 적어 둔 것이 있으면 파란 점 (내 것)
  final bool dot;

  @override
  Widget build(BuildContext context) => Material(
    color: Gp.soft,
    borderRadius: BorderRadius.circular(Gp.radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(Gp.radius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Badge(
              isLabelVisible: dot,
              smallSize: 7,
              backgroundColor: Gp.accent,
              child: Icon(icon, size: Gp.iM, color: Gp.ink),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: Gp.t12, color: Gp.ink),
            ),
          ],
        ),
      ),
    ),
  );
}

/// D-19 내 것 — 이 상품의 내 기록 · 예약 · 내 사진 · 친구 (상품 상세 「내 것」 칸에서, 2026-12-28 대개편 §14).
/// 적은 것이 없으면 점선 칸 + 를 눌러 적는다. 보이는 조건은 옛 상세와 같다 (내 기록 · 내 사진 = 구매함, 예약 = 구매함 전)
class MyKitScreen extends StatelessWidget {
  const MyKitScreen({super.key, required this.kit});
  final Kit kit;

  @override
  Widget build(BuildContext context) {
    final marks = Marks.of(context); // 적으면 다시 그린다
    final store = marks.store;
    final owned = marks.owned(kit); // 상세와 같은 셈 (기기 기록이 없으면 상품의 상태)
    final record = myRecordOf(store, kit);
    final hasPreorder = store.preorderOf(kit.id) != null;
    Widget add(String key, IconData icon, String label, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: AddRow(key: ValueKey(key), icon: icon, label: label, onTap: onTap),
    );
    return Scaffold(
      appBar: AppBar(title: BarTitle(tr('내 것'))),
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(Gp.rSmall),
                  child: SizedBox.square(dimension: 52, child: AppImage(kit.image, fit: BoxFit.cover)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kit.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: Gp.t14, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        kitCellLine(kit),
                        style: TextStyle(fontSize: Gp.t12, color: Gp.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (owned) ...[
            if (hasMyRecord(record)) ...[
              SectionHeader(tr('내 기록')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MyRecordRow(
                  key: const ValueKey('paid-row'),
                  record: record,
                  onTap: () => showMyRecordSheet(context, kit),
                ),
              ),
            ] else
              add('chip-paid', paidIcon, tr('내 기록'), () => showMyRecordSheet(context, kit)), // D-5c
          ],
          if (!owned) ...[
            if (hasPreorder) ...[
              SectionHeader(tr('예약')),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: PreorderRow(kit: kit), // D-5g
              ),
            ] else
              add('chip-preorder', preorderIcon, tr('예약'), () => showPreorderSheet(context, kit)),
          ],
          if (owned) ...[
            SectionHeader(tr('내 사진')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: KitPhotoStrip(kitId: kit.id), // D-5d
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _FriendsWithKit(kitId: kit.id), // D-5e
          ),
        ],
      ),
    );
  }
}

/// D-15 상품 상세 안내 — 열 때마다 만든다 (고른 언어를 따라가게)
CoachTour get detailTour => CoachTour('detail', tr('상품 상세'), [
  CoachStep(Icons.favorite_border, tr('좋아요'), tr('하트를 눌러 갖고 싶은 상품을 모아 보세요.')),
  CoachStep(Icons.bookmark_add_outlined, tr('구매함'), tr('리본을 누르면 산 상품으로 기록할 수 있어요.'), color: Gp.own),
  CoachStep(Icons.add, tr('수량'), tr('하트나 리본을 길게 누르면 갖고 싶은 수와 가진 수를 적을 수 있어요.'), card: true),
  CoachStep(Icons.content_copy_rounded, tr('상품명 복사'), tr('상품명을 눌러 복사할 수 있어요.')),
  CoachStep(Icons.share_outlined, tr('공유'), tr('상품을 친구에게 보내면 받은 사람이 앱에서 바로 열 수 있어요.')),
  CoachStep(Icons.north_east, tr('공식 페이지'), tr('공식 상품 페이지를 열 수 있어요.')),
  CoachStep(marketIcon, tr('시세'), tr('국내 중고 시세를 찾아볼 수 있어요.'), color: Gp.accent),
  CoachStep(paidIcon, tr('내 기록'), tr('산 상품은 구매가와 구매일 그리고 보관 장소를 적어 둘 수 있어요.'), color: Gp.own),
  CoachStep(Icons.assignment_outlined, tr('공식 정보'), tr('공식 정보를 모두 펼쳐 볼 수 있어요.')),
  CoachStep(Icons.menu_book_outlined, tr('조립 설명서'), tr('공식 조립 설명서가 있는 상품은 바로 볼 수 있어요.')),
  CoachStep(Icons.add_a_photo_outlined, tr('내 사진'), tr('산 상품에 직접 찍은 사진을 넣을 수 있어요.')),
  ...kitProgressSteps(),
  CoachStep(Icons.flag_outlined, tr('오류 제보'), tr('정보가 틀렸으면 제보해 주세요.')),
]);
