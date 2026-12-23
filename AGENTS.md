# AGENTS.md — Hobby Atlas

이 저장소(`hobby-atlas-v3`)는 **내가 매일 쓰는 개인용 앱**이다. 앱 소개 · 설치 · 개발 명령은 [README.md](README.md), 여기는 AI 와 같이 작업할 때 지킬 구조 · 약속.

## 무엇을 만드나
- 안드로이드 앱 `com.mdefitko.hobbyatlas`. 옛 Gunpula 앱(`com.mdefitko.gunpula`, Capacitor WebView)을 **대체**한다. 옛 앱과 나란히 설치해 두고, 다 옮긴 뒤에 옛 앱을 지운다.
- 데이터는 Gunpula 저장소(공개, `C:\Users\Windows11\Documents\Gundam\_upload_repo`)의 GitHub Actions 가 매일 만들고, 앱은 GitHub Pages 에서 읽는다.
  - 데이터: `https://mdefitko777.github.io/Gunpula/data/…` (먼저 `split/manifest.json` 의 `updated_at`·`total` 로 바뀌었는지 본다. Pages ETag 는 배포마다 바뀌어 쓸모없다)
  - 이미지: Gunpula 가 보관한 상품 사진은 Pages 1 GB 제한 때문에 따로 된 사진 저장소(`https://mdefitko777.github.io/gunpula-img-N/…`)에 있고, 발행된 JSON 에 그 전체 주소로 들어 있다 (Gunpula `scripts/publish_site.mjs`, 2026-11-11). 남은 `./assets/…`(공식 표지 · 공지 그림 등) → `https://mdefitko777.github.io/Gunpula/app/assets/…`.
  - `kits.json` · `search-index.json` 은 받지 않는다 (split 과 같은 내용이고 너무 크다).
  - 받는 것은 내 채널(`my_channels`)의 `split/kits-<채널>.json` 과 그 채널만 쓰는 보조 파일(`gunpula.dart` `auxChannel`)뿐 (`Catalog.wantedChannels`). 채널을 더하면 그것만 받고 빼면 기기에서 지운다 (`Catalog.syncChannels`). 닌텐도 · 이펙트(어느 작품에도 안 붙는 범용 이펙트 파츠 — 작품 칸이 없어 세대 · 도감은 세부 시리즈 · 라인으로 묶는다)는 처음에 꺼져 있다.
  - 고르지 않은 채널의 내 상품: 내가 적어 둔 상품(좋아요 · 구매함 · 예약 · 조립 상태 · 휴지통 · 내 사진, `UserStore.markedKitIds`)은 채널을 빼거나 옛 7채널 캐시를 버리기 전에 `catalog_kept.json` 에 그 상품만 남긴다. byId(내 정보 · 알림 · 상세 · 친구 비교)에는 있고 둘러보는 목록(`kits`) · 컬렉션 탭(내 채널 상품으로 거름)에는 없다. 메자스타 · 프렌다 태그를 적어 두었으면 그 태그 도감 파일도 기기에 남긴다 (다시 받지는 않는다). 그 채널을 다시 고르면 받은 데이터가 이긴다. 이 기기 어디에도 없는 상품의 기록(다른 기기에서 적었고 이 기기는 그 채널을 받은 적이 없다)은 지우지 않고 수(내 정보 숫자 · 레벨)에는 세며, 그 채널을 고르면 목록에도 보인다.
