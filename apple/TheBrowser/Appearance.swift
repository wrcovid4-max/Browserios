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
    var body: some View {
        let t = store.state.settings.theme
        Form {
            Section("Loading and search") {
                Toggle("Show fun facts while loading", isOn: $store.state.settings.funFacts)
                Toggle("Open well-known sites directly (type \"youtube\")", isOn: $store.state.settings.searchToPage)
                Toggle("Block Google AI Overviews", isOn: $store.state.settings.blockAiOverviews)
            }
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
                ScrollView(.horizontal) { HStack { Button("Follow Space") { store.state.settings.theme.accentArgb = 0 }.buttonStyle(.bordered); swatches(ThemePresets.accents, selected: t.accentArgb) { store.state.settings.theme.accentArgb = $0 } } }
                Button("Reset appearance", role: .destructive) { store.removeBackgroundImage(); store.state.settings.theme = ThemeSettings() }
            }
            Section { Text("On iOS/iPadOS/macOS 26+, system bars, sheets and sidebars use Liquid Glass and pick up your background automatically.").font(.caption2) }
        }.formStyle(.grouped).navigationTitle("Appearance")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.image]) { r in if case .success(let u) = r { store.setBackgroundImage(u) } }
    }
    private func swatches(_ list: [Int64], selected: Int64, _ pick: @escaping (Int64) -> Void) -> some View {
        HStack { ForEach(list, id: \.self) { c in Circle().fill(Color(argb: c)).frame(width: 30, height: 30).overlay(selected == c ? Text("✓").foregroundColor(.white) : nil).onTapGesture { pick(c) } } }
    }
}