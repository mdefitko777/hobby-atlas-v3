<div align="center">

# Hobby Atlas

**한국어** · [简体中文](docs/i18n/README.zh-CN.md) · [English](docs/i18n/README.en.md)

건프라 · 베이블레이드 X · 포켓몬 · Fate · 마도카 · 아머드 코어 · 레고의 공식 상품 · 발매일 · 새 소식을 한곳에서 보고,<br>
좋아요 · 구매함 · 도감으로 내 컬렉션을 기록하는 안드로이드 앱입니다.

[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://docs.flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white)](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest)
[![Android APK](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml/badge.svg?branch=main)](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml)
[![data](https://img.shields.io/badge/data-Gunpula-6f42c1)](https://github.com/mdefitko777/Gunpula)

[기능](#기능) · [화면](#화면-갤러리) · [설치](#설치--업데이트) · [5분 시작](#개발-5분-시작) · [문서 지도](#문서-지도) · [기말 제출판](#기말-제출판-v3final--v20)

<img src="docs/screenshots/hero.png" alt="홈 · 상품 상세 · 도감 · 홈 화면 위젯" width="860">

</div>

지금 폰 2대에서 매일 쓰는 앱입니다. `main` 에 올린 것이 그 폰들로 바로 나갑니다.

목차: [기능](#기능) · [화면 갤러리](#화면-갤러리) · [설치 · 업데이트](#설치--업데이트) · [개발](#개발-5분-시작) · [무엇이 들어 있나](#무엇이-들어-있나) · [문서 지도](#문서-지도) · [기술 스택](#기술-스택) · [기말 제출판](#기말-제출판-v3final--v20) · [개인정보](#개인정보-주의)

---

## 기능

| 탭 · 화면 | 하는 일 |
|---|---|
| 홈 | 내 채널의 예고 배너(공식 먼저 · 비공식 소식은 「비공식」 꼬리표) · 새 상품 · 곧 나오는 것. 사진 위에서 바로 ♡ 좋아요 · 리본 구매함 |
| 검색 | 이름 · 말로 찾기, 검색어 없을 때는 전체 / 종류 / 세대로 둘러보기, 기체별로 묶기 |
| 카메라 | 사진 · 바코드 · 앨범 · 공유받은 이미지로 상품 찾기 (기기 안 이미지 모델, 인터넷 없이) |
| 캘린더 | 발매일 · 예고(공식 · 비공식)를 날짜로 |
| 컬렉션 | 좋아요 · 예약 · 구매함 · 도감, 월별 지출 — 건담 작품 · 기체, 베이 블레이더 · 부품 · 조합, 포켓몬, Fate 서번트, 마도카 캐릭터 |
| 상품 상세 | 공식 사진 · 일본 정가 · 국내 시세 · 공식 페이지 · 내 기록(구매가 · 산 날 · 보관 장소 · 메모) · 공유 카드 |
| 메자스타 | 배틀 추천 · 카메라 · 순위 · 배틀 기록 · 통계 · QR 지갑 (화면 끝 손잡이) |
| 베이블레이드 X | 조합 · 저장 · 덱 · 배틀 기록 · 통계 · 블레이드 카메라 (화면 끝 손잡이) |
| 홈 화면 위젯 | 메자스타 · 베이블레이드 X · 카메라 — 아무 크기로 끌고, 보일 기능을 고른다. 1×1 은 누르면 고르는 창 (서랍 › 위젯) |
| 알림 | 내 채널의 새 상품 · 재판 · 발매일 변경, 직접 만든 조건(채널 · 작품 · 종류) |
| 친구 | `@아이디`로 친구 맺기, 서로의 컬렉션 · 사진 벽 보기 |
| 넓은 화면 | 폴드를 펴면 반반 화면. 탭 자리를 고른다 — 옆 띠(왼쪽 · 오른쪽) 또는 아래 탭 바(왼쪽 칸 · 전체 · 오른쪽 칸) |

## 화면 갤러리

| 홈 | 상품 상세 | 도감 | 넓은 화면 |
|---|---|---|---|
| ![홈](docs/screenshots/02_home.png) | ![상세](docs/screenshots/03_detail.png) | ![도감](docs/screenshots/04_guide.png) | ![넓은 화면](docs/screenshots/05_wide.png) |

| 홈 화면 위젯 | 위젯 설정 | 베이블레이드 X 통계 | 탭 자리 |
|---|---|---|---|
| ![위젯](docs/screenshots/06_widgets.png) | ![위젯 설정](docs/screenshots/07_widget_edit.png) | ![베이 통계](docs/screenshots/08_bey_stats.png) | ![탭 자리](docs/screenshots/09_tab_side.png) |

## 설치 · 업데이트

- APK: 이 저장소 릴리스 [`apk-latest`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest) (arm64). 설치한 뒤에는 앱이 새 판을 알려 주고 그 자리에서 받습니다.
- `main` 에 푸시하면 GitHub Actions(`.github/workflows/android-apk.yml`)가 둘 중 하나로 보냅니다 ([AGENTS.md](AGENTS.md) "릴리스와 패치").
  - 다트 코드(`lib/`)만 바뀌었으면 **패치**(Shorebird 코드 푸시): 새로 설치하지 않고, 앱이 뒤에서 받아 다음에 열 때 적용합니다.
  - 네이티브 · 플러그인 · 자산 · `pubspec` 이 바뀌었으면 서명된 **새 APK** `1.1.<실행 번호>`. 커밋 제목에 `[minor]` 가 있으면 업데이트 알림을 띄우지 않습니다.
- 위험한 변경(네이티브 · 플러그인)은 다른 가지에 올려 `gh workflow run android-apk.yml --ref <가지>` 로 시험 빌드만 해 봅니다 (릴리스 · Shorebird 는 건드리지 않음).

## 개발 (5분 시작)

```bash
flutter pub get
dart analyze lib test tool     # 경로에 한글이 있으면 flutter analyze 가 멈춘다 → dart analyze
flutter test                   # 진짜 서버에 닿지 않는다 (test/support/fake_backend.dart)
```

- `flutter test` 도 한글 경로에서 멈출 수 있어, 영문 경로의 worktree 에서 돌립니다.
- 웹 미리보기(`flutter run -d chrome`)에서는 공식 사이트 사진이 CORS 로 안 보입니다 — 폰에서는 보입니다.
- 서명 키는 저장소 밖, GitHub Actions secrets 에만 있습니다.
- Supabase SQL 은 `docs/supabase-v3-*.sql` — 돌리는 순서는 AGENTS.md.

## 무엇이 들어 있나

<details>
<summary>폴더</summary>

```
lib/
├── data/       받기 · 캐시 · 파싱 · 저장 (catalog · gunpula · user_store …)
├── logic/      규칙 — 순수 Dart (찾기 · 필터 · 레벨 · 베이 조합 …)
├── sync/       계정 · 동기화 · 친구 · 사진 공유 (Supabase)
├── notifications/ · background/   알림 규칙 · 백그라운드 확인
├── widgets/    공용 조각 (화면은 lib/widgets.dart 하나만 import)
└── screens/    화면 (a_ 홈 … w_ 첫 실행) — 파일 맨 위에 요소 번호 대응표
test/           테스트 (test/fixtures/sample-db.json = 화면 테스트용 예시 데이터)
tool/           스크린샷 · 디자인 가이드 · 앱 아이콘 만들기
docs/           디자인 가이드 · Supabase SQL · 스크린샷
```

</details>

## 문서 지도

| 문서 | 무엇이 있나 |
|---|---|
| [AGENTS.md](AGENTS.md) | 구조 · 데이터 약속 · 비밀 · 릴리스와 패치 · 작업 방식 (AI 와 같이 작업할 때의 규칙) |
| [docs/디자인가이드.md](docs/디자인가이드.md) | 화면 목록 · 요소 번호(코드 주석 `// D-6 P03` 과 같은 번호) · 디자인 규칙. `python tool/make_guide.py .` 로 다시 만든다 |
| [docs/terms.md](docs/terms.md) | 화면에 쓰는 말 · 번역 용어표 |
| [docs/update-notes.md](docs/update-notes.md) | 앱이 업데이트 때 보여 주는 「바뀐 점」 |
| `docs/supabase-v3-*.sql` | Supabase 표 · 권한 규칙 (돌리는 순서는 AGENTS.md) |
| 스크린샷 | `flutter test tool/screenshots_test.dart` → `docs/screenshots/` |

## 기술 스택

- Flutter 3.47 · Dart 3 — 안드로이드 (폴드 · 태블릿 반반 화면 포함)
- 상품 데이터: [Gunpula](https://github.com/mdefitko777/Gunpula) — GitHub Actions 가 공식 사이트에서 매일 모아 GitHub Pages JSON 으로
- 내 기록: 기기 파일 + Supabase 계정 동기화 (로그인할 때만)
- 사진 찾기: 기기 안 이미지 모델(SigLIP2 · LiteRT) — 사진을 서버로 보내지 않는다
- 홈 화면 위젯: 안드로이드 AppWidget + MethodChannel
- 배포: GitHub Actions 서명 APK + Shorebird 패치

## 기말 제출판 (`v3/final` · `v2.0`)

GAI3008 기말 과제는 이 `main` 을 덮지 않고 [`v3/final`](https://github.com/mdefitko777/hobby-atlas-v3/tree/v3/final) 분기에서 했고, 태그 [`v2.0`](https://github.com/mdefitko777/hobby-atlas-v3/tree/v2.0) 으로 냈습니다.
실제 사용자의 폰에 수업용 서버 설정 · 예시 기록이 들어가지 않게 하려는 것입니다.
그 분기에만 있는 것: json-server `/purchases` · Provider · 서버에 있는 기록 화면 · 다크패턴 예시 · 시연판 「HA 기말」.
자세한 차이는 [그 분기의 README](https://github.com/mdefitko777/hobby-atlas-v3/tree/v3/final#main-과-이-분기).

## 개인정보 주의

- 키 · 비밀번호 · 서명 키는 저장소에 두지 않는다. 서명 키는 GitHub Actions secrets 에만 있다.
- `config/supabase.json` 의 값은 앱 안에 넣도록 만든 공개용 anon key 다. 데이터는 서버의 권한 규칙(RLS)이 지킨다.
- 스크린샷에는 실제 사용자의 이름 · 사진 · 기록을 넣지 않는다.
- 상품 사진과 이름은 각 공식 사이트의 것이다. 앱은 주소만 받아 보여 준다.