- 계정 · 공유는 Gunpula 의 Supabase 프로젝트를 같이 쓴다 (`docs/supabase-setup-v2.sql` · `-v3.sql`, 이메일 6자리 코드 로그인). 옛 앱과 같은 계정이라 **로그인만 하면 옛 컬렉션이 온다**.
  - 코드: `lib/sync/` — `collection_merge.dart`(옛 `collection-store.js` 를 그대로 옮김, `test/collection_merge_js_test.dart` 가 JS 결과와 비교), `sync_service.dart`, `device_state.dart` · `device_state_sync.dart`(기기 기록), `photo_restore.dart`(내 사진 되찾기), `friends_service.dart`, `account.dart`(AccountScope), `supabase_backend.dart`(supabase_flutter 를 부르는 유일한 파일).
  - 친구 = v3 (`@아이디` 로 찾기 → 요청 → 수락, 서로의 컬렉션 읽기만). v2 초대 코드는 쓰지 않는다 (공유 공간은 v2 get_state 의 멤버 · 역할을 **읽기만** — 만들기 · 초대 코드는 서버 함수가 없어 없음. 공유 공간 칸 · 서랍 탭은 2026-11-20 화면에서 뺐고, 설정 › 동기화 상태 줄에 이름만).

## 데이터 약속 (옛 앱과 함께 쓰는 동안)
- 키는 Gunpula 의 `kit_id` · gget `unit_id` · phstudy `part_id` 그대로. 가짜 id(gu01 …)를 새로 만들지 않는다.
- 수집 기록 모양은 옛 앱 `app/collection-store.js` 와 같다: `{status: owned|wanted|deleted, quantity 1–99, updated_at, updated_by, note?, storage?, purchase_price?}`. 한 상품에 상태는 하나(좋아요 = wanted, 구매함 = owned).
- 동기화 payload 의 `overrides` · `series_label_overrides` · `appearance` · 다른 멤버 버킷 · `custom_items` · 모르는 키는 읽은 그대로 돌려준다. Hobby Atlas 에만 있는 값(베이 부품 · 베이 연결 · 도감 손으로 켜기 …)은 payload 에 **넣지 않는다** (옛 앱이 모르는 키를 지울 수 있음) — 따로 된 서버 행 `gunpula_v3_device_state` 에 (아래 "기기 기록 동기화").
- 동기화 순서 (`lib/sync/sync_service.dart`): v2 `get_state` → 내 버킷만 상품별로 합침(늦은 `updated_at`, 지움 = `deleted`, 별칭 `member`·`ttungyimu…` 는 나에게, `냐아` 버림) → 달라졌으면 v2 `save_state` → 같은 payload 를 v3 `save_state(p_base_revision)` 에 복사, `40001` 이면 `get_me` → 합침 → 재시도(최대 3번). v2 공유 공간이 없는 계정은 v3 내 행이 원본.
  - 내 버킷 이름 = 서버 `members[is_self].name` 의 버킷, 없으면 `items` 와 같은 버킷(옛 앱이 이름을 안 정했으면 `member`).
  - 언제: 로그인 직후 · 앱으로 돌아올 때 · 앞에 있는 동안 15초마다(v2 만, v3 는 1분에 한 번) · 바꾸고 0.7초 뒤. 오프라인이면 기기에 남겨 두고(`cloudDirty`) 다음에 다시.
  - 기기 기록의 주인 = 처음 로그인한 계정(`UserStore.syncedAccount`, Supabase user id). 다른 계정으로 로그인하면 앞 계정 기록을 새 계정에 합치지 않고 비운 뒤 새 계정 것을 받는다 (베이 부품 등은 아래 기기 기록 동기화가 같은 규칙으로 따로).
