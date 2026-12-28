# Parity with BrowserAS (Android)

Last compared: 27 December 2026. Found by searching both codebases, so it may not be exhaustive.

## Ported in this pass
- Fill logo loading style, with the Hydrogen mark or the chosen app icon (start level goes by connection type; iOS has no speed estimate)
- Mini Player: close, swipe away, turn off on all sites
- Home menu: grouped options, more actions, "Specific page" for the Settings entry
- Settings grouped into Android's sections, with settings search
- App-wide font (Default, Serif, Rounded, Monospace), and "Same font as Hydrogen" in Daily Hydrogen
- Open articles in Reader view automatically (off by default)
- Hide bars while scrolling (off by default)
- Choose, hide and reorder toolbar buttons (either side of the address bar)
- Link preview window on long press
- Recent pages on Home
- Coloured find in page and the summarise gesture (already there)
- Google Docs focus mode (needs the desktop version of Docs)
- Tab hover preview (pointer only; no memory figure, WebKit doesn't report one)
- Daily Hydrogen: what a company link opens, and story order
- Shared bookmark folders, in the same text format as Android
- Telemetry: opt-in, counted on the device, never sent; crash kinds come from Apple's MetricKit

## Still missing on iOS
- Nothing from the last comparison. Android changes made since then are not covered.

## Limited by the platform
- Auto VPN: iOS does not let one app switch another VPN app on
