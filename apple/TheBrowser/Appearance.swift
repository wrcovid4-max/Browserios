import SwiftUI
import UniformTypeIdentifiers

struct ThemeSettings: Codable, Hashable {
    var mode = "default"             // default | color | gradient | image
    var colorArgb: Int64 = 0xFFF5F5F8
    var gradientA: Int64 = 0xFF6C5CE7
    var gradientB: Int64 = 0xFF0984E3
    var imageFile: String? = nil     // copied into Application Support
    var imageDim = 0.25
    var applyToSidebar = true
    var useSpaceColour = false
    var accentArgb: Int64 = 0
}

/// The typeface used by Hydrogen's own screens (websites keep theirs).
enum AppFont {
    static let key = "appFont"
    static let options = [("default", "Default"), ("serif", "Serif"), ("rounded", "Rounded"), ("mono", "Monospace")]
    static func design(_ id: String) -> Font.Design? {
        switch id {
        case "serif": .serif
        case "rounded": .rounded
        case "mono": .monospaced
        default: nil
        }
    }
}

enum ThemePresets {
    static let gradients: [(name: String, a: Int64, b: Int64)] = [("Aurora", 0xFF6C5CE7, 0xFF00B894), ("Sunset", 0xFFFF7675, 0xFFFDCB6E), ("Ocean", 0xFF0984E3, 0xFF74B9FF), ("Forest", 0xFF00B894, 0xFF55EFC4), ("Berry", 0xFFE84393, 0xFF6C5CE7), ("Slate", 0xFF2D3436, 0xFF636E72), ("Peach", 0xFFFAB1A0, 0xFFFFEAA7), ("Midnight", 0xFF0B1030, 0xFF16235A)]
    static let colours: [Int64] = [0xFFF5F5F8, 0xFFFFF8E1, 0xFFE3F2FD, 0xFFE8F5E9, 0xFFFCE4EC, 0xFF1B1B1F, 0xFF0B1030, 0xFF263238]
    static let accents: [Int64] = [0xFF6C5CE7, 0xFF0984E3, 0xFF00B894, 0xFFE17055, 0xFFD63031, 0xFFE84393, 0xFFFDCB6E, 0xFF636E72]
}

/// Backdrop behind the sidebar, toolbar and start page. Web pages keep their own background.
struct ThemedBackground: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        let t = store.state.settings.theme
        ZStack {
            Color.clear
            if t.useSpaceColour { LinearGradient(colors: [Color(argb: store.activeSpace.colorArgb).opacity(0.35), .clear], startPoint: .top, endPoint: .bottom) }
            else if t.mode == "color" { Color(argb: t.colorArgb) }
            else if t.mode == "gradient" { LinearGradient(colors: [Color(argb: t.gradientA), Color(argb: t.gradientB)], startPoint: .topLeading, endPoint: .bottomTrailing) }
            else if t.mode == "image", let img = store.backgroundImage {
                #if canImport(UIKit)
                Image(uiImage: img).resizable().scaledToFill()
                #else
                Image(nsImage: img).resizable().scaledToFill()
                #endif
                Color.black.opacity(t.imageDim)
            }
        }.ignoresSafeArea()
    }
}