- 기기 기록 동기화 (`lib/sync/device_state_sync.dart`, 서버 `docs/supabase-v3-sync.sql`): 계정마다 한 줄 `gunpula_v3_device_state` (data jsonb + revision).
  - data = `{schema: 1, sections: {local_state 키: {항목: {t: 밀리초, v: 값} | {t, d: 1}}}}` (모음은 v 없음). 기기 장부 = `UserStore.deviceSync` (`user.json` 의 `device_sync`: account · revision · dirty · sections, 서버와 같은 모양).
  - 합치기: 항목마다 t 가 큰 쪽, 같으면 서버. 지운 것 = 지움 표시(d, 180일 뒤 버림). 장부와 지금 기록을 비교해 바뀐 항목만 지금 시각으로 적는다 (UserStore 의 쓰기 함수는 그대로). 이 기능 전에 모은 기록은 처음 맞출 때 t = 0 → 두 기기 것의 합집합, 시각이 붙은 변경이 이긴다.
  - 순서: get_device_state → 적기 → 합침 → 기기에 반영(`UserStore.applyLocalState`, 저장 파일 읽기와 같은 길) → 다르면 `save_device_state(p_base_revision)`, `40001` 이면 다시 받아 합치고 재시도(최대 3번). `54000` = 1 MB 넘음. 함수가 없는 서버면 아무것도 안 한다.
  - 언제: 로그인 직후(구매함 동기화가 계정 주인을 정한 뒤) · 앱으로 돌아올 때 · 맞추는 키를 바꾸고 1.5초 뒤(바뀐 게 있을 때만 서버) · 설정 "지금 동기화". 오프라인이면 dirty 로 남기고 1분 뒤 · 다음 번에.
  - 맞추는 키 = `lib/sync/device_state.dart` 의 `builtInDeviceSections`: bbx_owned_parts · bbx_manual_map · bbx_combos · bbx_decks · guide_manual_lit · tag_owned · tag_liked · tag_gone · special_friends · my_channels · lego_scope · channel_sync(채널 맞춰 보기, 기본 켜짐) · dismissed_suggestions · profile_tags · recent_searches · search_counts · trash. 맞추지 않음(기기에만): recent_viewed · photos(아래 사진 되찾기) · profile_images · photo_privacy(서버 표 따로) · friends_seen_at · friend_avatars(캐시) · 알림 상태.
  - **새 local_state 키를 계정에 맞추려면** UserStore 의 toJson / _fromJson 에 키를 넣은 뒤 `builtInDeviceSections` 에 한 줄: `DeviceSection.set(키)`(순서 없는 모음) · `.map(키)`(키마다) · `.records(키, newFirst:)`(id 가진 목록) · `.value(키, empty:)`(통째로, 처음 기본값) · `.recent(키, cap:)`(최근 순서). 맞추는 쪽 코드는 손대지 않는다.
  - 계정: 장부 주인 = 처음 맞춘 계정. 다른 계정으로 로그인하면 맞추는 키를 새 계정 서버 것으로 바꾼다 (통째로 하나인 값 = 채널 · 취향 태그는 그대로). 서버 함수가 없으면 기기 것을 그대로 둔다.
- 내 사진 되찾기 (`lib/sync/photo_restore.dart`): 로그인 · 돌아올 때 `gunpula_v3_get_my_photos` → 목록에 없는 사진을 `restored` 로 넣는다(uploadedTo = 이 계정). 파일은 처음 볼 때 Storage `photos/<uid>/<id>.jpg` → 앱 문서 폴더 photos/ (`PhotoFiles.readOrFetch`). 지우기 · 숨기기는 원래 photo_share 길 (숨기기 전에 먼저 받아 둔다). 서버 목록에서 빠진 사진: 되찾은 것은 빼고, 이 기기에서 찍은 것은 "안 올림"으로. 친구에게 보이기를 끈 사진은 서버에 없어 되찾을 수 없다.
- 테스트는 진짜 서버에 닿지 않는다: `test/support/fake_backend.dart` 의 가짜 서버 · 가짜 로그인. 진짜 계정으로 로그인해 보는 것은 사람만.

## 비밀
- 옛 백업 JSON 의 `github_token` 은 읽자마자 버린다. 저장 · 로그 · 커밋 금지. 백업 파일은 저장소에 넣지 않는다.
- `data/market_secrets.local.json` (Gunpula) 값은 출력하지 않는다.
- (기말 제출 분기 v3/final: `config/supabase.json` 은 빼 두었다 — README 「키에 대해」) Supabase 주소 · anon key 는 `config/supabase.json` 에 커밋한다 — 옛 앱 `app/sync-config.js` 와 같은 **공개용** 값이다 (데이터는 RLS + authenticated 전용 RPC 가 지킨다). `--dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…` 를 주면 그 값이 먼저. service_role key 는 절대 넣지 않는다 (`test/backend_config_test.dart` 가 role=anon 인지 본다).
- 로그인 세션(refresh token)은 `flutter_secure_storage` 에만. 로그 · `user.json` · 백업 파일 · 커밋에 남기지 않는다 (supabase `debug: false`).
- 서명 키(keystore)와 비밀번호는 저장소 밖, GitHub Actions secrets 에만 둔다.

