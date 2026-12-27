<div align="center">

# Hobby Atlas

[한국어](../../README.md) · [简体中文](README.zh-CN.md) · **English**

An Android app that brings official products, release dates and news for Gunpla · Beyblade X · Pokémon · Fate · Madoka Magica · Armored Core · LEGO into one place,<br>
and records your collection with likes, purchases and picture books.

<img src="../screenshots/hero.png" alt="Home · product detail · picture book · home-screen widgets" width="860">

</div>

> Translated from the Korean README. The Korean version is the reference.

## Contents

- [Overview](#overview)
- [Features](#features)
- [Install](#install)
- [Development](#development)
- [Release](#release)
- [Project structure](#project-structure)
- [Architecture](#architecture)
- [Data sources and rights](#data-sources-and-rights)
- [Security and privacy](#security-and-privacy)

## Overview

The current version is **Hobby Atlas 1.3.0**. Version 1.3.0 reorganizes the screens. The bottom tabs are now Home · Category · 📷 · Guide · Collection. Search is a single 🔍 in the top bar, and it searches within the page you are on. The calendar moved into Home, and My Page is the first Collection tab. Home has a new "pre-order closing" timeline, and every product cell shows "price · release month". All features of earlier versions are kept.

Hobby Atlas is a personal Android app. It gathers hobby product information scattered across official sites into one app, and stores your collection records on the device and in your account.

- Product data is collected daily from official sites by the [Gunpula](https://github.com/mdefitko777/Gunpula) repository and published as JSON on GitHub Pages. The app downloads only the channels you pick.
- Collection records are stored on the device and, once signed in, synced to other devices through a Supabase account.
- The `main` branch is the release branch. A push makes GitHub Actions deliver either a new APK or a Shorebird patch to installed apps.

## Features

| Screen | What it does |
|---|---|
| Home | Teaser banners for your channels (official news first, unofficial news marked 「비공식」), new items, upcoming releases. Like or mark as purchased right on the photo |
| Search | Find by name or description. With no query, browse all / by type / by generation, or group by mobile suit |
| Camera | Find a product from a photo, barcode, album or shared image. Uses an on-device image model and works offline |
| Calendar | Release dates and teasers (official and unofficial) by date |
| Collection | Likes, pre-orders, purchases, picture books and monthly spending |
| Product detail | Official photos, Japanese list price, Korean market price, official page, your record (price, date, storage, memo), share card |
| Mezastar | Battle suggestions, camera, rankings, match log, stats, QR wallet |
| Beyblade X | Combos, saved builds and decks, match log, stats, blade camera |
| Pokémon map | A 3D map of Kanto. Tap a place to see the Pokémon found there standing on the map; tap a Pokémon to hear its cry and fly to it |
| Home-screen widgets | Mezastar, Beyblade X and Camera, resizable, with the tools you choose |
| Notifications | New items, re-releases and date changes for your channels, plus custom rules (channel, series, type) |
| Friends | Add friends by `@id` and view each other's collections and photo walls |
| Wide screens | Two panes on an unfolded foldable, with a choice of tab position |

## Install

1. Download the Hobby Atlas 1.3.0 APK from the [`v1.3.0`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/v1.3.0) release and install it (arm64 Android devices). The newest build is on [`apk-latest`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest).
2. The app announces later updates and installs them in place. Updates that change only Dart code are applied automatically on the next launch.

## Development

Requirements: Flutter 3.47 (Dart 3), Android SDK, JDK 17 or later.

```bash
flutter pub get
dart analyze lib test tool
flutter test
```

- Tests never contact real servers; the fake backend is `test/support/fake_backend.dart`.
- `flutter analyze` and `flutter test` can hang on paths containing Korean characters. Use `dart analyze`, and run tests from a worktree on an ASCII path.
- In the web preview (`flutter run -d chrome`) official product photos are blocked by CORS; they show on a real device.
- Supabase tables and row-level security rules are in `docs/supabase-v3-*.sql`; see [AGENTS.md](../../AGENTS.md) for the order.

## Release

On a push to `main`, [`.github/workflows/android-apk.yml`](../../.github/workflows/android-apk.yml) picks the delivery method from the changed files (decided by `tool/release_plan.dart`).

| Changed | Delivery |
|---|---|
| Dart code (`lib/`) only | **Shorebird patch**, downloaded in the background and applied on the next launch |
| Native code, plugins, assets, `pubspec` | A new signed **APK** on `apk-latest` |
| Docs or tests only | Nothing is released |

- A commit title containing `[minor]` suppresses the update notice.
- Risky changes go to another branch first: `gh workflow run android-apk.yml --ref <branch>` builds without publishing anything.
- The signing key and Shorebird token live only in GitHub Actions secrets.

## Project structure

```
lib/
├── data/            download · cache · parse · store
├── logic/           pure Dart rules (search · filters · levels · Beyblade combos …)
├── sync/            account · sync · friends · photo sharing (Supabase)
├── notifications/   notification rules
├── background/      background checks
├── widgets/         shared widgets
└── screens/         screens (a_ home … w_ first run)
test/                tests
tool/                screenshots · design guide · app icon · data table generators
docs/                design guide · Supabase SQL · screenshots · glossary
```

## Architecture

```
Official sites ──(daily, GitHub Actions)──▶ Gunpula ──(GitHub Pages JSON)──▶ App
                                                                             │
                                        Device storage ◀── collection ───────┤
                                                                             │
                              Supabase (sync and friends when signed in) ◀───┘
```

- **Image search** runs a SigLIP2 model (LiteRT) on the device; photos are never uploaded.
- **Pokémon map** files are built in a separate repository and stored in Supabase Storage. The app downloads only changed files and serves them to a WebView from a local server on the device.

## Data sources and rights

- Product photos, names and prices belong to each manufacturer's official site. The app only displays them from their addresses.
- Pokémon names, Pokédex data, artwork and cries come from [PokeAPI](https://pokeapi.co). Pokémon rights belong to Nintendo, Creatures, GAME FREAK and The Pokémon Company.
- This is an unofficial personal project, not affiliated with any of these companies, and it is not sold or monetized.

## Security and privacy

- Keys, passwords and the signing key are never stored in the repository.
- The values in `config/supabase.json` are the public anon key meant to ship in the app; data is protected by row-level security on the server.
- Screenshots never contain real users' names, photos or records.
