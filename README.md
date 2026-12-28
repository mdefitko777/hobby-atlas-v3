<div align="center">

# Hobby Atlas

**한국어** · [简体中文](docs/i18n/README.zh-CN.md) · [English](docs/i18n/README.en.md)

건프라 · 베이블레이드 X · 포켓몬 · Fate · 마도카 · 아머드 코어 · 레고의 공식 상품, 발매일, 새 소식을 한곳에서 보고<br>
좋아요 · 구매함 · 도감으로 컬렉션을 기록하는 안드로이드 앱

[![version](https://img.shields.io/badge/Hobby%20Atlas-1.3.0-1a73e8)](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/v1.3.0)
[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://docs.flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white)](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest)
[![Android APK](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml/badge.svg?branch=main)](https://github.com/mdefitko777/hobby-atlas-v3/actions/workflows/android-apk.yml)
[![data](https://img.shields.io/badge/data-Gunpula-6f42c1)](https://github.com/mdefitko777/Gunpula)

<img src="docs/screenshots/hero.png" alt="홈 · 상품 상세 · 도감 · 홈 화면 위젯" width="860">

</div>

## 목차

- [개요](#개요)
- [1.3.0 에서 바뀐 점](#130-에서-바뀐-점)
- [주요 기능](#주요-기능)
- [스크린샷](#스크린샷)
- [설치](#설치)
- [개발 환경](#개발-환경)
- [배포](#배포)
- [프로젝트 구조](#프로젝트-구조)
- [아키텍처](#아키텍처)
- [문서](#문서)
- [데이터 출처와 권리](#데이터-출처와-권리)
- [보안과 개인정보](#보안과-개인정보)

## 개요

현재 버전은 **Hobby Atlas 1.3.0** 입니다.

Hobby Atlas 는 개인용 안드로이드 앱입니다. 여러 공식 사이트에 흩어진 취미 상품 정보를 한 앱에서 보여 주고, 컬렉션 기록을 기기와 계정에 저장합니다.

- 상품 데이터는 [Gunpula](https://github.com/mdefitko777/Gunpula) 저장소가 매일 공식 사이트에서 모아 GitHub Pages 에 JSON 으로 올립니다. 앱은 사용자가 고른 채널의 파일만 받습니다.
- 컬렉션 기록은 기기에 저장되고, 로그인하면 Supabase 계정으로 다른 기기와 동기화됩니다.
- `main` 브랜치가 배포판입니다. 푸시하면 GitHub Actions 가 새 APK 또는 Shorebird 패치로 설치된 앱에 배포합니다.

## 1.3.0 에서 바뀐 점

1.3.0 은 화면 구성을 크게 바꾼 버전입니다. 이전 버전의 기능은 모두 그대로 있습니다.

- 아래 탭이 **홈 · 종류 · 📷 · 도감 · 컬렉션** 으로 바뀌었습니다.
- 검색은 위 줄의 🔍 하나로 합쳤습니다. 🔍 를 누르면 지금 보는 범위(분류 · 도감 · 내 것)에서 찾고, × 로 전체 검색으로 돌아갑니다.
- 캘린더는 홈 안의 탭이 되었습니다. My Page 는 컬렉션의 첫 탭이 되었습니다.
- 종류 탭은 HG · RG · MG 같은 분류 로고 탭으로 고르고, 상품을 작품별로 나누어 보여 줍니다.
- 도감 탭은 고르는 단계 없이 바로 도감을 엽니다.
- 홈에 「예약 마감」 줄이 생겼습니다. 오늘 마감은 빨강, 내일 마감은 주황으로 표시합니다.
- 모든 상품 칸의 이름 아래에 「가격 · 발매월」 줄이 생겼습니다.
- 서랍 · 내 정보 · 손잡이 판 · 태그스타 도구 줄 · QR 지갑의 모양을 바꾸었습니다.
- 도감 탭에서 포켓몬 옆 MEZASTAR · Frienda 로고를 누르면 태그 도감이 바로 열립니다.
- 베이블레이드 X 도감은 위 블레이더 그림 줄로, 종류는 블레이더별 묶음으로 봅니다.
- 필터에서 작품 · 라인을 로고로 고릅니다. 로고를 길게 누르면 그 항목을 뺄 수 있습니다.
- 상품 상세의 버튼이 시세 · 조립 설명서 · 내 것 세 칸이 되었습니다. 내 기록 · 예약 · 내 사진은 「내 것」에서 씁니다.
- 알림에서 친구 요청을 바로 수락하거나 거절할 수 있습니다.

## 주요 기능

| 화면 | 기능 |
|---|---|
| 홈 | 새 소식 · 캘린더 두 탭. 예고 배너(공식 소식 우선), 예약 마감, 새 상품, 발매 예정 상품. 사진 위에서 바로 좋아요 · 구매함 |
| 종류 | 분류 로고 탭(HG · RG · MG …)과 세부 탭. 상품을 작품별로 나누어 보고, 기체별로 묶어 보기 |
| 도감 | 채널마다 바로 열리는 도감. 건담 작품 · 기체, 베이블레이드 부품, 포켓몬, Fate 서번트, 마도카 캐릭터 |
| 검색 | 위 줄 🔍 하나. 지금 보는 범위에서 이름 · 설명 · 예고 · 기체를 찾는다 |
| 카메라 | 사진 · 바코드 · 앨범 · 공유받은 이미지로 상품 찾기. 기기 안의 이미지 모델로 인터넷 없이 동작 |
| 캘린더 | 홈 안의 탭. 발매일과 예고(공식 · 비공식)를 날짜별로 |
| 컬렉션 | My Page · 좋아요 · 예약 · 구매함. 프라모델 · 완성품 · 굿즈로 나누어 보기, 월별 지출 |
| 상품 상세 | 공식 사진, 일본 정가, 국내 시세, 공식 페이지, 내 기록(구매가 · 구매일 · 보관 장소 · 메모), 공유 카드 |
| 메자스타 | 배틀 추천, 순위, 배틀 기록, 통계, 하트, QR 지갑, 카메라 |
| 베이블레이드 X | 조합 · 저장 · 덱, 배틀 기록, 통계, 블레이드 카메라 |
| 포켓몬 지도 | 관동 지방 3D 지도. 장소를 누르면 그곳에 나오는 포켓몬이 지도 위에 나타나고, 포켓몬을 누르면 울음소리와 함께 카메라가 다가간다 |
| 홈 화면 위젯 | 메자스타 · 베이블레이드 X · 카메라. 크기를 자유롭게 바꾸고 보일 기능을 고른다 |
| 알림 | 고른 채널의 새 상품 · 재판 · 발매일 변경, 직접 만든 조건(채널 · 작품 · 종류) |
| 친구 | `@아이디`로 친구를 맺고 서로의 컬렉션과 사진 벽을 본다 |
| 넓은 화면 | 폴더블을 펼치면 두 칸 화면. 탭 위치(옆 띠 · 아래 탭 바)를 고를 수 있다 |

## 스크린샷

| 홈 | 상품 상세 | 도감 | 넓은 화면 |
|---|---|---|---|
| ![홈](docs/screenshots/02_home.png) | ![상세](docs/screenshots/03_detail.png) | ![도감](docs/screenshots/04_guide.png) | ![넓은 화면](docs/screenshots/05_wide.png) |

| 종류 (작품별) | 🔍 범위 검색 | 컬렉션 · My Page | 서랍 |
|---|---|---|---|
| ![종류](docs/screenshots/10b_category_works.png) | ![검색 범위](docs/screenshots/10c_search_scope.png) | ![컬렉션](docs/screenshots/12_collection.png) | ![서랍](docs/screenshots/13_friends_drawer.png) |

| 홈 화면 위젯 | 위젯 설정 | 베이블레이드 X 통계 | 탭 위치 |
|---|---|---|---|
| ![위젯](docs/screenshots/06_widgets.png) | ![위젯 설정](docs/screenshots/07_widget_edit.png) | ![베이 통계](docs/screenshots/08_bey_stats.png) | ![탭 위치](docs/screenshots/09_tab_side.png) |

## 설치

1. 릴리스 [`v1.3.0`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/v1.3.0) 에서 Hobby Atlas 1.3.0 APK 를 받아 설치합니다 (arm64 안드로이드 기기). 가장 새 빌드는 [`apk-latest`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest) 에 있습니다.
2. 이후 업데이트는 앱이 알려 주고 앱 안에서 받습니다. 다트 코드만 바뀐 업데이트는 다음 실행 때 자동으로 적용됩니다.

## 개발 환경

필요한 것: Flutter 3.47 (Dart 3), Android SDK, JDK 17 이상.

```bash
flutter pub get
dart analyze lib test tool
flutter test
```

- 테스트는 실제 서버에 접속하지 않습니다. 가짜 백엔드는 `test/support/fake_backend.dart` 에 있습니다.
- 경로에 한글이 있으면 `flutter analyze` · `flutter test` 가 멈출 수 있습니다. 이때는 `dart analyze` 를 쓰고, 테스트는 영문 경로의 worktree 에서 실행합니다.
- 웹 미리보기(`flutter run -d chrome`)에서는 공식 사이트 사진이 CORS 때문에 보이지 않습니다. 실제 기기에서는 보입니다.
- Supabase 표와 권한 규칙은 `docs/supabase-v3-*.sql` 에 있습니다. 실행 순서는 [AGENTS.md](AGENTS.md) 를 따릅니다.

## 배포

`main` 에 푸시하면 [`.github/workflows/android-apk.yml`](.github/workflows/android-apk.yml) 이 바뀐 파일을 보고 배포 방식을 정합니다. 판단은 `tool/release_plan.dart` 가 합니다.

| 바뀐 것 | 배포 방식 |
|---|---|
| 다트 코드(`lib/`)만 | **Shorebird 패치**. 다시 설치하지 않고, 앱이 뒤에서 받아 다음 실행 때 적용 |
| 네이티브 · 플러그인 · 자산 · `pubspec` | 서명된 **새 APK** 를 `apk-latest` 에 올림. 버전 이름은 `pubspec` 앞 두 자리 + 빌드 번호 |
| 문서 · 테스트만 | 배포하지 않음 |

- 커밋 제목에 `[minor]` 가 있으면 업데이트 알림을 띄우지 않습니다.
- 위험한 변경(네이티브 · 플러그인)은 다른 브랜치에 올리고 `gh workflow run android-apk.yml --ref <브랜치>` 로 시험 빌드만 합니다. 시험 빌드는 릴리스와 Shorebird 에 아무것도 올리지 않습니다.
- 서명 키와 Shorebird 토큰은 GitHub Actions secrets 에만 있습니다.

## 프로젝트 구조

```
lib/
├── data/            받기 · 캐시 · 파싱 · 저장 (catalog · gunpula · user_store …)
├── logic/           순수 Dart 규칙 (찾기 · 필터 · 레벨 · 베이 조합 …)
├── sync/            계정 · 동기화 · 친구 · 사진 공유 (Supabase)
├── notifications/   알림 규칙
├── background/      백그라운드 확인
├── widgets/         공용 위젯 (화면은 lib/widgets.dart 하나만 import)
└── screens/         화면 (a_ 홈 … w_ 첫 실행), 파일 맨 위에 요소 번호 대응표
test/                테스트 (test/fixtures/sample-db.json = 화면 테스트용 예시 데이터)
tool/                스크린샷 · 디자인 가이드 · 앱 아이콘 · 데이터 표 생성 스크립트
docs/                디자인 가이드 · Supabase SQL · 스크린샷 · 용어표
```

## 아키텍처

```
공식 사이트 ──(매일, GitHub Actions)──▶ Gunpula ──(GitHub Pages JSON)──▶ 앱
                                                                         │
                                          기기 저장소 ◀──── 컬렉션 기록 ─┤
                                                                         │
                                Supabase (로그인 시 동기화 · 친구) ◀─────┘
```

- **상품 데이터**: 고른 채널의 `split/kits-<채널>.json` 만 받고, `manifest.json` 의 갱신 시각으로 바뀌었는지 판단합니다.
- **컬렉션 기록**: 기기 파일이 기본이고, 로그인하면 Supabase 와 병합 동기화합니다. 서버 접근은 행 단위 권한 규칙(RLS)이 제한합니다.
- **이미지 검색**: SigLIP2 이미지 모델(LiteRT)을 기기에서 실행합니다. 사진은 서버로 보내지 않습니다.
- **홈 화면 위젯**: 안드로이드 AppWidget 과 MethodChannel.
- **포켓몬 지도**: 지도 파일은 별도 저장소에서 만들어 Supabase Storage 에 올립니다. 앱은 바뀐 파일만 받아 기기 안의 로컬 서버로 WebView 에 띄웁니다.

## 문서

| 문서 | 내용 |
|---|---|
| [AGENTS.md](AGENTS.md) | 구조 · 데이터 규약 · 비밀값 · 릴리스와 패치 · 작업 규칙 (기여 가이드) |
| [docs/디자인가이드.md](docs/디자인가이드.md) | 화면 목록, 요소 번호(코드 주석 `// D-6 P03` 과 같은 번호), 디자인 규칙. `python tool/make_guide.py .` 로 다시 만든다 |
| [docs/terms.md](docs/terms.md) | 화면 용어와 번역 용어표 |
| [docs/update-notes.md](docs/update-notes.md) | 업데이트 때 앱이 보여 주는 「바뀐 점」 |
| `docs/supabase-v3-*.sql` | Supabase 표 · 권한 규칙 |
| 스크린샷 | `flutter test tool/screenshots_test.dart` 로 `docs/screenshots/` 에 다시 만든다 |

## 데이터 출처와 권리

- 상품 사진 · 이름 · 가격은 각 제조사 공식 사이트의 것입니다. 앱은 주소를 받아 보여 주기만 합니다.
- 포켓몬 이름 · 도감 정보 · 그림 · 울음소리는 [PokeAPI](https://pokeapi.co) 의 데이터를 씁니다. 포켓몬 관련 권리는 Nintendo · Creatures · GAME FREAK · The Pokémon Company 에 있습니다.
- 이 앱은 위 회사들과 관계없는 비공식 개인 프로젝트이며, 판매하거나 수익을 내지 않습니다.

## 보안과 개인정보

- 키 · 비밀번호 · 서명 키는 저장소에 두지 않습니다. 서명 키는 GitHub Actions secrets 에만 있습니다.
- `config/supabase.json` 의 값은 앱에 넣도록 만든 공개용 anon key 입니다. 데이터는 서버의 권한 규칙(RLS)이 보호합니다.
- 스크린샷에는 실제 사용자의 이름 · 사진 · 기록을 넣지 않습니다.