## 폴더 (층 나누기)
위층은 아래층만 부른다: 화면 → 공용 조각 → 규칙 → 데이터.
- `lib/data/` 데이터 — 받기 · 캐시 · 파싱 · 저장만. `catalog`(Gunpula Pages) · `gunpula` · `gundam_atlas` · `tag_atlas` · `blob_store` · `photo_files` · `social_local` · `net_image_files`(인터넷 그림 받기 · 기기 캐시: 2000장 · 안 본 지 60일이면 지움 · 30일 동안 다시 묻지 않음 · 동시 16개 · 두 번 멈춘 서버 1분 쉬기 · 작은 칸은 Gunpula `thumbs.json` 의 작은 그림 · 새 소식 사진은 뒤 확인 뒤에 작은 그림만 미리 받기 `lib/background/image_prefetch.dart`: 하루 15 MB · 설정 › 미리 받기).
  - `user_store.dart` = 내 기록 핵심(기록 · 저장 · 동기화) + part `user_store/` (atlas_local · history · trash · profile_local · import). 저장 파일 모양은 `test/user_store_golden_test.dart` 골든이 지킨다.
  - `derive.dart` = 카탈로그 + 내 기록 → 화면 모델, part `derive/` (guide · bbx · worlds · announcements · notifications · profile).
- `lib/logic/` 규칙 — 순수 Dart (위젯 없음): kit_filter · guide_filter · kit_rules(찾기 · 바코드 · 새 상품) · collection_rules · spend · level_math · friends · announcement_match · live_stream(공식 라이브: 기기 시계로 본 단계 · 꼬리표 글) · sentence_search · bbx_builder · market. 엔진은 `lib/bbx/` · 알림 규칙은 `lib/notifications/` 그대로.
- `lib/api.dart` `Loaders` = 화면이 데이터를 받는 입구 (테스트는 가짜 함수). 앱 전체 상태는 `MarksHost`/`UserStore` · `AccountScope` · `NotifyScope`.
- json-server(설정 › json-server, 처음에는 꺼짐): 화면 → `lib/sync/purchase_server_sync.dart`(ChangeNotifier, Provider) → `lib/data/purchase_repository.dart` → `/purchases`. 맞추기 규칙은 `lib/logic/purchase_merge.dart`, 실행법은 `server/README.md`. 꺼져 있으면 서버에 닿지 않는다.
- 입력 칸 검사(구매가 · 서버 주소)는 `lib/logic/form_rules.dart` → 화면의 `Form` · `TextFormField` validator. 화면 넘김은 `GpSlideRoute` · 테마 `ReduceMotionTransitions` (휴대폰의 「애니메이션 제거」를 따른다).
- `lib/widgets/` 공용 조각 — 화면은 묶음 `lib/widgets.dart` 하나만 import. 아래 시트는 `showGpSheet` 로 열고, 고르는 시트는 `GpPickSheet`(제목 · 초기화 · "n개 보기"), 도감 칸은 `TierCell`, 찾기 + 필터 짝은 `KitFind`, 왼쪽 묶음 목록 + 칸 격자(검색 종류 · 세대 · 도감)는 `SideDirectory` · `SideGrid`, 채널 바 접기는 `HeaderCollapse` · `CollapsingHeader`(앱 셸 하나 — 120 쯤 내려 읽으면 채널 바, 거기서 120 더 내려 읽으면 탭 줄까지 한 겹씩 접고, 올리면 바로 편다. 아바타 줄은 늘 고정), 네 탭의 아이콘 줄은 검색창 없는 `ToolRow(tools:)`, 찾기는 위 줄 🔍 의 검색 덮개(`openSearch`) 하나, 목록 맨 끝 합계는 `ListSummary`. 그림 경로(인터넷 · 앱 안 · `local:` 내 사진)는 `images.dart` 한 곳.
- `lib/screens/` 화면 — 맨 위 화면은 글자 머리(a_ … u_) + 파일 맨 위 디자인 가이드 대응표(`tool/make_guide.py` 가 읽는다). 큰 화면은 하위 폴더로: `guide/`(G 도감, 대응표는 `g_guide_view.dart`) · `bbx_builder/`(T 의 part 파일). 화면 안에 JSON 파싱 · HTTP · BlobStore 를 두지 않는다.
- 크기 · 색은 `lib/theme.dart` `Gp` 토큰만: 글자 t11–t24, 아이콘 iXS 12 · iS 16 · iM 20 · iL 24 · iXL 40, 모서리 rSmall · radius · rLarge, 옆 여백 gutter. 따로 둔 값: 상세 빈 칸 그림 · 첫 받기 앱 아이콘 72 · 진행 막대 캡슐 99 · 색 막대 2 · 견본 색 3.