struct AppearanceSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var picking = false
    @AppStorage(AppFont.key) private var appFont = "default"
    var body: some View {
        let t = store.state.settings.theme
        Form {
            Section {
                NavigationLink("App Icon") { AppIconView() }
                Picker("Font", selection: $appFont) { ForEach(AppFont.options, id: \.0) { Text($0.1).tag($0.0) } }
            } header: { Text("Personalise") } footer: { Text("The font applies to Hydrogen's own screens. Websites keep theirs.") }
            Section("Background") {
                Picker("Style", selection: $store.state.settings.theme.mode) { Text("Default").tag("default"); Text("Colour").tag("color"); Text("Gradient").tag("gradient"); Text("Picture").tag("image") }.pickerStyle(.segmented)
                if t.mode == "color" { swatches(ThemePresets.colours, selected: t.colorArgb) { store.state.settings.theme.colorArgb = $0 } }
                if t.mode == "gradient" { ScrollView(.horizontal) { HStack { ForEach(ThemePresets.gradients, id: \.name) { g in RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: [Color(argb: g.a), Color(argb: g.b)], startPoint: .leading, endPoint: .trailing)).frame(width: 56, height: 34).overlay(t.gradientA == g.a && t.gradientB == g.b ? Text("✓").foregroundColor(.white) : nil).onTapGesture { store.state.settings.theme.gradientA = g.a; store.state.settings.theme.gradientB = g.b } } } } }
                if t.mode == "image" {
                    HStack { Button(t.imageFile == nil ? "Choose picture" : "Change picture") { picking = true }; if t.imageFile != nil { Button("Remove", role: .destructive) { store.removeBackgroundImage() } } }
                    HStack { Text("Darken"); Slider(value: $store.state.settings.theme.imageDim, in: 0...0.8) }
                    Text("The picture is copied into this app and never leaves your device.").font(.caption2)
                }
                Toggle("Tint with the active Space's colour", isOn: $store.state.settings.theme.useSpaceColour)
                Toggle("Let the background show through the sidebar", isOn: $store.state.settings.theme.applyToSidebar)
            }
            Section("Accent colour") {
                ScrollView(.horizontal) { HStack { Button("Follow Space") { store.state.settings.theme.accentArgb = 0 }.appButton(); swatches(ThemePresets.accents, selected: t.accentArgb) { store.state.settings.theme.accentArgb = $0 } } }
                Button("Reset appearance", role: .destructive) { store.removeBackgroundImage(); store.state.settings.theme = ThemeSettings(); appFont = "default" }
            }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Appearance")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image]) { r in if case .success(let u) = r { store.setBackgroundImage(u) } }
    }
    private func swatches(_ list: [Int64], selected: Int64, _ pick: @escaping (Int64) -> Void) -> some View {
        HStack { ForEach(list, id: \.self) { c in Circle().fill(Color(argb: c)).frame(width: 30, height: 30).overlay(selected == c ? Text("✓").foregroundColor(.white) : nil).onTapGesture { pick(c) } } }
    }
}

/// Settings → Toolbar & Home: the search bar, the Home menu and what you see while a page loads.
struct LayoutSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section("Home") {
                NavigationLink("Customise Home menu") { HomeMenuEditor() }
                Toggle("Show recent pages on Home", isOn: $store.state.settings.showRecents)
                if store.state.settings.showRecents { Stepper("Recent pages: \(store.state.settings.recentPagesCount)", value: $store.state.settings.recentPagesCount, in: 1...10) }
            }
            Section {
                NavigationLink("Toolbar buttons") { ToolbarEditor() }
                Toggle("Hide bars while scrolling", isOn: $store.state.settings.immersiveScroll)
            } header: { Text("Toolbar") } footer: { Text("Hidden bars come back when you scroll up.") }
            Section("Search bar") {
                Picker("Position", selection: $store.state.settings.searchBarPosition) { Text("Top").tag("top"); Text("Bottom").tag("bottom") }.pickerStyle(.segmented)
                Picker("Style", selection: $store.state.settings.searchBarStyle) { Text("Standard").tag("standard"); Text("Compact").tag("compact"); Text("Compact + page colour").tag("compact_color") }
                    .onChange(of: store.state.settings.searchBarStyle) { _ in store.activeSession?.refreshPageColor() }
                if store.state.settings.searchBarStyle != "standard" {
                    ForEach([("home", "Home"), ("back", "Back and forward"), ("tabs", "Tabs"), ("bookmark", "Bookmark star")], id: \.0) { item in
                        Toggle(item.1, isOn: Binding(
                            get: { store.state.settings.compactBarButtons.contains(item.0 == "back" ? "back" : item.0) },
                            set: { on in
                                var list = store.state.settings.compactBarButtons.filter { $0 != item.0 && !(item.0 == "back" && $0 == "forward") }
                                if on { list.append(item.0); if item.0 == "back" { list.append("forward") } }
                                store.state.settings.compactBarButtons = list
                            }))
                    }
                    Text("Buttons kept beside the compact bar. The menu (…) always stays.").font(.caption2)
                }
                Text("Compact shows just the site name in a slim pill. With page colour, the pill takes the colour of the website you are on; that colour is read from the page on this device only.").font(.caption2)
            }
            Section("Address bar") { Toggle("Expand long links automatically", isOn: $store.state.settings.features.autoExpandAddressBar) }
            NetworkSpeedSection()
            Section("Loading indicator") {
                Toggle("Show fun facts while loading", isOn: $store.state.settings.funFacts)
                Picker("Style", selection: $store.state.settings.progressStyle) { Text("Wavy bar").tag("bar"); Text("Circle on loading screen").tag("circle"); Text("Fill logo").tag("fill") }
                Text("Circle draws a wavy circle around the logo and the fun fact on the loading screen. The bar still shows for loads that have no loading screen.").font(.caption2)
                if store.state.settings.progressStyle == "fill" {
                    Picker("Logo to fill", selection: $store.state.settings.fillUsesAppIcon) { Text("Hydrogen logo").tag(false); Text("My app icon").tag(true) }
                    Text("Fill logo starts 75% full on Wi-Fi, 50% on mobile data, 25% in Low Data Mode and empty when offline.").font(.caption2)
                    TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
                        LogoFill(level: timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3, size: 96,
                                 useAppIcon: store.state.settings.fillUsesAppIcon)
                    }.frame(maxWidth: .infinity)
                }
            }
            Section("Loading bar colour") {
                let cur = store.state.settings.progressBarColor
                ScrollView(.horizontal) { HStack {
                    Button("Default") { store.state.settings.progressBarColor = "default" }.appButton()
                    ForEach([0xFF0F7B76, 0xFF1A73E8, 0xFF6C5CE7, 0xFF2E7D32, 0xFFF57C00, 0xFFD93025, 0xFFE91E63, 0xFFF9AB00, 0xFF000000, 0xFFFFFFFF] as [Int64], id: \.self) { c in
                        let hex = String(format: "#%06X", Int(c & 0xFFFFFF))
                        Circle().fill(Color(argb: c)).overlay(Circle().stroke(Color.secondary.opacity(0.4))).frame(width: 30, height: 30)
                            .overlay(cur.uppercased() == hex ? Text("✓").foregroundColor(c == 0xFFFFFFFF ? .black : .white) : nil)
                            .onTapGesture { store.state.settings.progressBarColor = hex }
                    }
                } }
                TextField("Custom colour (#RRGGBB)", text: Binding(get: { cur.hasPrefix("#") ? cur : "" }, set: { v in let t = v.trimmingCharacters(in: .whitespaces); if Color.fromSetting(t) != nil { store.state.settings.progressBarColor = t.uppercased() } }))
                ProgressView(value: 0.6).progressViewStyle(.linear).tint(Color.fromSetting(cur))
            }
            // The liquid uses the logo's own colours, so there is nothing to pick.
            .disabled(store.state.settings.progressStyle == "fill")
            .grayscale(store.state.settings.progressStyle == "fill" ? 1 : 0)
            .opacity(store.state.settings.progressStyle == "fill" ? 0.4 : 1)
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Toolbar & Home")
    }
}

