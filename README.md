<div align="center">

# Hobby Atlas

**한국어** · [简体中文](docs/i18n/README.zh-CN.md) · [English](docs/i18n/README.en.md)

건프라 · 베이블레이드 X · 포켓몬 굿즈 — 여러 공식 사이트의 취미 상품을 한 앱에서 보고, 산 것을 기록합니다.<br>
GAI3008 기말 제출판 · Zheng Bowen · 태그 `v2.0.1`

[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://docs.flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white)](docs/final/실기기.md)
[![json-server](https://img.shields.io/badge/json--server-0.17.4-555555)](server/README.md)
[![tag](https://img.shields.io/badge/tag-v2.0.1-1f6feb)](https://github.com/mdefitko777/hobby-atlas-v3/tree/v2.0.1)
[![Android APK](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml/badge.svg?branch=v3/final)](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml)

[main 과의 차이](#main-과-이-분기) · [실행 방법](#6-실행-방법) · [화면](#화면-갤러리) · [실기기](docs/final/실기기.md) · [사용자 리뷰](docs/final/리뷰.md) · [스토어 페이지](docs/final/스토어.md) · [발표](docs/final/발표.md) · [포트폴리오](docs/final/포트폴리오.md)

<img src="docs/final/hero.png" alt="홈 · 상품 상세 · 월별 지출 · 홈 화면 위젯" width="860">

</div>

목차: [main 과 이 분기](#main-과-이-분기) · [1. 앱 소개](#1-앱-소개) · [2. 문제와 목적](#2-문제와-목적) · [3. 사용 기술](#3-사용-기술) · [4. 설계와 구현](#4-설계와-구현) · [5. 검증과 고찰](#5-검증과-고찰) · [6. 실행 방법](#6-실행-방법) · [7. 참고 자료와 AI 사용 기록](#7-참고-자료와-ai-사용-기록)

제출 자료: [docs/goal.md](docs/goal.md) · [docs/menu.md](docs/menu.md) · [docs/progress.md](docs/progress.md) · [AGENTS.md](AGENTS.md) · [실기기](docs/final/실기기.md) · [사용자 리뷰](docs/final/리뷰.md) · [가상 스토어 페이지](docs/final/스토어.md) · [포트폴리오](docs/final/포트폴리오.md) · [발표 자료](docs/final/발표.md)

---

## main 과 이 분기

**이 앱은 지금 실제로 쓰는 사람이 있습니다.** 폰 2대에서 매일 씁니다.
`main` 에 올리면 GitHub Actions 가 새 APK 를 만들고, 그 폰들의 앱이 스스로 받아 업데이트합니다.

그래서 기말 과제는 `main` 에 바로 넣지 않았습니다.
수업용 서버 설정과 예시 기록이 실제 사용자의 폰에 들어가면 안 되기 때문입니다.
기말 작업은 `v3/final` 분기에서 하고, 태그 `v2.0.1` 로 제출합니다.

| | `main` (실제 사용) | `v3/final` (기말 제출 · 태그 `v2.0.1`) |
|---|---|---|
| 쓰는 사람 | 실제 사용자 2명, 매일 | 교수님 · 조교 · 발표 |
| 앱 | `com.mdefitko.hobbyatlas` 「Hobby Atlas」 | 시연판 `com.mdefitko.hobbyatlas.final` 「HA 기말」 — 진짜 앱 옆에 따로 깔린다 |
| 서버 | Supabase 계정 동기화 (기기끼리 기록 맞추기) | **json-server** `/purchases` (기말 필수). Supabase 설정 파일은 뺐다 |
| 상태 관리 | 앱 자체 ChangeNotifier | **Provider** 로 앱 맨 위에서 내려 준다 |
| 예시 기록 | 없음 | 처음 열 때 넣는다: 구매함 6개 · 메자스타 26판 · 베이 조합 4개 · 덱 1개 · 배틀 16판 |
| 업데이트 | `main` 에 올리면 폰 2대가 자동으로 받는다 | 자동 업데이트를 끈다. APK 를 직접 설치 |
| 기말 전용 화면 | 없음 | 설정 › 개발자 › json-server · 서버에 있는 기록(4상태) · 다크패턴 예시 보기 |
| 개발자 칸 | 관리자 계정 + 버전 글자 7번 | 버전 글자 7번 (비밀번호 없음). 시연판은 처음부터 열림 |

**같은 것:** 화면과 기능은 모두 같습니다.
`main` 에 새로 넣은 기능(홈 화면 위젯 · 베이블레이드 X 도구 · 탭 자리 등)은 커밋을 옮겨 이 분기에도 넣었습니다.
옮긴 커밋은 제목이 「main 에서 옮김」 또는 「main 의 새 기능을 기말 분기에도」로 시작합니다.

**키에 대해:** 계정 동기화(Supabase) 설정 `config/supabase.json` 은 `v2.0.1` 에 없습니다.
이 분기의 옛 커밋에는 이 파일이 남아 있습니다.
들어 있는 값은 앱 안에 넣도록 만든 공개용 anon key 이고, 비밀번호나 관리자 키가 아닙니다. 데이터는 서버의 권한 규칙(RLS)이 지킵니다.

## 1. 앱 소개

**Hobby Atlas**는 건프라 · 베이블레이드 X · 포켓몬 굿즈처럼 여러 브랜드의 취미 상품을 한곳에서 보는 안드로이드 앱입니다.

- 여러 공식 사이트의 새 상품 · 발매일 · 새 소식을 한 화면에서 봅니다.
- 상자를 찍으면 어떤 상품인지 찾아 줍니다.
- 산 상품은 구매가 · 구매일 · 보관 장소 · 메모와 함께 기록합니다.
- 메자스타(태그) · 베이블레이드 X 는 한 판씩 기록하고, 통계와 다음 판 추천을 봅니다.
- 홈 화면 위젯을 누르면 앱의 도구가 바로 열립니다.

중간고사 앱(hobbyDB v2)은 직접 고른 기체 24개와 키트 24개를 보여 주는 화면 프로토타입이었습니다. 기말 앱은 공식 사이트에서 매일 모으는 실제 상품 데이터를 받고, 내 기록을 json-server에 읽고 씁니다. 이 저장소의 커밋은 중간고사 시작(10/15)부터 이어집니다.

### 화면 갤러리

| 홈 | 상품 상세 · 내 기록 | 월별 지출 | 서버에 있는 기록 |
|---|---|---|---|
| ![홈](docs/final/screens/01_home.png) | ![내 기록](docs/final/screens/03_record.png) | ![월별 지출](docs/final/screens/04_spend.png) | ![서버 기록](docs/final/screens/06_server_data.png) |

| 홈 화면 위젯 | 위젯 설정 | 베이블레이드 X 통계 | 펼친 화면 탭 자리 |
|---|---|---|---|
| ![위젯](docs/final/screens/12_widgets.png) | ![위젯 설정](docs/final/screens/13_widget_edit.png) | ![베이 통계](docs/final/screens/14_bey_stats.png) | ![탭 자리](docs/final/screens/15_tab_side.png) |

## 2. 문제와 목적

- **누구:** 여러 브랜드의 취미 상품을 모으는 사람.
- **불편한 순간 1:** 새 상품과 발매일을 확인하려면 브랜드마다 다른 공식 사이트를 하나씩 열어야 한다. 공식 사이트는 대부분 일본어다.
- **불편한 순간 2:** 이미 산 상품을 기억하지 못해 같은 것을 또 산다. 얼마를 썼는지도 모른다.
- **근거:** BANDAI SPIRITS · 프리미엄 반다이 · TAKARA TOMY · Good Smile Company는 상품 정보를 각자의 사이트에 따로 올린다.
- **고객 여정의 최저점:** 가게에서 상자를 들고, 이미 샀는지 기억나지 않는 순간.
- **목적:** 여러 공식 사이트의 상품 · 발매일 · 새 소식을 한 앱에서 보여 준다. 산 상품과 쓴 돈을 기록해 내 컬렉션을 한눈에 보여 준다.
- **이뤘는지 판단하는 기준:**
  - 실기기에서 "상품 찾기 → 내 기록 적기 → 컬렉션 · 서버에서 확인"이 끝까지 돈다.
  - 사용자가 상품을 찾아 기록하기까지 2분 안에 끝난다.
  - 틀린 값(글자 · 음수 · 너무 큰 금액)은 저장되지 않는다.
  - 결과는 [5. 검증과 고찰](#5-검증과-고찰).

## 3. 사용 기술

| 기술 | 어디에 (파일) | 하는 일 |
|---|---|---|
| Future · async/await | `lib/data/catalog.dart` · `lib/data/purchase_repository.dart` | 상품 데이터(GitHub Pages)와 json-server를 기다리는 동안 화면이 멈추지 않는다 |
| Stateless · Stateful | `lib/widgets/tiles.dart`(Stateless 상품 칸) · `lib/screens/d_my_record.dart`(Stateful 입력 시트) | 바뀌는 값이 있는 곳만 Stateful. 각 클래스 위 주석에 까닭 |
| Form · 입력 검증 | `lib/screens/d_my_record.dart` · `lib/logic/form_rules.dart` | 구매가: 숫자만, 0 이상, 1,000만 원 이하. 서버 주소: http:// · 포트 · 경로 검사. 틀리면 칸 아래 빨간 글, 저장 안 됨 |
| FutureBuilder 4상태 | `lib/screens/k_server_records.dart` (그 밖에 19곳) | 로딩 · 오류 + 다시 시도 · 빈 상태 · 데이터 |
| **Provider** | `lib/main.dart` · `lib/marks.dart` · `lib/sync/purchase_server_sync.dart` | 내 기록 `UserStore`(ChangeNotifier)와 json-server 상태를 앱 맨 위에서 내려 준다. 상세에서 바꾸면 홈 · 컬렉션 · 월별 지출이 같이 바뀐다 |
| **json-server** | `server/db.json` · `lib/data/purchase_repository.dart` | `GET · POST · PATCH · DELETE /purchases`. 설정에서 켤 때만 동작 |
| 애니메이션 + 동작 줄이기 | `lib/widgets/routes.dart`(`GpSlideRoute` · `ReduceMotionTransitions`) · `lib/theme.dart` | 상세가 오른쪽에서 밀려 들어와 "어디서 왔는지"를 잇는다. 휴대폰의 「애니메이션 제거」가 켜져 있으면 바로 바뀐다 |
| 다크패턴 예시 1개 | `lib/widgets/dark_pattern_demo.dart` | 미리 체크된 선택 — 나쁜 예와 정직한 예를 나란히. 처음에는 꺼짐 |
| 화면 안내 · 처음 채널 고르기 | `lib/widgets/coach.dart` · `docs/coach-text.md` · `lib/screens/w_first_run_screen.dart` | 처음 켜면 채널을 고른다. 화면을 처음 열면 단추에 동그라미와 화살표로 앞 몇 장을 보여 주고, ? 를 누르면 전부 넘겨 본다 |
| 플랫폼 채널 · 홈 화면 위젯 | `android/.../HomeWidgets.kt` · `WidgetChannel.kt` · `lib/home_widgets.dart` · `lib/screens/y_widget_screen.dart` | 위젯 3개(메자스타 · 베이블레이드 X · 카메라)는 안드로이드 쪽, 보일 기능 고르기는 Flutter 화면. 둘은 MethodChannel 로 주고받는다 |
| AI | 사진으로 찾기 `lib/ml/visual_search.dart` (휴대폰 안의 이미지 모델) · 개발은 Claude Code | 커밋의 `AI:` 줄 (아래 7장) |

## 4. 설계와 구현

### 시스템 아키텍처 (화면 → 상태 → 저장소)

```mermaid
flowchart LR
  subgraph 화면
    H[홈] --- S[검색 · 카메라] --- D[상품 상세 · 내 기록] --- C[컬렉션 · 월별 지출] --- K[설정 · 서버에 있는 기록]
  end
  subgraph 상태["상태 (Provider · ChangeNotifier)"]
    US[UserStore<br/>내 기록 SSOT]
    PS[PurchaseServerSync<br/>json-server 맞추기]
    CA[Catalog<br/>상품 데이터]
  end
  subgraph 저장소
    BS[(기기 파일)]
    PR[PurchaseRepository] --> JS[(json-server<br/>/purchases)]
    GP[(GitHub Pages<br/>Gunpula JSON)]
  end
  D -->|setRecord| US
  C -->|context.watch| US
  K -->|context.watch| PS
  US --> BS
  PS -->|바뀐 것만| PR
  CA --> GP
  H & S --> CA
```

- 화면은 보여 주고 입력만 받는다. 데이터가 어디서 오는지 모른다.
- `UserStore`가 내 기록의 유일한 진실(SSOT)이다.
- 기록은 기기에 먼저 저장한다. json-server가 켜져 있으면 `PurchaseServerSync`가 서버와 맞춘다.
- 두 쪽이 다르면 늦게 바꾼 쪽(`updatedAt`)이 이긴다.
- `PurchaseRepository`는 서버 주소와 JSON 변환만 안다. 테스트에서는 가짜 서버로 바꿔 끼운다.
- 상품 데이터는 따로 만든 데이터 저장소 [Gunpula](https://github.com/mdefitko777/Gunpula)가 만든다. GitHub Actions가 공식 사이트에서 매일 모아 GitHub Pages로 내보낸다. 앱은 그 JSON만 읽는다.

### 데이터 흐름 뷰 (가져오기 → 정리 → 보여 주기 → 가공 · 쓰기 → 공유)

| 단계 | 상품 | 내 기록 |
|---|---|---|
| 가져오기 | GitHub Pages의 Gunpula JSON (GET) | 상세의 「내 기록」 시트 입력 |
| 정리 | `Catalog`가 `Kit` 객체로 | Form 검증 → `UserStore.setRecord` |
| 보여 주기 | 홈 · 검색 · 상세 · 캘린더 | 상세의 내 기록 줄 · 컬렉션 |
| 가공 · 쓰기 | 채널 · 작품 · 발매일로 거르고 정렬 | 월별 합계 · 정렬, `POST · PATCH · DELETE /purchases` |
| 공유 | 상품 공유 카드 (그림 + QR) | 서버에 있는 기록 화면 (`GET /purchases`) |

화면 값 하나 따라가기 — 컬렉션에 보이는 구매가:
상세 › 내 기록 › 구매가 칸 → `form_rules.dart` 검사 → `UserStore.setRecord` → `PurchaseServerSync`가 `PATCH /purchases/:id` → `server/db.json`의 `purchasePrice`.

### 화면 5개 흐름

| # | 화면 | 하는 일 | 다음으로 |
|---|---|---|---|
| 1 | 홈 | 새 소식 · 새 상품 · 곧 나오는 것 | 상품을 누르면 상세 |
| 2 | 검색 · 카메라 | 이름 검색, 상자 사진 · 바코드로 찾기 | 고르면 상세 |
| 3 | 상품 상세 | 공식 사진 · 정가 · 시세 · 리본(구매함) · 내 기록 시트 | 저장하면 컬렉션에 |
| 4 | 컬렉션 · 월별 지출 | 좋아요 · 예약 · 구매함 · 도감, 정렬, 달마다 쓴 돈 | 상품 · 달을 누르면 상세 · 그 달 목록 |
| 5 | 설정 › 개발자 › 서버에 있는 기록 | json-server에 저장된 구매함 (4상태) | 누르면 상세 |

5개 모두 실제로 동작합니다. 디자인 근거(요소 번호 ↔ 닐슨 원칙)는 [docs/디자인가이드.md](docs/디자인가이드.md).

## 5. 검증과 고찰

- **자동 테스트:** `flutter test` 1,243개 통과, `dart analyze` 문제 0. 가짜 json-server로 GET · POST · PATCH · DELETE와 맞추기 규칙을 확인한다. 서버 기록 화면 4상태, Form 검사, 다크패턴 예시 기본값도 테스트한다.
- **실기기:** Samsung Galaxy Z Fold6 (Android 16). 노트북 json-server를 USB(`adb reverse`)로 이었다. 사진 · 순서 · 30초 영상은 [docs/final/실기기.md](docs/final/실기기.md).
  - POST: 「구매함을 서버에도 저장」을 켜자 `POST /purchases 201` 여섯 번 ([서버 로그](docs/final/json-server-log.txt)).
  - PATCH: 구매가 98,000 → 95,000 저장 → `PATCH /purchases/3 200`, `server/db.json` 값이 바뀜 ([저장 후 db.json](docs/final/db_after_patch.json)).

  | 데이터 | 로딩 | 빈 상태 | 오류 + 다시 시도 |
  |---|---|---|---|
  | ![데이터](docs/final/screens/06_server_data.png) | ![로딩](docs/final/screens/06c_server_loading.png) | ![빈 상태](docs/final/screens/06d_server_empty.png) | ![오류](docs/final/screens/06b_server_error.png) |

  | Form 검사 (틀린 값) | PATCH 뒤 상세 |
  |---|---|
  | ![폼 검사](docs/final/screens/03b_form_error.png) | ![PATCH 뒤](docs/final/screens/08_patch_saved.png) |
- **사용자 리뷰:** [docs/final/리뷰.md](docs/final/리뷰.md) — 반영 · 보류 · 안 함과 그 까닭.
- **다크패턴 비교 (미리 체크된 선택):**
  - 나쁜 예: 「친구에게 구매가 · 메모 공개 및 추천에 활용」이 처음부터 체크돼 있다. 글씨가 작고 흐리다.
  - 무엇이 속이는가: 그냥 저장하면 모르는 사이 공개에 동의한 셈이 된다.
  - 정직한 예: 빈 칸에서 시작한다. 누가 무엇을 보는지와 끄는 곳을 같은 크기 글씨로 적는다.
  - 둘 다 값을 저장하지 않는다. 설정 › 개발자 › 다크패턴 예시 보기를 켤 때만 내 기록 시트 아래에 보인다.

  ![다크패턴 예시](docs/final/screens/09_dark_pattern.png)
- **알려진 한계:**
  - 사진 찾기는 기체(예: 건담 에어리얼)는 알아보지만 등급(HG · RG · MG)은 가르지 못한다. 그래서 후보를 여러 개 보여 주고 사용자가 고른다.
  - json-server는 노트북에서 돈다. 실기기는 USB로 꽂아야 닿는다.
  - 계정 동기화(Supabase)는 기말 전부터 있던 개인 기능이다. 기말 필수 서버 기능은 json-server로 따로 보였다. Firebase는 쓰지 않는다.

## 6. 실행 방법

준비물: Flutter 3.44 이상, Node.js 18 이상.

```bash
# 1) 서버 (터미널 A) — http://localhost:3000/purchases
cd server && npm i && npm run mock          # 또는 npx json-server@0.17.4 --watch server/db.json --port 3000

# 2) 앱 (터미널 B)
flutter pub get
flutter run                                   # 연결한 폰 · 에뮬레이터
# 기말 시연판: 폰에 다른 앱 「HA 기말」로 따로 깔리고, 예시 기록이 들어 있다
flutter build apk --release --dart-define=CLASS_DEMO=true

# 3) 확인
dart analyze lib test tool && flutter test
```

| 실행 대상 | 서버 주소 (설정 › 개발자 › json-server › 서버 주소) | 바꾸는 법 |
|---|---|---|
| 실기기 (USB) | `http://localhost:3000` | `adb reverse tcp:3000 tcp:3000` 한 번 |
| Android 에뮬레이터 | `http://10.0.2.2:3000` | 서버 주소 칸에 적기 |
| 서버 없이 | 없음 | json-server 스위치를 끈다 (처음 값). 기록은 기기에만 |

앱에서 하는 순서 (json-server 줄은 설정 맨 아래 「개발자」 칸에 있다. 시연판은 처음부터 열려 있고, 닫았으면 설정 › 버전 글자를 7번 누른다):
1. 설정 › 개발자 › 「구매함을 서버에도 저장」을 켠다.
2. 상품 상세에서 리본(구매함)을 누르고 「내 기록 적기」.
3. 설정 › 개발자 › 「서버에 있는 기록」에서 확인한다.

자세히는 [server/README.md](server/README.md).

## 7. 참고 자료와 AI 사용 기록

**공식 문서**
- Flutter https://docs.flutter.dev · provider https://pub.dev/packages/provider · http https://pub.dev/packages/http
- json-server 0.17.4 https://github.com/typicode/json-server/tree/v0.17.4
- Material 3 https://m3.material.io · 닐슨 사용성 10원칙 https://www.nngroup.com/articles/ten-usability-heuristics/
- 기말 가이드 https://hongsw.github.io/gai3008-final-starter/guide/

**데이터 출처:** BANDAI SPIRITS · 프리미엄 반다이 · TAKARA TOMY · Good Smile Company 등 공식 사이트 → [Gunpula](https://github.com/mdefitko777/Gunpula) (본인이 만든 데이터 저장소, 상품 정보와 그림 주소만).

**AI 사용 기록 (도구별 받아들임 · 고침 · 버림)**

| 도구 | 받아들임 | 고침 | 버림 |
|---|---|---|---|
| Claude Code | 화면 · 상태 · json-server 코드 초안, 테스트, 문서 초안 | 사람이 고른 디자인(사진 먼저 · 설명 글 줄이기)에 맞춰 여러 번 다시 그림. 테스트가 잡은 오류(다시 받기 setState) 수정 | 다크패턴을 진짜 공개 기능으로 만드는 안, 설명이 긴 화면 안들 |
| 휴대폰 안 이미지 모델 (SigLIP2 · LiteRT) | 상자 사진 → 비슷한 상품 후보 | 등급을 못 가려서 후보 여러 개 + 사람이 고르기로 | 서버로 사진을 보내는 방식 (인터넷 · 개인정보) |

- 기말 작업 커밋에는 `AI: 도구 / 받아들임 / 고침 / 버림` 줄이 있다. 작업 규칙은 [AGENTS.md](AGENTS.md).
- 앱 화면에 AI가 만든 글 · 그림은 없다. 상품 이름 번역은 공식 이름과 사람이 만든 단어표를 쓴다.
- 기말 시연판의 메자스타 예시 기록과 구매함 예시는 만든 값이다 (`lib/data/class_demo_seed.dart`에 표시).
