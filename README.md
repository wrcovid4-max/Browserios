# Hydrogen — iOS

This repository contains the unified Apple iOS/iPadOS implementation of Hydrogen. The Android app remains in [BrowserAS](https://github.com/wrcovid4-max/BrowserAS).

## One app, one source of truth

The canonical application is the original, feature-rich SwiftUI implementation in `apple/TheBrowser/`. The previous lightweight iOS implementation has been retained under `archive/ios-generation/` for reference, but it is not part of the build target.

The two generations were not safe to compile together unchanged: they declared duplicate `HydrogenApp`, `BrowserStore`, `BrowserTab` and other shared types. The unified target uses the original app's state model and feature architecture, while carrying forward selected refinements from the later iOS pass:

- Permanent Home toolbar action that returns the current tab to the start page.
- Full URL visibility with horizontal scrolling in the address control.
- Adaptive material toolbar styling.
- Appearance first and Security second in Settings.
- Per-section information affordances in Settings.
- Compact 68-point vertical tab rail at intermediate/foldable window widths, with tab hide/restore controls.
- The richer original functionality remains the source of truth: Spaces, Profiles, tab groups, bookmarks, Air Traffic Control, Security & Privacy Centre, permissions, passwords, downloads, reader, PDF tools, Gemini, extensions and sync.

## Shared Android/iOS data and token

The original Apple models and sync schema are retained. Both apps should use the same backend/token value supplied at runtime. Do not hard-code or commit a live API key or shared token. Apple credentials belong in Keychain; Android credentials belong in Android Keystore.

## Generate and build

Install Xcode and XcodeGen, then from the repository root:

```sh
brew install xcodegen
xcodegen generate --spec project.yml
xcodebuild -project Hydrogen.xcodeproj -scheme Hydrogen -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The GitHub Actions workflow performs the same project generation and simulator build. The project merge has not yet been validated by a successful Xcode build or device run.

## API keys (never committed)
Pass `GEMINI_API_KEY`, `TWELVE_DATA_API_KEY` and `FX_API_KEY` as build settings (`xcodebuild ... KEY=value`) or GitHub Actions secrets.
Without them the matching feature shows a "not set up in this build" message.

`GEMINI_MODEL` (optional build setting) picks the Gemini model. Only the developer sets it; users see a simple chat assistant with no provider, model or key settings.
