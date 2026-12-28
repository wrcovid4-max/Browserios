import SwiftUI

@main
struct HydrogenApp: App {
    @StateObject private var store = BrowserStore.shared
    @Environment(\.scenePhase) private var phase
    @AppStorage(AppFont.key) private var appFont = "default"

    init() {
        #if os(iOS)
        CrashReports.shared.start()   // counts nothing unless crash reports are switched on
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView().modifier(OnscreenPage())
                .fontDesign(AppFont.design(appFont))
                .environmentObject(store)
                .onOpenURL { url in handle(url) }
                .onChange(of: phase) { new in if new == .background { store.appBackgrounded(); WidgetSnapshot.write(bookmarks: store.state.bookmarks, history: store.state.history.filter { !$0.url.isEmpty }, enabled: !store.state.settings.features.disableHistory); RecapNotifications.reschedule(store.recap, store.state.settings.features) } } // locks private tabs and the vault
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Tab") { store.newTab() }.keyboardShortcut("t", modifiers: .command)
                Button("New Private Tab") { store.newTab(isPrivate: true) }.keyboardShortcut("n", modifiers: [.command, .shift])
                Button("Close Tab") { if let id = store.state.activeTabId { store.close(id) } }.keyboardShortcut("w", modifiers: .command)
                Button("Open Location…") { store.commandBarOpen = true }.keyboardShortcut("k", modifiers: .command)
                Button("Tab Overview") { store.captureThumbs(); store.tabSwitcherOpen = true }.keyboardShortcut("\\", modifiers: [.command, .shift])
            }
            CommandGroup(after: .toolbar) {
                Button("Back") { store.activeSession?.goBack() }.keyboardShortcut("[", modifiers: .command)
                Button("Forward") { store.activeSession?.goForward() }.keyboardShortcut("]", modifiers: .command)
                Button("Reload Page") { store.activeSession?.reload() }.keyboardShortcut("r", modifiers: .command)
                Button("Bookmark Page") { store.toggleBookmark() }.keyboardShortcut("d", modifiers: .command)
                Button("Reader View") { store.openReader() }.keyboardShortcut("r", modifiers: [.command, .shift])
                Button("Security & Privacy Centre") { store.settingsSection = "security" }.keyboardShortcut("s", modifiers: [.command, .shift])
                Button("Keyboard Shortcuts") { store.shortcutsOpen = true }.keyboardShortcut("/", modifiers: .command)
                Button("Lock Private Tabs") { store.lockPrivate() }.keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }
        // Little-Arc-style lightweight windows (iPadOS 26 windowing, macOS, visionOS)
        WindowGroup(id: "little", for: String.self) { $url in
            if let url { LittleWindowView(url: url).environmentObject(store).fontDesign(AppFont.design(appFont)) }
        }
    }

    /// hydrogen://open?url=https%3A%2F%2Fexample.com   or a plain http(s) URL handed over by the system.
    private func handle(_ url: URL) {
        if url.scheme == "hydrogen" {   // widget and shortcut links
            switch url.host {
            case "search": store.commandBarOpen = true; return
            case "new-tab": store.newTab(); return
            case "private-tab": store.newTab(isPrivate: true); return
            case "downloads": store.settingsSection = "downloads"; return
            default: break
            }
        }
        if url.scheme == "hydrogen", let c = URLComponents(url: url, resolvingAgainstBaseURL: false), let target = c.queryItems?.first(where: { $0.name == "url" })?.value { store.openLink(target) }
        else if ["http", "https"].contains(url.scheme) { store.openLink(url.absoluteString) }
    }
}