import SwiftUI

/// The Home page's ⋯ menu as the person customised it (on a website the full menu is shown).
struct HomeMenuContent: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.openWindow) private var openWindow
    @Binding var pdfPicking: Bool
    var body: some View {
        ForEach(HomeMenu.included(store.state.settings.features.homeMenuIncluded), id: \.self) { id in
            if id != "lock_private_tabs" || store.state.tabs.contains(where: { $0.isPrivate }) {
                Button { run(id) } label: { Label(HomeMenu.info[id]?.label ?? id, systemImage: HomeMenu.info[id]?.symbol ?? "circle") }
            }
        }
    }
    private func run(_ id: String) {
        switch id {
        case "reader_view": store.openReader()
        case "save_for_offline_reading": store.saveOffline()
        case "clip_to_research_note": store.clipToNote(nil)
        case "print_page": store.activeSession?.printPage()
        case "open_in_little_window": if let u = store.activeTab?.url, !u.isEmpty { openWindow(id: "little", value: u) }
        case "open_in_split_view": store.state.splitTabId = store.state.activeTabId
        case "view_archived_copy": if let u = store.activeTab?.url, u.hasPrefix("http") { store.navigate("https://web.archive.org/web/" + u, inNewTab: true) }
        case "organize_tabs_by_topic": store.organizeTabsByTopic()
        case "lock_private_tabs": store.lockPrivate()
        case "open_pdf": pdfPicking = true
        case "security_privacy_centre": store.settingsSection = "security"
        case "notes": store.settingsSection = "notes"
        case "appearance_settings": store.settingsSection = "appearance"
        case "ask_hydrogen": store.geminiOpen = true
        case "archives": store.settingsSection = "history"
        case "privacy_settings": store.settingsSection = "privacy"
        case "reload_without_blocking": store.reloadWithoutBlocking()
        case "downloads": store.settingsSection = "downloads"
        case "settings": store.settingsSection = "appearance"
        default: break
        }
    }
}

/// Settings → Appearance → Customise Home menu. Edit mode in the style of the classic iOS Control Center:
/// red − to remove, green + to add, drag handles to reorder, and a live preview of the resulting menu.
struct HomeMenuEditor: View {
    @EnvironmentObject var store: BrowserStore
    private func save(_ l: [String]) {
        withAnimation(.easeInOut(duration: 0.25)) { store.state.settings.features.homeMenuIncluded = l }
        tick()
    }
    private func tick() {
        #if canImport(UIKit)
#if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
#endif
        #endif
    }
    var body: some View {
        let inc = HomeMenu.included(store.state.settings.features.homeMenuIncluded)
        List {
            Section("Preview") {
                if inc.isEmpty { Text("The menu is empty. Tap + below to add options.").foregroundColor(.secondary) }
                ForEach(inc, id: \.self) { id in Label(HomeMenu.info[id]?.label ?? id, systemImage: HomeMenu.info[id]?.symbol ?? "circle") }
            }
            Section("Included options") {
                ForEach(inc, id: \.self) { id in Label(HomeMenu.info[id]?.label ?? id, systemImage: HomeMenu.info[id]?.symbol ?? "circle") }
                    .onDelete { offsets in var l = inc; l.remove(atOffsets: offsets); save(l) }
                    .onMove { from, to in var l = inc; l.move(fromOffsets: from, toOffset: to); save(l) }
            }
            Section("Available options") {
                let avail = HomeMenu.available(inc)
                if avail.isEmpty { Text("Everything is already in the menu.").foregroundColor(.secondary) }
                ForEach(avail, id: \.self) { id in
                    Button { save(inc + [id]) } label: {
                        HStack(spacing: 12) { Image(systemName: "plus.circle.fill").font(.title3).foregroundColor(.green); Label(HomeMenu.info[id]?.label ?? id, systemImage: HomeMenu.info[id]?.symbol ?? "circle").foregroundColor(.primary) }
                    }.accessibilityLabel("Add \(HomeMenu.info[id]?.label ?? id) to the menu")
                }
            }
            Section { Text("This menu shows on the Home page. On a website, the full menu is shown.").font(.footnote).foregroundColor(.secondary) }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Customise Home Menu")
        .toolbar { Button("Reset") { save(HomeMenu.existing) } }
    }
}
