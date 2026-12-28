import SwiftUI

/// The Home page's ⋯ menu as the person customised it (on a website the full menu is shown).
struct HomeMenuContent: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.openWindow) private var openWindow
    @Binding var pdfPicking: Bool
    var body: some View {
        ForEach(HomeMenu.included(store.state.settings.features.homeMenuIncluded), id: \.self) { id in
            if id != "lock_private_tabs" || store.state.tabs.contains(where: { $0.isPrivate }) {
                Button { run(id) } label: { Label(title(id), systemImage: HomeMenu.info[id]?.symbol ?? "circle") }
            }
        }
    }
    private func title(_ id: String) -> String {
        if id == "settings", let page = SettingsView.sections.first(where: { $0.id == store.state.settings.features.menuSettingsPage }) { return page.title }
        return HomeMenu.info[id]?.label ?? id
    }
    private func run(_ id: String) {
        store.countUse(HomeMenu.info[id]?.label ?? id)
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
        case "settings":
            let page = store.state.settings.features.menuSettingsPage
            store.settingsSection = page.isEmpty ? "appearance" : page
        case "new_tab": _ = store.newTab()
        case "show_all_tabs": store.tabSwitcherOpen = true
        case "reopen_closed_tab": store.reopenClosedTab()
        case "bookmarks": store.settingsSection = "bookmarks"
        case "history": store.settingsSection = "history"
        case "reading_list": store.settingsSection = "reading"
        case "passwords": store.settingsSection = "passwords"
        case "daily_hydrogen": store.settingsSection = "dailynews"
        case "dark_websites":
            store.state.settings.features.globalAppearance.darkPage.toggle()
            store.reapplySiteAppearance()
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
            if inc.contains("settings") {
                Section("Settings entry") {
                    Picker("Specific page", selection: $store.state.settings.features.menuSettingsPage) {
                        Text("Settings").tag("")
                        Divider()
                        ForEach(SettingsView.sections, id: \.id) { Text($0.title).tag($0.id) }
                    }
                }
            }
            ForEach(HomeMenu.groups, id: \.title) { group in
                let avail = group.ids.filter { !inc.contains($0) }
                if !avail.isEmpty {
                    Section("Add: \(group.title)") {
                        ForEach(avail, id: \.self) { id in
                            Button { save(inc + [id]) } label: {
                                HStack(spacing: 12) { Image(systemName: "plus.circle.fill").font(.title3).foregroundColor(.green); Label(HomeMenu.info[id]?.label ?? id, systemImage: HomeMenu.info[id]?.symbol ?? "circle").foregroundColor(.primary) }
                            }.accessibilityLabel("Add \(HomeMenu.info[id]?.label ?? id) to the menu")
                        }
                    }
                }
            }
            Section { Text("This menu shows on the Home page. On a website, the full menu is shown.").font(.footnote).foregroundColor(.secondary) }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Customise Home Menu")
        .toolbar { Button("Reset") { save(HomeMenu.existing) } }
    }
}
