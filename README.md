# KoPpoMai Control Point Creator (Georeferencer)


<img style="float: left; margin-right: 20px;" src="web/favicon.png" alt="Favicon" width="120"/>

This tool is designed for creating georeferencing control points for [KoPpoMai](https://apps.apple.com/jp/app/koppomai/id1659021039), an iOS application for map storytelling creation.

Flutter web app for placing paired control points on a web map and an illustrated map, then exporting them as JSON for `controlPoints.json`.

_Developed by Iori Sasaki, Akita University_

---

## Features

- Side-by-side web map and illustrated map
- Place paired control points and delete them
- JSON output with copy-to-clipboard button
- Designed for browser use (Flutter Web)

## Requirements

- Flutter SDK (3.x)
- Chrome (or another Flutter-supported browser)

## Quick Start

```sh
flutter pub get
flutter run -d chrome
```

## Usage

1. Upload an illustrated map.
2. Click a location on the web map and the corresponding spot on the image map.
3. Click "Add" to register the control point.
4. Use the top-left button to open the JSON output and copy it.

## Build (Web)

```sh
flutter build web --base-href /REPO_NAME/
```

## Deploy to GitHub Pages (using `docs/`)

1. Build the web app.
2. Copy the contents of `build/web` into `docs/` (so `docs/index.html` exists).
3. Commit and push.
4. GitHub Settings → Pages → Deploy from branch → `/docs`.

## Project Layout

- `lib/main.dart`: app UI and logic
- `assets/`: images (markers, base map)
- `web/`: web bootstrap files