## 쓰는 법 (여러 AI 가 나눠 고쳐도 한 사람이 쓴 것처럼)
- 화면 글: [docs/terms.md](docs/terms.md) 용어집의 말과 말투만 쓴다. 새 말은 용어집에 먼저 넣는다. (중국어 화면을 붙인 뒤에는 화면 글이 번역 표 `lib/l10n/` 을 거친다.)
- 화면 묶음마다 글 쓰는 법(어휘 · 문장 모양 · 하지 말 것 · 글이 있는 파일 · 데이터 이름을 보이는 법)은 [docs/writing/](docs/writing/README.md) — 화면 글을 고치기 전에 그 묶음 문서를 읽는다.
- 주석: 한국어, 짧게. *무엇을* 하는지보다 *왜* 그렇게 하는지 (실측 날짜 · 실패했던 일 · 다른 길을 안 쓴 까닭). 파일 맨 위에는 그 파일이 맡은 일 한두 줄. 코드를 그대로 읽어 주는 주석은 쓰지 않는다.
- 이름: 파일 `snake_case.dart`, 맨 위 화면은 글자 머리(`d_kit_detail_screen.dart`), 타입 `UpperCamel`, 나머지 `lowerCamel`, 비공개는 `_`. 같은 일을 하는 이름은 이미 있는 것을 따른다 (`kitsByIds` · `openKitDetail` · `showGpSheet` …) — 비슷한 도우미를 새로 만들기 전에 `lib/widgets.dart` · `lib/logic/` 에서 찾는다.
- 모양: 고친 파일만 `dart format -l 120` (Claude Code 훅이 편집 뒤 자동으로 돌린다), `dart analyze lib test tool` 0 issues. 크기 · 색은 `Gp` 토큰, 시트는 `showGpSheet`, 그림은 `images.dart` — 화면마다 따로 만들지 않는다.
- 테스트: 규칙(`lib/logic/`)을 바꾸면 `test/` 에 그 경우 하나 이상. 화면 테스트는 되도록 글자보다 `Key` · 아이콘 · 타입으로 찾는다 (중국어 화면에서도 통과하도록).
- 커밋: `v3: <무엇이 달라졌나 — 사람이 느끼는 말로>` 한국어 한 줄 + 필요하면 본문. 알림 팝업이 필요 없는 작은 것은 `[minor]`. 끝에 Co-Authored-By 줄.
- 나눠서 고친 결과는 그대로 합치지 않는다: 마지막에 한 사람(주 세션)이 전체 diff 를 읽고 말투 · 이름 · 용어를 맞춘 뒤 커밋한다.

