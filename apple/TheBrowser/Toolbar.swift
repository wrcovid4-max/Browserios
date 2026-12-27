import SwiftUI

/// The buttons that can sit either side of the address bar (Settings → Toolbar & Home → Toolbar buttons). The menu (…) always stays.
enum ToolbarButtons {
    static let all: [(id: String, title: String, icon: String)] = [
        ("home", "Home", "house"), ("back", "Back", "chevron.left"), ("forward", "Forward", "chevron.right"), ("reload", "Reload", "arrow.clockwise"),
        ("tabs", "Tabs", "square.on.square"), ("new_tab", "New tab", "plus"), ("bookmark", "Bookmark", "star"), ("share", "Share", "square.and.arrow.up"),
        ("reader", "Reader view", "doc.plaintext"), ("ai", "Hydrogen AI", "sparkles"),
    ]
    static let defaultLeft = ["home", "back", "forward", "reload"]
    static let defaultRight = ["tabs", "bookmark", "ai"]

    static func info(_ id: String) -> (id: String, title: String, icon: String)? { all.first { $0.id == id } }
    static func hidden(left: [String], right: [String]) -> [String] { all.map(\.id).filter { !left.contains($0) && !right.contains($0) } }
}

/// One toolbar button.
struct ToolbarButton: View {
    @EnvironmentObject var store: BrowserStore
    let id: String
    var body: some View {
        switch id {
        case "home": Button { store.goHome() } label: { Image(systemName: "house") }.accessibilityLabel("Home")
        case "back", "forward", "reload": if let s = store.activeSession { Navigation(session: s, id: id) }
        case "tabs": Button { store.captureThumbs(); store.tabSwitcherOpen = true } label: { Image(systemName: "square.on.square") }.accessibilityLabel("Tabs")
        case "new_tab": Button { store.newTab() } label: { Image(systemName: "plus") }.accessibilityLabel("New tab")
        case "bookmark": Button { store.toggleBookmark() } label: { Image(systemName: "star") }.accessibilityLabel("Bookmark")
        case "share":
            if let t = store.activeTab, !t.url.isEmpty, let url = URL(string: t.url) { ShareLink(item: url) { Image(systemName: "square.and.arrow.up") } }
            else { Button {} label: { Image(systemName: "square.and.arrow.up") }.disabled(true) }
        case "reader": Button { store.openReader() } label: { Image(systemName: "doc.plaintext") }.disabled(store.activeTab?.url.isEmpty ?? true).accessibilityLabel("Reader view")
        case "ai": Button { store.geminiOpen.toggle() } label: { Text("✦") }.accessibilityLabel("Hydrogen AI")
        default: EmptyView()
        }
    }

    /// Watches the page, so back, forward and reload stay up to date.
    private struct Navigation: View {
        @ObservedObject var session: WebSession
        let id: String
        var body: some View {
            switch id {
            case "back": Button { session.goBack() } label: { Image(systemName: "chevron.left") }.disabled(!session.canGoBack).accessibilityLabel("Back")
            case "forward": Button { session.goForward() } label: { Image(systemName: "chevron.right") }.disabled(!session.canGoForward).accessibilityLabel("Forward")
            default:
                Button { session.progress < 1 ? session.stop() : session.reload() } label: { Image(systemName: session.progress < 1 ? "xmark" : "arrow.clockwise") }
                    .accessibilityLabel(session.progress < 1 ? "Stop" : "Reload")
            }
        }
    }
}

/// Buttons taken off the toolbar are still reachable from the menu.
struct HiddenToolbarMenuItems: View {
    @EnvironmentObject var store: BrowserStore
    let ids: [String]
    var body: some View {
        let hasPage = !(store.activeTab?.url.isEmpty ?? true)
        ForEach(ids, id: \.self) { id in
            if let b = ToolbarButtons.info(id), hasPage || ["tabs", "new_tab", "ai"].contains(id) {
                if id == "share" {
                    if let url = URL(string: store.activeTab?.url ?? "") { ShareLink(item: url) { Label(b.title, systemImage: b.icon) } }
                } else {
                    Button { run(id) } label: { Label(b.title, systemImage: b.icon) }
                }
            }
        }
    }
    private func run(_ id: String) {
        switch id {
        case "home": store.goHome()
        case "back": store.activeSession?.goBack()
        case "forward": store.activeSession?.goForward()
        case "reload": store.activeSession?.reload()
        case "tabs": store.captureThumbs(); store.tabSwitcherOpen = true
        case "new_tab": store.newTab()
        case "bookmark": store.toggleBookmark()
        case "reader": store.openReader()
        case "ai": store.geminiOpen = true
        default: break
        }
    }
}

struct ToolbarEditor: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        let left = store.state.settings.toolbarLeft, right = store.state.settings.toolbarRight
        List {
            side("Left of the address bar", \.toolbarLeft, other: \.toolbarRight, moveLabel: "Move right", moveIcon: "arrow.right")
            side("Right of the address bar", \.toolbarRight, other: \.toolbarLeft, moveLabel: "Move left", moveIcon: "arrow.left")
            let hidden = ToolbarButtons.hidden(left: left, right: right)
            if !hidden.isEmpty {
                Section("Not on the toolbar") {
                    ForEach(hidden, id: \.self) { id in
                        if let b = ToolbarButtons.info(id) {
                            HStack {
                                Label(b.title, systemImage: b.icon)
                                Spacer()
                                Button("Add left") { store.state.settings.toolbarLeft.append(id) }.buttonStyle(.borderless)
                                Button("Add right") { store.state.settings.toolbarRight.append(id) }.buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
            Section {
                Button("Reset to the usual buttons") { store.state.settings.toolbarLeft = ToolbarButtons.defaultLeft; store.state.settings.toolbarRight = ToolbarButtons.defaultRight }
            } footer: { Text("Drag to reorder, or remove a button. The menu (…) always stays, and removed buttons appear in it. This applies to the Standard search bar; the Compact styles keep their own list.") }
        }
        #if os(iOS) || os(visionOS)
        .environment(\.editMode, .constant(.active))
        #endif
        .navigationTitle("Toolbar buttons")
    }

    private func side(_ title: String, _ path: WritableKeyPath<Settings, [String]>, other: WritableKeyPath<Settings, [String]>, moveLabel: String, moveIcon: String) -> some View {
        Section(title) {
            ForEach(store.state.settings[keyPath: path], id: \.self) { id in
                if let b = ToolbarButtons.info(id) {
                    HStack {
                        Label(b.title, systemImage: b.icon)
                        Spacer()
                        Button {
                            store.state.settings[keyPath: path].removeAll { $0 == id }
                            store.state.settings[keyPath: other].append(id)
                        } label: { Image(systemName: moveIcon) }.buttonStyle(.borderless).accessibilityLabel(moveLabel)
                    }
                }
            }
            .onMove { store.state.settings[keyPath: path].move(fromOffsets: $0, toOffset: $1) }
            .onDelete { store.state.settings[keyPath: path].remove(atOffsets: $0) }
        }
    }
}
