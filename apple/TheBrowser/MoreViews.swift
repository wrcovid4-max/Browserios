import SwiftUI
import UniformTypeIdentifiers

// MARK: - Tab switcher: grid or list, search, sort, multi-select, Duplicate Tab

struct TabSwitcherView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selecting = false
    @State private var selection = Set<String>()
    var body: some View {
        let f = store.state.settings.features
        let base = store.state.tabs.filter { $0.spaceId == store.state.activeSpaceId || $0.isPrivate }
        let tabs = TabLogic.visible(base, query: query, sort: f.tabSwitcherSort)
        let grid = f.tabSwitcherView == "grid"
        NavigationStack {
            Group {
                if tabs.isEmpty { Text(query.isEmpty ? "No open tabs." : "No tabs match “\(query)”.").foregroundColor(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity) }
                else if grid {
                    ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) { ForEach(tabs) { t in card(t) } }.padding() }
                } else { List { ForEach(tabs) { t in row(t) } }.listStyle(.plain) }
            }
            .searchable(text: $query, prompt: "Search open tabs")
            .navigationTitle(selecting ? "\(selection.count) selected" : "\(store.activeSpace.emoji) \(store.activeSpace.name) · \(tabs.count) \(tabs.count == 1 ? "tab" : "tabs")")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { store.state.settings.features.tabSwitcherView = grid ? "list" : "grid" } label: { Image(systemName: grid ? "list.bullet" : "square.grid.2x2") }.accessibilityLabel(grid ? "Switch to list" : "Switch to grid")
                    Menu { Picker("Sort", selection: Binding(get: { f.tabSwitcherSort }, set: { store.state.settings.features.tabSwitcherSort = $0 })) {
                        Text("Most recent").tag("recent"); Text("Title").tag("title"); Text("Website").tag("domain"); Text("Order opened").tag("opened") } } label: { Image(systemName: "arrow.up.arrow.down") }
                    Button(selecting ? "Cancel" : "Select") { selecting.toggle(); selection = [] }
                    if !selecting { Button("+ Tab") { dismiss(); store.newTab() }; Button("+ Private") { dismiss(); store.newTab(isPrivate: true) } }
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    if selecting {
                        Button("Select all") { selection = Set(tabs.map { $0.id }) }
                        Spacer(); Button("Pin") { store.pinTabs(selection, true); selection = []; selecting = false }.disabled(selection.isEmpty)
                        Button("Unpin") { store.pinTabs(selection, false); selection = []; selecting = false }.disabled(selection.isEmpty)
                        Button("Close", role: .destructive) { for id in selection { store.close(id) }; selection = []; selecting = false }.disabled(selection.isEmpty)
                    }
                }
            }
        }.frame(minWidth: 480, minHeight: 480)
    }
    private func open(_ t: BrowserTab) { if selecting { toggle(t.id) } else { store.select(t.id); dismiss() } }
    private func toggle(_ id: String) { if selection.contains(id) { selection.remove(id) } else { selection.insert(id) } }
    @ViewBuilder private func menu(_ t: BrowserTab) -> some View {
        Button { store.duplicateTab(t.id) } label: { Label("Duplicate tab", systemImage: "plus.square.on.square") }
        Button { store.togglePin(t.id) } label: { Label(t.pinned ? "Unpin" : "Pin", systemImage: "pin") }
        Button { selecting = true; selection = [t.id] } label: { Label("Select", systemImage: "checkmark.circle") }
        Button(role: .destructive) { store.close(t.id) } label: { Label("Close tab", systemImage: "xmark") }
    }
    private func card(_ t: BrowserTab) -> some View {
        let hide = t.isPrivate && store.privateLocked, active = t.id == store.state.activeTabId, picked = selection.contains(t.id)
        return VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color.gray.opacity(0.2))
                if !hide, let img = store.thumbs[t.id] {
                    #if canImport(UIKit)
                    Image(uiImage: img).resizable().scaledToFill()
                    #else
                    Image(nsImage: img).resizable().scaledToFill()
                    #endif
                } else { Text(String(t.displayTitle.first ?? "•")).font(.largeTitle).frame(maxWidth: .infinity, maxHeight: .infinity) }
                if active { Text("Active").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2).background(Color.accentColor, in: Capsule()).foregroundColor(.white).padding(6) }
                if selecting { Image(systemName: picked ? "checkmark.circle.fill" : "circle").padding(6).frame(maxWidth: .infinity, alignment: .trailing) }
            }.frame(height: 110).clipped().cornerRadius(10)
            HStack {
                if t.isPrivate { Text("🕶").font(.caption) }
                Text(hide ? "Private tab (locked)" : t.displayTitle).font(.caption).lineLimit(1); Spacer()
                Menu { menu(t) } label: { Image(systemName: "ellipsis").font(.caption) }
                Button { store.close(t.id) } label: { Image(systemName: "xmark").font(.caption) }.accessibilityLabel("Close tab")
            }
        }
        .padding(4).overlay(RoundedRectangle(cornerRadius: 12).stroke(picked ? Color.green : (active ? Color.accentColor : .clear), lineWidth: 2))
        .contentShape(Rectangle()).onTapGesture { open(t) }.contextMenu { menu(t) }
    }
    private func row(_ t: BrowserTab) -> some View {
        let hide = t.isPrivate && store.privateLocked, active = t.id == store.state.activeTabId
        return HStack(spacing: 10) {
            if selecting { Image(systemName: selection.contains(t.id) ? "checkmark.circle.fill" : "circle") }
            Text(String((TabLogic.domain(t).first ?? "H")).uppercased()).font(.footnote.bold()).frame(width: 28, height: 28).background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading) { Text(hide ? "Private tab (locked)" : t.displayTitle).lineLimit(1); Text(hide ? "" : TabLogic.domain(t)).font(.caption).foregroundColor(.secondary).lineLimit(1) }
            Spacer(); if t.pinned { Image(systemName: "pin.fill").font(.caption) }; if active { Text("Active").font(.caption2).foregroundColor(.accentColor) }
            Menu { menu(t) } label: { Image(systemName: "ellipsis") }
        }.contentShape(Rectangle()).onTapGesture { open(t) }.contextMenu { menu(t) }
    }
}