## 작업 방식
- 상태: 앱 전체 한 벌은 위쪽 Host + 저장소 객체(ChangeNotifier), 화면 안 표시는 `setState`. 내 기록 = `MarksHost`(Provider `ChangeNotifierProvider<UserStore>`, 화면은 `Marks.of` · `Marks.read`), json-server = Provider `PurchaseServerSync`, 계정 · 동기화 · 친구 = `AccountScope`/`Account`(InheritedWidget).
- 사진 벽(내 정보 · 친구 보기): 내 사진은 기기(앱 문서 폴더 `photos/`, 목록은 `UserStore` local_state `photos`), 친구에게 보이기를 켠 것만 Supabase Storage `photos` 버킷 `<user_id>/<photo_id>.jpg` 로 (`lib/sync/photo_share.dart`). 취향 태그 = v3 `preferences.tags` (+ 기기 `profile_tags`).
- 친구 쪽 2차(`lib/sync/profile_images.dart` · `lib/data/social_local.dart` · 화면 조각 `lib/screens/u_social.dart`):
  - 아바타 · 배경 = 기기 파일 먼저 → Storage `<user_id>/profile/avatar.jpg` · `cover.jpg`, 경로는 v3 `preferences.avatar` · `cover` (+ `_at` 고른 시각, update_profile 은 preferences 를 통째로 바꾸므로 합쳐서 보낸다). `users.avatar` 열(옛 앱 data URL)은 건드리지 않는다. 친구 아바타는 사진 벽의 `avatar_path` 를 기기에 받아 둔다. 못 받으면 첫 글자.
  - 사진 공개 범위(전체 끄기 · 친구별 숨기기) = 서버 표 `gunpula_v3_photo_privacy` · `gunpula_v3_photo_hidden` 이 get_friend_wall 과 Storage 읽기 정책에서 지킨다. 그 SQL 이 없으면: 전체 끄기는 앱이 올린 사진을 내려서 지키고, 친구별 숨기기는 지킬 수 없어 시트에 ⚠.
  - 알 수도 있는 친구 = `gunpula_v3_suggest_friends`(친구의 친구 + 함께 아는 친구 수), 없으면 칸 숨김. × 는 기기에만.
  - 기기 키(local_state): `profile_images` · `photo_privacy` · `dismissed_suggestions`(계정에 맞춤) · `friends_seen_at`(서랍 "새 사진 n") · `friend_avatars`. 다른 계정으로 로그인하면 비운다.
