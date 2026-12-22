import SwiftUI
import UniformTypeIdentifiers

/// Settings → Tabs, privacy & more: the iOS side of the settings added on Android in the missing-features pass.
struct FeaturesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var kw = ""; @State private var nm = ""; @State private var tpl = ""
    @State private var exporting = false; @State private var importing = false
    @State private var syncFile = SyncFile(data: Data())
    private func bind<T>(_ kp: WritableKeyPath<FeatureSettings, T>, then: (() -> Void)? = nil) -> Binding<T> {
        Binding(get: { store.state.settings.features[keyPath: kp] }, set: { store.state.settings.features[keyPath: kp] = $0; then?() })
    }
    var body: some View {
        Form {
            Section { Picker("Tab switcher", selection: bind(\.tabSwitcherView)) { Text("Grid").tag("grid"); Text("List").tag("list") }
                Picker("Sort tabs", selection: bind(\.tabSwitcherSort)) { Text("Recent").tag("recent"); Text("Title").tag("title"); Text("Website").tag("domain"); Text("Order opened").tag("opened") } } header: { Text("Tabs") }
            Section {
                Toggle("Always Private Mode", isOn: bind(\.alwaysPrivate)); Toggle("Disable History", isOn: bind(\.disableHistory)); Toggle("Disable Bookmarks", isOn: bind(\.disableBookmarks))
                Toggle("Keep adult websites out of history", isOn: bind(\.excludeAdultFromHistory))
                ForEach(store.state.spaces) { sp in
                    Toggle("\(sp.emoji) \(sp.name) is a Private Space", isOn: Binding(get: { store.state.settings.features.privateSpaceIds.contains(sp.id) }, set: { on in
                        var l = store.state.settings.features.privateSpaceIds; l.removeAll { $0 == sp.id }; if on { l.append(sp.id) }; store.state.settings.features.privateSpaceIds = l }))
                }
            } header: { Text("Privacy") } footer: { Text("Private browsing data never reaches history, bookmarks, recaps or sync. Private Spaces are never synced.") }
            Section {
                Toggle("Double-tap space for site search", isOn: bind(\.doubleTapSpaceSiteSearch))
                ForEach(store.state.settings.features.siteSearchShortcuts) { s in Text("\(s.keyword) → \(s.name)") }
                    .onDelete { i in store.state.settings.features.siteSearchShortcuts.remove(atOffsets: i) }
                TextField("Keyword", text: $kw).textInputAutocapitalization(.never); TextField("Name", text: $nm); TextField("Address with %s", text: $tpl).textInputAutocapitalization(.never).keyboardType(.URL)
                Button("Add shortcut") {
                    let s = SiteSearchShortcut(keyword: kw, name: nm, urlTemplate: tpl)
                    if SiteSearch.valid(SiteSearchShortcut(keyword: kw.lowercased(), name: nm, urlTemplate: tpl)) { store.state.settings.features.siteSearchShortcuts = SiteSearch.add(store.state.settings.features.siteSearchShortcuts, s); kw = ""; nm = ""; tpl = "" }
                    else { store.banner = "Needs a keyword, a name and an https address containing %s." }
                }
            } header: { Text("Site search shortcuts") } footer: { Text("Type a keyword, a space, then your search: \"yt cats\" searches YouTube.") }
            Section("Address bar") { Toggle("Expand long links automatically", isOn: bind(\.autoExpandAddressBar)) }
            Section("Reader & media") {
                Picker("Reader font", selection: bind(\.readerFont)) { Text("Default").tag("default"); Text("Serif").tag("serif"); Text("Monospace").tag("mono") }
                Toggle("Justified reader text", isOn: bind(\.readerJustify))
                Picker("Reader theme", selection: Binding(get: { store.state.settings.readerTheme }, set: { store.state.settings.readerTheme = $0 })) { Text("Light").tag("light"); Text("Sepia").tag("sepia"); Text("Dark").tag("dark"); Text("Night").tag("night") }
                Toggle("Mini Player", isOn: bind(\.miniPlayer))
                Picker("Playback speed", selection: bind(\.playbackSpeed, then: { store.reapplySiteAppearance() })) { ForEach(PlaybackSpeed.options, id: \.self) { Text(PlaybackSpeed.label($0)).tag($0) } }
            }
            Section("Website appearance") {
                Picker("Font", selection: Binding(get: { store.state.settings.features.globalAppearance.fontFamily }, set: { store.state.settings.features.globalAppearance.fontFamily = $0; store.reapplySiteAppearance() })) {
                    Text("Page's own").tag(""); Text("Georgia").tag("Georgia"); Text("Verdana").tag("Verdana"); Text("Courier").tag("'Courier New'") }
                Stepper("Text size \(store.state.settings.features.globalAppearance.fontScalePercent)%", value: Binding(get: { store.state.settings.features.globalAppearance.fontScalePercent }, set: { store.state.settings.features.globalAppearance.fontScalePercent = $0; store.reapplySiteAppearance() }), in: 50...300, step: 10)
                Toggle("Dark webpages (photos keep their colours)", isOn: Binding(get: { store.state.settings.features.globalAppearance.darkPage }, set: { store.state.settings.features.globalAppearance.darkPage = $0; store.reapplySiteAppearance() }))
                Button("Reset website appearance", role: .destructive) { store.state.settings.features.globalAppearance = SiteAppearance(); store.state.settings.features.siteAppearance = [:]; store.reapplySiteAppearance() }
            }
            Section {
                Toggle("Bookmarks", isOn: bind(\.syncBookmarks)); Toggle("Spaces (never Private Spaces)", isOn: bind(\.syncSpaces)); Toggle("Compatible settings", isOn: bind(\.syncSettings))
                Button("Export sync file…") { syncFile = SyncFile(data: store.sharedSyncExport()); exporting = true }
                Button("Merge from sync file…") { importing = true }
            } header: { Text("Shared sync format") } footer: { Text("A versioned file Hydrogen on Android and iOS can share. Keep it in a folder you already sync (Files, iCloud Drive). Nothing is sent to a server.") }
            Section("Recap notifications") { RecapNotificationToggles() }
        }.navigationTitle("Tabs, privacy & more")
        .fileExporter(isPresented: $exporting, document: syncFile, contentType: .json, defaultFilename: "hydrogen-sync") { _ in }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
            if case .success(let url) = r {
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                store.banner = (try? Data(contentsOf: url)).map { store.sharedSyncMerge($0) } ?? "Couldn't read that file."
            }
        }
    }
}
