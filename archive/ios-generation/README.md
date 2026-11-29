# Hydrogen for iPhone and iPad

This is the native Apple-platform target for Hydrogen. It uses Apple's WebKit (WKWebView) and adapts to available window width: the compact layout is intended for a closed cover display, while the expanded layout adds an icon-only vertical tab rail for the larger unfolded display.

The Android application remains in the existing Gradle modules. The iOS target is a separate SwiftUI app and does not share Android WebView code.

Build the app by opening ios/Hydrogen.xcodeproj in Xcode and selecting the Hydrogen scheme.

iOS controls installed-app discovery and system default-app assignment. Hydrogen therefore delegates those choices to iOS rather than claiming it can enumerate or silently select arbitrary installed apps. Password AutoFill is managed by the operating system.
