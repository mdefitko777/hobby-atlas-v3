<div align="center">

# Hobby Atlas

[한국어](../../README.md) · [简体中文](README.zh-CN.md) · **English**

Gunpla · Beyblade X · Pokémon goods — see new items from many official sites in one app, and log what you bought.<br>
GAI3008 final submission · Zheng Bowen · tag `v2.0`

<img src="../final/hero.png" alt="Home · product detail · home-screen widgets · Beyblade stats" width="860">

</div>

> This is a translation of the Korean README, slightly shortened. The Korean version is the reference.

## main and this branch

**This app has real users today.** Two phones use it every day. A push to `main` makes GitHub Actions build a new APK, and the app on those phones updates itself.

So the final project was not put on `main`: class-only server settings and example records must not reach the real users' phones. The final work lives on the `v3/final` branch and is submitted as tag `v2.0`.

| | `main` (in real use) | `v3/final` (final submission · `v2.0`) |
|---|---|---|
| Who uses it | 2 real users, daily | Professor · TA · presentation |
| App | `com.mdefitko.hobbyatlas` "Hobby Atlas" | Demo build `com.mdefitko.hobbyatlas.final` "HA 기말", installed next to the real app |
| Server | Supabase account sync | **json-server** `/purchases` (required). The Supabase config file is removed |
| State | The app's own ChangeNotifier | **Provider** from the top of the app |
| Example records | None | Added on first launch: 6 purchases · 26 Mezastar plays · 4 Beyblade combos · 1 deck · 16 battles |
| Updates | Both phones update after a push to `main` | Auto-update off; install the APK directly |
| Final-only screens | None | Settings › Developer › json-server · records on the server (4 states) · dark pattern example |
| Developer section | Admin account + tap the version 7 times | Tap the version 7 times (no password); open from the start in the demo build |

**Same on both:** every screen and feature. Features added to `main` later (home-screen widgets, Beyblade X tools, tab position, …) were carried over to this branch commit by commit.

## 1. About the app

- See new items · release dates · news from many official sites on one screen.
- Take a photo of a box to find which product it is.
- Log what you bought with price · date · storage place · note.
- Log Mezastar and Beyblade X matches one by one, then see stats and suggestions for the next match.
- Tap a home-screen widget to open a tool directly.

The midterm app (hobbyDB v2) was a screen prototype with 24 mobile suits and 24 kits. The final app reads real product data collected daily from official sites and reads/writes my records to json-server.

## 2. Problem and goal

- **Who:** people who collect hobby goods from several brands.
- **Pain 1:** checking new items and release dates means opening each brand's site, mostly in Japanese.
- **Pain 2:** forgetting what you already own, buying twice, not knowing how much you spent.
- **Lowest point:** standing in a shop holding a box, not sure if you already have it.
- **Goal:** one app for products and news from many official sites, plus a log of what you bought and spent.
- **Success criteria:** "find a product → write a record → check it in the collection and on the server" works on a real phone, within 2 minutes; invalid values (text · negative · too large) are not saved.

## 3. Technologies

| Technology | Where | What it does |
|---|---|---|
| Future · async/await | `lib/data/catalog.dart` · `lib/data/purchase_repository.dart` | The screen doesn't freeze while waiting for the network |
| Form · validation | `lib/screens/d_my_record.dart` · `lib/logic/form_rules.dart` | Price: a number from 0 to 10,000,000 KRW; server address format check |
| FutureBuilder, 4 states | `lib/screens/k_server_records.dart` | Loading · error + retry · empty · data |
| Provider | `lib/main.dart` · `lib/marks.dart` · `lib/sync/purchase_server_sync.dart` | A change in the detail screen updates home · collection · monthly spending |
| json-server | `server/db.json` · `lib/data/purchase_repository.dart` | `GET · POST · PATCH · DELETE /purchases` |
| Animation + reduce motion | `lib/widgets/routes.dart` · `lib/theme.dart` | Detail slides in from the right; no motion when the phone's "Remove animations" is on |
| Dark pattern example | `lib/widgets/dark_pattern_demo.dart` | A pre-checked box — the bad and the honest version side by side |
| Screen guides · first-run channel pick | `lib/widgets/coach.dart` · `docs/coach-text.md` · `lib/screens/w_first_run_screen.dart` | Pick channels on first launch. The first visit to a screen circles a few buttons with an arrow and a sentence; ? pages through all of them |
| Platform channel · widgets | `HomeWidgets.kt` · `lib/home_widgets.dart` | 3 home-screen widgets; choose which tools they show |
| AI | `lib/ml/visual_search.dart` (on-device image model) · development with Claude Code | `AI:` line in commits |

## 4. Design and implementation

- Screens only show things and take input; `UserStore` is the single source of truth for my records.
- Records are saved on the phone first; when json-server is on, `PurchaseServerSync` syncs them, and the later change (`updatedAt`) wins.
- Product data comes from a separate repo, [Gunpula](https://github.com/mdefitko777/Gunpula): GitHub Actions collects it from official sites daily and publishes it to GitHub Pages.
- Following one value: detail › my record › price → `form_rules.dart` → `UserStore.setRecord` → `PATCH /purchases/:id` → `server/db.json`.

## 5. Verification and reflection

- **Automated tests:** `flutter test` 1,243 passed, `dart analyze` 0 issues.
- **Real device:** Samsung Galaxy Z Fold6 (Android 16). POST · PATCH evidence in [docs/final/실기기.md](../final/실기기.md).
- **User reviews:** [docs/final/리뷰.md](../final/리뷰.md).
- **Known limits:** photo search recognizes the mobile suit but not the grade (HG · RG · MG), so it shows several candidates to pick from. json-server runs on a laptop; a real phone reaches it over USB.

## 6. How to run

```bash
npx json-server@0.17.4 --watch server/db.json --port 3000   # server
flutter pub get && flutter run                                # app
flutter build apk --release --dart-define=CLASS_DEMO=true     # final demo build "HA 기말"
dart analyze lib test tool && flutter test                    # checks
```

Real phone over USB: run `adb reverse tcp:3000 tcp:3000`, then set the server address to `http://localhost:3000`.

## 7. References and AI use

- Flutter · provider · http · json-server 0.17.4 · Material 3 · Nielsen's 10 usability heuristics · [final guide](https://hongsw.github.io/gai3008-final-starter/guide/)
- Data: official sites → [Gunpula](https://github.com/mdefitko777/Gunpula) (my own data repo).
- Final-project commits end with `AI: tool / accepted / changed / dropped`. No AI-generated text or images appear in the app's screens.
