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

The Gemini model (`gemini-3.7-flash`) is set in code (`GeminiClient.builtInModel`); users see a simple chat assistant with no provider, model or key settings.

## Parity pass with Hydrogen for Android (status: WRITTEN, NOT COMPILED)
No Xcode or Swift compiler was available, so these files were only syntax-checked (tree-sitter), never built. Expect compile fixes on the first Xcode build.

Added: `Features.swift` (settings, privacy rules, site search shortcuts, website appearance CSS, reader Night/mono/justified, playback speed, Mini Player logic, tab and import helpers), `Recap.swift` + `RecapEngine.swift` + `Achievements.swift` (Hydrogen Weekly/Annual engine, 12 personalities, 34 badges, 10 awards; same JSON as Android), `RecapViews.swift` (story player, achievements, archive, share cards as PNG/text/copy with hide options, Home cards), `RecapNotifications.swift` (real scheduled local notifications, opt-in), `SharedSync.swift` (the shared versioned sync document, merge, conflicts), `FeaturesViews.swift` (settings screen). `BrowserStore` hooks record real events and apply privacy rules.

Also added: expandable address bar (command bar), Customise Home menu (Control-Center-style editor), App Icon page with 25 alternate icons.

Also added: grid/list tab switcher (search, sort, multi-select, Duplicate Tab), Mini Player bar, keyboard-shortcut sheet (⌘ /), Site settings page, shared-sync file export/merge, and four WidgetKit widgets (Search, Quick actions, Bookmarks, Frequent sites; target `HydrogenWidgets`).

Needs your setup: the widgets' Bookmarks and Frequent-sites lists need the App Group `group.com.thebrowser.hydrogen` enabled for both targets in your Apple developer account (without it they show "Open Hydrogen once to fill this widget"). An unsigned CI build works but those two lists stay empty.

Still not done on iOS: arrow-key navigation inside the tab switcher (needs iOS 17 APIs), find-in-page entry in the Home menu, per-site blocking overrides beyond protection on/off (iOS uses global content rules).
