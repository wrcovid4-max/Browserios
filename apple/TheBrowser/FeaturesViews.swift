import SwiftUI
import UniformTypeIdentifiers

/// Settings → Tabs & input.
struct FeaturesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section("Tab switcher") {
                Picker("Tab switcher", selection: $store.state.settings.features.tabSwitcherView) { Text("Grid").tag("grid"); Text("List").tag("list") }
                Picker("Sort tabs", selection: $store.state.settings.features.tabSwitcherSort) { Text("Recent").tag("recent"); Text("Title").tag("title"); Text("Website").tag("domain"); Text("Order opened").tag("opened") }
            }
            Section {
                Toggle("Preview a tab on hover", isOn: $store.state.settings.tabHoverPreview)
            } footer: { Text("Rest a trackpad or mouse pointer on a tab in the sidebar to see a picture of its page.") }
        }.formStyle(.grouped).navigationTitle("Tabs & input")
    }
}

/// Settings → Browsing: searching, links, and reading and media.
struct BrowsingSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var kw = ""; @State private var nm = ""; @State private var tpl = ""
    var body: some View {
        Form {
            Section("Search") {
                Picker("Search engine", selection: $store.state.settings.searchEngine) { ForEach(SearchEngines.all, id: \.id) { Text($0.name).tag($0.id) } }
                Toggle("Search suggestions (sends typing to your search engine)", isOn: $store.state.settings.searchSuggestions)
                Toggle("Open well-known sites directly (type \"youtube\")", isOn: $store.state.settings.searchToPage)
                Toggle("Block Google AI Overviews", isOn: $store.state.settings.blockAiOverviews)
            }
            Section {
                Toggle("Double-tap space for site search", isOn: $store.state.settings.features.doubleTapSpaceSiteSearch)
                ForEach(store.state.settings.features.siteSearchShortcuts) { s in Text("\(s.keyword) → \(s.name)") }
                    .onDelete { i in store.state.settings.features.siteSearchShortcuts.remove(atOffsets: i) }
                TextField("Keyword", text: $kw).textInputAutocapitalization(.never); TextField("Name", text: $nm); TextField("Address with %s", text: $tpl).textInputAutocapitalization(.never).keyboardType(.URL)
                Button("Add shortcut") {
                    let s = SiteSearchShortcut(keyword: kw, name: nm, urlTemplate: tpl)
                    if SiteSearch.valid(SiteSearchShortcut(keyword: kw.lowercased(), name: nm, urlTemplate: tpl)) { store.state.settings.features.siteSearchShortcuts = SiteSearch.add(store.state.settings.features.siteSearchShortcuts, s); kw = ""; nm = ""; tpl = "" }
                    else { store.banner = "Needs a keyword, a name and an https address containing %s." }
                }
            } header: { Text("Site search shortcuts") } footer: { Text("Type a keyword, a space, then your search: \"yt cats\" searches YouTube.") }
            Section("Links") {
                Toggle("Preview links in a small window", isOn: $store.state.settings.linkPreviews)
                Toggle("Open links from other apps in a Little window", isOn: $store.state.settings.littleWindowForExternal)
            }
            Section {
                Toggle("Google Docs focus mode", isOn: $store.state.settings.docsFocusMode)
            } footer: { Text("In a Google Docs document, pick your font and size first. Once you start typing, the Docs toolbars and Hydrogen's bars go away; ☰ at the top right brings them back. It needs the desktop version of Docs, which iPad shows by default.") }
            Section {
                Toggle("Open articles in Reader view", isOn: $store.state.settings.features.autoReader)
                Picker("Reader font", selection: $store.state.settings.features.readerFont) { Text("Default").tag("default"); Text("Serif").tag("serif"); Text("Monospace").tag("mono") }
                Toggle("Justified reader text", isOn: $store.state.settings.features.readerJustify)
                Picker("Reader theme", selection: $store.state.settings.readerTheme) { Text("Light").tag("light"); Text("Sepia").tag("sepia"); Text("Dark").tag("dark"); Text("Night").tag("night") }
                Toggle("Mini Player", isOn: $store.state.settings.features.miniPlayer)
                Picker("Playback speed", selection: Binding(get: { store.state.settings.features.playbackSpeed }, set: { store.state.settings.features.playbackSpeed = $0; store.reapplySiteAppearance() })) { ForEach(PlaybackSpeed.options, id: \.self) { Text(PlaybackSpeed.label($0)).tag($0) } }
            } header: { Text("Reading and media") } footer: { Text("With Reader view switched on for articles, a news story or blog post opens in the clean view by itself. Close it to see the normal page.") }
        }.formStyle(.grouped).navigationTitle("Browsing")
    }
}
