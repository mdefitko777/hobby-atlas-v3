<div align="center">

# Hobby Atlas

[한국어](../../README.md) · [简体中文](README.zh-CN.md) · **English**

An Android app to see official products · release dates · news for Gunpla · Beyblade X · Pokémon · Fate · Madoka Magica · Armored Core · LEGO in one place,<br>
and to log your collection with likes · purchases · picture books.

<img src="../screenshots/hero.png" alt="Home · product detail · widgets · widget settings" width="860">

</div>

> This is a translation of the Korean README, slightly shortened. The Korean version is the reference.

Two phones use this app every day. Whatever is pushed to `main` goes straight to them.

## Features

| Tab · screen | What it does |
|---|---|
| Home | Teaser banners for my channels (official first, unofficial news marked 「비공식」) · new items · coming soon |
| Search | Find by name or description; with no query, browse all / by type / by generation |
| Camera | Find a product from a photo · barcode · album · shared image (on-device image model, works offline) |
| Calendar | Release dates and teasers by date |
| Collection | Likes · pre-orders · purchases · picture books · monthly spending |
| Product detail | Official photos · Japanese list price · Korean market price · official page · my record · share card |
| Mezastar | Battle suggestions · camera · rankings · match log · stats · QR wallet |
| Beyblade X | Combos · saved · decks · match log · stats · blade camera |
| Home-screen widgets | Mezastar · Beyblade X · Camera — any size, choose the tools shown; 1×1 opens a chooser |
| Alerts · friends | New items · reissues · date changes for my channels; add friends by `@id` and see each other's collections |
| Large screens | Two panes on an unfolded Fold; choose where the tabs go (side strip left/right, or bottom bar under the left pane · full width · right pane) |

## Install · update

- APK: this repo's [`apk-latest`](https://github.com/mdefitko777/hobby-atlas-v3/releases/tag/apk-latest). Once installed, the app announces new versions and downloads them in place.
- A push to `main` makes GitHub Actions ship a patch (Dart-only changes) or a new APK.

## Development

```bash
flutter pub get
dart analyze lib test tool
flutter test
```

## Final submission (`v3/final` · `v2.0`)

The GAI3008 final project did not overwrite `main`. It was done on the [`v3/final`](https://github.com/mdefitko777/hobby-atlas-v3/tree/v3/final) branch and submitted as tag `v2.0`, so class-only server settings and example records never reach the real users' phones.

## Privacy

- No keys, passwords or signing keys in the repo. The signing key lives only in GitHub Actions secrets.
- Screenshots never show real users' names, photos or records.