// MARK: - Mini Player

struct MiniPlayerBar: View {
    @EnvironmentObject var store: BrowserStore
    @State private var drag = CGSize.zero
    var body: some View {
        if let m = store.media, store.state.settings.features.miniPlayer, !store.tabSwitcherOpen {
            VStack(spacing: 4) {
                HStack { Text(m.title.isEmpty ? "Playing on this page" : m.title).font(.footnote).lineLimit(1); Spacer()
                    Button(PlaybackSpeed.label(PlaybackSpeed.clamp(m.speed))) { store.cyclePlaybackSpeed() }.font(.footnote.bold())
                    Button { store.dismissMedia() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close player") }
                ProgressView(value: m.fraction)
                HStack(spacing: 28) {
                    Button { store.mediaSeek(-10) } label: { Image(systemName: "gobackward.10") }.accessibilityLabel("Back 10 seconds")
                    Button { store.mediaToggle() } label: { Image(systemName: m.playing ? "pause.fill" : "play.fill").font(.title3) }.accessibilityLabel(m.playing ? "Pause" : "Play")
                    Button { store.mediaSeek(10) } label: { Image(systemName: "goforward.10") }.accessibilityLabel("Forward 10 seconds")
                }
                Button("Turn off player on all sites") { store.turnOffMiniPlayer() }.font(.footnote)
            }
            .padding(10).appPanel(in: RoundedRectangle(cornerRadius: 16)).shadow(radius: 4).frame(maxWidth: 480).padding(.horizontal, 12).padding(.bottom, 64)
            // Swipe it sideways or downwards to put it away.
            .offset(x: drag.width, y: max(drag.height, 0))
            .gesture(DragGesture()
                .onChanged { drag = $0.translation }
                .onEnded { g in
                    if abs(g.translation.width) > 96 || g.translation.height > 48 { store.dismissMedia() }
                    drag = .zero
                })
        }
    }
}

// MARK: - Keyboard shortcuts reference (hardware keyboard on iPad / Mac)

struct ShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let groups: [(String, [(String, String)])] = [
        ("Tabs", [("New tab", "⌘ T"), ("New private tab", "⇧ ⌘ N"), ("Close tab", "⌘ W"), ("Tab overview", "⇧ ⌘ \\")]),
        ("Navigation", [("Search or command", "⌘ L / ⌘ K"), ("Back", "⌘ ["), ("Forward", "⌘ ]"), ("Reload", "⌘ R")]),
        ("Page", [("Bookmark page", "⌘ D"), ("Reader view", "⇧ ⌘ R")]),
        ("Hydrogen", [("Ask Hydrogen", "⇧ ⌘ G"), ("Security & Privacy Centre", "⇧ ⌘ S"), ("Lock private tabs", "⇧ ⌘ L"), ("This list", "⌘ /")]),
    ]
    var body: some View {
        NavigationStack {
            List { ForEach(groups, id: \.0) { g in Section(g.0) { ForEach(g.1, id: \.0) { row in HStack { Text(row.0); Spacer(); Text(row.1).foregroundColor(.secondary) } } } } }
                .navigationTitle("Keyboard shortcuts").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

// MARK: - Site settings (the website you are on)

struct SiteSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        let host = store.activeTab.flatMap { AirTrafficControl.host(of: $0.url) }?.lowercased().replacingOccurrences(of: "www.", with: "")
        Form {
            if let host {
                let cur = store.state.settings.features.siteAppearance[host] ?? SiteAppearance()
                let set: (SiteAppearance) -> Void = { a in
                    if a.isDefault { store.state.settings.features.siteAppearance[host] = nil } else { store.state.settings.features.siteAppearance[host] = a }
                    store.reapplySiteAppearance()
                }
                Section { Toggle("Protection on for this site", isOn: Binding(get: { store.siteShieldOn(host) }, set: { _ in store.toggleSiteShield(host) })) } header: { Text("Blocking for \(host)") } footer: { Text("Trackers, ads and pop-ups are blocked while protection is on. Turn it off if the site misbehaves.") }
                Section("Appearance for \(host)") {
                    Picker("Font", selection: Binding(get: { cur.fontFamily }, set: { var a = cur; a.fontFamily = $0; set(a) })) { Text("Same as all sites").tag(""); Text("Georgia").tag("Georgia"); Text("Verdana").tag("Verdana"); Text("Courier").tag("'Courier New'") }
                    Stepper("Text size \(cur.fontScalePercent)%", value: Binding(get: { cur.fontScalePercent }, set: { var a = cur; a.fontScalePercent = $0; set(a) }), in: 50...300, step: 10)
                    Toggle("Dark webpage", isOn: Binding(get: { cur.darkPage }, set: { var a = cur; a.darkPage = $0; set(a) }))
                    TextField("Background #RRGGBB", text: Binding(get: { cur.backgroundColor }, set: { var a = cur; a.backgroundColor = $0; set(a) })).autocorrectionDisabled()
                    TextField("Text colour #RRGGBB", text: Binding(get: { cur.textColor }, set: { var a = cur; a.textColor = $0; set(a) })).autocorrectionDisabled()
                    Button("Reset appearance for this site", role: .destructive) { set(SiteAppearance()) }
                }
            } else { Text("Open a website to change its own settings.").foregroundColor(.secondary) }
            let others = store.state.settings.features.siteAppearance.keys.sorted()
            if !others.isEmpty { Section("Sites with their own look") { ForEach(others, id: \.self) { h in HStack { Text(h); Spacer(); Button("Reset") { store.state.settings.features.siteAppearance[h] = nil; store.reapplySiteAppearance() } } } } }
        }.navigationTitle("Site settings")
    }
}

// MARK: - Shared sync (manual: export a file, or merge a file from another device)

struct SyncFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

extension BrowserStore {
    private func syncDeviceId() -> String { if let d = UserDefaults.standard.string(forKey: "sharedSyncDeviceId") { return d }; let n = UUID().uuidString; UserDefaults.standard.set(n, forKey: "sharedSyncDeviceId"); return n }
    private func loadLedger() -> SharedSync.Ledger { UserDefaults.standard.data(forKey: "sharedSyncLedger").flatMap { try? JSONDecoder().decode(SharedSync.Ledger.self, from: $0) } ?? SharedSync.Ledger() }
    private func saveLedger(_ l: SharedSync.Ledger) { if let d = try? JSONEncoder().encode(l) { UserDefaults.standard.set(d, forKey: "sharedSyncLedger") } }
    func sharedSyncExport() -> Data {
        var l = loadLedger(); let doc = SharedSync.export(state, state.settings.features, ledger: &l, deviceId: syncDeviceId(), now: nowMillis()); saveLedger(l)
        return SharedSync.encode(doc) ?? Data()
    }
    func sharedSyncMerge(_ data: Data) -> String {
        do {
            let remote = try SharedSync.parse(data)
            var l = loadLedger(); let mine = SharedSync.export(state, state.settings.features, ledger: &l, deviceId: syncDeviceId(), now: nowMillis())
            let r = SharedSync.merge(mine, remote)
            var s = state; SharedSync.apply(&s, r.doc, state.settings.features); state = s; saveLedger(l)
            return "Merged. \(r.conflicts.count) conflict\(r.conflicts.count == 1 ? "" : "s") resolved (newest change wins), \(r.duplicatesRemoved) duplicate\(r.duplicatesRemoved == 1 ? "" : "s") prevented."
        } catch let e as SharedSync.Incompatible { return e.message } catch { return "Couldn't read that file." }
    }
}