/// Settings → Website appearance: how every website looks.
struct WebsiteAppearanceSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    private func look<T>(_ kp: WritableKeyPath<SiteAppearance, T>) -> Binding<T> {
        Binding(get: { store.state.settings.features.globalAppearance[keyPath: kp] }, set: { store.state.settings.features.globalAppearance[keyPath: kp] = $0; store.reapplySiteAppearance() })
    }
    var body: some View {
        Form {
            Section("All websites") {
                Picker("Font", selection: look(\.fontFamily)) { Text("Page's own").tag(""); Text("Georgia").tag("Georgia"); Text("Verdana").tag("Verdana"); Text("Courier").tag("'Courier New'") }
                Stepper("Text size \(store.state.settings.features.globalAppearance.fontScalePercent)%", value: look(\.fontScalePercent), in: 50...300, step: 10)
                Toggle("Dark webpages (photos keep their colours)", isOn: look(\.darkPage))
                Button("Reset website appearance", role: .destructive) { store.state.settings.features.globalAppearance = SiteAppearance(); store.state.settings.features.siteAppearance = [:]; store.reapplySiteAppearance() }
            }
            Section("Default page zoom") {
                HStack {
                    Slider(value: Binding(get: { Double(store.state.settings.defaultZoom) }, set: { store.state.settings.defaultZoom = Int($0) }), in: 50...200, step: 5,
                           onEditingChanged: { editing in if !editing { store.refreshShield() } })
                    Text("\(store.state.settings.defaultZoom)%").frame(width: 56, alignment: .trailing).monospacedDigit()
                }
                Button("Reset to 100%") { store.state.settings.defaultZoom = 100; store.refreshShield() }
                Text("Makes text bigger or smaller on every website, from 50% to 200%. Applies to open pages as well.").font(.caption2)
            }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Website appearance")
    }
}