- 서버 SQL 순서 (Supabase SQL Editor): Gunpula `supabase-setup-v3.sql` · `supabase-v3-fix-grants.sql` → 이 저장소 `docs/supabase-v3-photos.sql` → `docs/supabase-v3-social.sql` → `docs/supabase-v3-sync.sql`(기기 기록 · 내 사진 목록). photos SQL 을 다시 돌렸으면 social SQL 도 다시 (Storage 읽기 정책을 social 이 바꿔 쓴다). 안 돌린 것이 있어도 앱은 기기에만 두고 ⚠ / 칸 숨김으로 버틴다.
- 친구 쪽 도감 비교(L-3)는 산 상품 기준 + 친구 사진 수. "손으로 켜기"는 내 기기 기록 행에만 있어(친구가 못 읽음) 친구 쪽엔 안 들어간다.
- 처음 설치(캐시 없음)면 앱 셸 대신 W 화면(`lib/screens/w_first_run_screen.dart`, main.dart `FirstRunGate`): 앱 아이콘 · 데이터 받는 중 · 받은 파일 n/m · MB(`Catalog.filesDone` · `bytesReceived`) · 실패면 다시 시도. 두 번째부터는 캐시로 바로 열고 뒤에서 새로 받는다.
- 아이콘 뜻 도움말: 쌓아 연 화면은 AppBar 오른쪽 끝 `HelpButton`(lib/widgets/help.dart, ToolIcon 한 칸). 네 탭 · 서랍 · 친구 화면 · 내 정보는 ? 를 두지 않고 서랍 › 사용법(`HelpPage`, 묶음 목록은 `s_app_shell.dart` `_openHelp`) 한 쪽에 모은다. 새 아이콘을 넣으면 그 화면 도움말 목록(`homeHelp` · `searchHelp` …)에도 한 줄.
- 무거운 JSON(kits-gundam 9 MB)은 `Isolate.run` 으로 푼다.
- 확인: 경로에 한글이 있어 `flutter analyze` 가 멈춘다 → `dart analyze lib test tool` 0 issues + `flutter test`.
- 커밋은 `v3: …` 로 시작하고, 단계마다 commit + push (origin = hobby-atlas-v3).
- 릴리스와 패치 (`.github/workflows/android-apk.yml` · `tool/release_plan.dart` · `lib/update/`): main 에 푸시하면 둘 중 하나로 폰에 간다.
  - **릴리스** = 새 APK `1.1.<실행 번호>` 를 릴리스 `apk-latest` 에 올리고(앱 안 ⬇ · 설치 창, 전과 같음), 같은 빌드를 Shorebird 에 `1.1.N+N` 으로 등록한다: `shorebird release android --artifact apk --target-platform android-arm64 --flutter-version=3.47.4 --no-tree-shake-icons --build-name … --build-number … --dart-define=APP_BUILD=… --dart-define=APP_VERSION=…`.
  - **패치** = 다트 코드만 바뀐 것. 새 APK 없이 Shorebird 코드 푸시로: `shorebird patch android --release-version=1.1.N+N --track=stable` + 릴리스와 **같은** 버전 · dart-define · 플래그 (다르면 Shorebird 가 exit 64 로 멈춘다). 폰은 앱을 열 때 뒤에서 받아 두고 **다음에 앱을 새로 열 때**(프로세스가 새로 뜰 때 — 최근 앱에서 밀어 닫았다 열기) 적용한다. 설치 창 · 묻기 없음.
  - 어느 쪽인지는 `tool/release_plan.dart` (시험: `test/release_plan_test.dart`): 지난 릴리스 커밋(version.json `sha`) 뒤로 `android/` · `assets/` · `config/` · `pubspec.yaml` · `pubspec.lock` · `shorebird.yaml` · 워크플로 파일이 바뀌었으면 릴리스, `lib/` 만 바뀌었으면 패치, 앱에 안 들어가는 것만 바뀌었으면 아무것도 안 만든다. Shorebird 릴리스가 아직 없거나(version.json 에 `release_version` 없음) 수동 실행에서 `release` 를 켜면 릴리스.
  - 패치를 만들다 Shorebird 가 "네이티브 · 자산이 릴리스와 다르다"(exit 70 `Not publishing`)거나 얹힐 릴리스를 못 찾으면 **같은 실행에서 릴리스로 바꿔** 낸다 (⚠ 경고 줄) — 멈춰 두면 변경이 폰에 안 가서. 그 밖의 실패(로그인 키 만료 등)는 빨갛게 실패한다.
  - version.json: APK 쪽 칸(`build` · `version` · `sha` · `sha256` · `major` · `notes` …)은 릴리스 때만 바뀐다. 릴리스가 `release_version`("1.1.N+N") · `patch: null` 을 적고, 패치는 `patch: {number, build, sha, built_at, notes, notes_zh}` 만 바꾼다 → 그 APK 를 쓰는 폰에는 새 APK 알림이 뜨지 않는다 (앱은 `build` 로만 본다). `[minor]` 규칙은 릴리스에 그대로.
  - **바뀐 점**(폰의 시트)은 `docs/update-notes.md` 에 사람이 읽을 말로 새로 쓴다 — 한국어 · 중국어 각각 세 줄까지, 쓰는 법은 그 파일 머리. 지난 빌드 뒤로 안 고쳤으면 「사용하기 편하게 다듬었어요」만 나간다. 커밋 제목 · `zh:` 줄은 폰에 나가지 않는다.
  - 앱 (`lib/update/app_patch.dart`, shorebird_code_push 를 부르는 유일한 파일): 설정 › 버전에 `1.1.50 · 패치 3`, 받아 둔 패치가 있으면 한 줄, "업데이트 확인"은 새 APK → 없으면 패치 순서로 확인. Shorebird 로 만든 APK 가 아니면(테스트 · 디버그 · 웹 · `flutter build`) 전부 아무것도 안 한다. `shorebird.yaml` 의 `auto_update` 는 기본값(켜짐) 그대로 둔다.
  - 시험 빌드: main 이 아닌 가지는 늘 `shorebird release … --dry-run` — APK artifact 만 만들고 Shorebird · `apk-latest` 에 아무것도 올리지 않는다. 그 APK 는 Shorebird 에 등록되지 않은 빌드라 패치를 받지 못한다 (기능 확인용).
  - 올리기 전 "APK 확인" 단계: arm64 만 들었나(아니면 ⚠) · `shorebird.yaml` 이 들었나 · 릴리스 키로 서명됐나(지문을 로그에 남긴다) — 뒤의 둘이 아니면 올리지 않고 실패한다. Shorebird CLI 는 버전을 고정하지 않아(옛 버전은 서버가 받지 않는다) 빌드 방식이 달라질 수 있어서.
  - 손으로 `flutter build apk` 한 APK 를 나눠 주지 않는다 — 패치는 Shorebird 가 릴리스한 바로 그 빌드에만 붙는다.
  - 릴리스 빌드가 Shorebird 등록 뒤에 실패했으면(APK 올리기 등) Actions 의 "다시 실행"은 쓰지 않는다 — 실행 번호가 같아 Shorebird 가 "이미 있는 버전"이라며 멈춘다. 수동 실행(`gh workflow run android-apk.yml -f release=true`)이나 새 푸시로 새 번호를 받는다. 패치 빌드는 가장 최근 실행이면 다시 실행해도 된다 (패치 번호만 하나 더 는다). 그 뒤에 새 빌드가 나간 옛 실행을 다시 실행하면 아무것도 만들지 않는다 (그때의 커밋으로 돌아 옛 코드가 새 패치로 나가므로 — `headIsBehind`). main 을 일부러 옛 커밋으로 되돌렸으면 수동 실행 `release` 로 낸다. Shorebird 로 바꾸기 전(빌드 50 까지)의 옛 실행은 다시 실행하지 않는다 — 그때의 워크플로로 돌아 이 막음이 없고, Shorebird 가 없는 옛 APK 가 `apk-latest` 를 덮는다.
  - 패치로 못 바꾸는 것: 네이티브 코드 · 플러그인 추가/버전 · `assets/` · `pubspec` · Flutter 버전. 아이콘 글꼴은 통째로 넣어(`--no-tree-shake-icons`) 다트 코드가 새 아이콘을 써도 패치가 된다.
  - Shorebird 쪽: 앱 `Hobby Atlas` app_id `41a2cca8-5418-4b78-9fbc-184a95f1fc83` (`shorebird.yaml`, 비밀 아님 · 2026-11-13 Actions 에서 `shorebird init` 으로 만듦 · 다시 만들지 않는다). 로그인은 Actions 비밀값 `SHOREBIRD_TOKEN`(API 키) — **만료가 있다**(만들 때 고른 30일 · 90일 · 1년). 만료되면 빌드가 실패하니 콘솔 Account → API Keys 에서 새로 만들어 비밀값을 바꾼다. 무료(Hobby) 요금제는 한 달 패치 설치 5,000번까지 (폰 한 대가 패치 하나를 받으면 1번) — 넘으면 다음 달까지 패치가 안 깔리고 APK 업데이트는 그대로 된다.
  - 주인이 알 것: Shorebird 가 든 첫 APK 는 전처럼 한 번 설치해야 한다. 그 뒤 다트 코드만 바뀐 업데이트는 알아서 오고(앱을 다시 열면 적용), 네이티브 · 플러그인 · 자산이 바뀐 업데이트는 전처럼 APK 설치 창이 뜬다.
- Gunpula 저장소는 다른 세션도 동시에 커밋한다. 거기서 작업할 땐 내 파일만 stage 하고 push 전에 fetch.
