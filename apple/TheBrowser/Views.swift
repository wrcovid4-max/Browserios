import SwiftUI
import WebKit

// MARK: - Liquid Glass (iOS/iPadOS/macOS 26+ SDKs; Material fallback on 17/14)

extension View {
    /// System bars, sheets and sidebars pick up Liquid Glass automatically when built with the 26/27 SDK.
    /// These helpers add it to our own floating controls and fall back to a blur material on older OS versions.
    @ViewBuilder func glassCapsule(tint: Color? = nil) -> some View {
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            if let tint { self.glassEffect(.regular.tint(tint), in: Capsule()) } else { self.glassEffect(.regular, in: Capsule()) }
        } else { self.background(.ultraThinMaterial, in: Capsule()) }
    }
    @ViewBuilder func glassRounded(_ r: CGFloat = 16) -> some View {
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) { self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: r)) }
        else { self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: r)) }
    }
}

struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) { GlassEffectContainer(spacing: 10) { content() } } else { content() }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var visibility = NavigationSplitViewVisibility.automatic

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 700
            NavigationSplitView(columnVisibility: $visibility) {
                SidebarView().navigationSplitViewColumnWidth(min: 220, ideal: 280, max: 340)
            } detail: {
                HStack(spacing: 0) {
                    HStack(spacing: 0) {
                        if !wide && geo.size.width >= 440 {
                            CompactTabRail().frame(width: 68)
                            Divider()
                        }
                        DetailView()
                    }
                    if store.geminiOpen && wide { Divider(); GeminiPanel().frame(width: 360) }
                }
            }
            .navigationSplitViewStyle(.balanced)
            .sheet(isPresented: Binding(get: { store.geminiOpen && !wide }, set: { store.geminiOpen = $0 })) { GeminiPanel() }
        }
        .background(ThemedBackground())
        .tint(Color(argb: store.state.settings.theme.accentArgb != 0 ? store.state.settings.theme.accentArgb : store.activeSpace.colorArgb))
        .sheet(isPresented: $store.commandBarOpen) { CommandBarView() }
        .sheet(isPresented: Binding(get: { store.settingsSection != nil }, set: { if !$0 { store.settingsSection = nil } })) { SettingsView() }
        .sheet(isPresented: $store.tabSwitcherOpen) { TabSwitcherView() }
        .sheet(isPresented: $store.siteInfoOpen) { SiteInfoView() }
        .sheet(item: $store.reader) { ReaderView(article: $0) }
        .sheet(item: $store.pdf) { PDFEditorView(payload: $0) }
        .sheet(item: $store.permissionPrompt) { PermissionSheet(prompt: $0) }
        .sheet(item: $store.extensionToApprove) { ExtensionApprovalView(ext: $0) }
        .alert("Air Traffic Control", isPresented: Binding(get: { store.routePrompt != nil }, set: { if !$0 { store.routePrompt = nil } }), presenting: store.routePrompt) { p in
            Button("Switch to \(p.target.name)") { store.resolveRoute("target") }
            Button("Open here") { store.resolveRoute("here") }
            Button("Cancel", role: .cancel) { store.resolveRoute("cancel") }
        } message: { p in
            Text("\(AirTrafficControl.host(of: p.url) ?? p.url) is set to open in \(p.target.name), which uses a different Profile (separate logins and cookies). Switch there, or open it here in \(p.current.name)?")
        }
        .alert("Send to Gemini?", isPresented: Binding(get: { store.pendingSend != nil }, set: { if !$0 { store.pendingSend = nil } }), presenting: store.pendingSend) { _ in
            Button("Send") { store.confirmSend(remember: false) }
            Button("Send, don't ask again this session") { store.confirmSend(remember: true) }
            Button("Cancel", role: .cancel) { store.pendingSend = nil }
        } message: { p in
            Text("This will be sent to Google's Gemini API: " + p.items.map { "\($0.label) (\($0.text.count) characters)" }.joined(separator: "; ") + ". Nothing else is sent.")
        }
        .alert("Save password?", isPresented: Binding(get: { store.savePrompt != nil }, set: { if !$0 { store.savePrompt = nil } }), presenting: store.savePrompt) { _ in
            Button("Save") { store.acceptSave(neverForSite: false) }
            Button("Never for this site") { store.acceptSave(neverForSite: true) }
            Button("Not now", role: .cancel) { store.savePrompt = nil }
        } message: { p in
            Text("Save the login for \(URL(string: p.origin)?.host ?? p.origin)? It is stored in the device Keychain and needs Face ID, Touch ID or your passcode to use.")
        }
        .alert("This download may be risky", isPresented: Binding(get: { store.downloads.warning != nil }, set: { _ in }), presenting: store.downloads.warning) { w in
            Button("Download anyway", role: .destructive) { w.proceed() }
            Button("Cancel", role: .cancel) { w.cancel() }
        } message: { w in Text(w.fileName + "\n" + w.findings.map { "• \($0)" }.joined(separator: "\n") + "\nTheBrowser can't scan the file's contents.") }
        .animation(.spring(response: 0.45, dampingFraction: 0.6), value: store.banner)
        .overlay(alignment: .bottom) {
            if let b = store.banner {
                Text(b).padding(.horizontal, 16).padding(.vertical, 10).glassCapsule().padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .scale(scale: 0.8)).combined(with: .opacity))
                    .task(id: b) { try? await Task.sleep(nanoseconds: 3_000_000_000); if store.banner == b { store.banner = nil } }
            }
        }
    }
}

extension ReaderArticle: Identifiable { var id: String { baseUrl + title } }

// MARK: - Sidebar

struct SidebarView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var groupFor: String?
    @State private var groupName = ""
    @State private var showNewSpace = false
    @State private var newSpaceName = ""
    @State private var pendingMove: (tab: String, space: String)?

    var body: some View {
        let space = store.activeSpace
        let inSpace = store.state.tabs.filter { $0.spaceId == space.id && !$0.isPrivate && $0.isHidden != true }
        let hiddenTabs = store.state.tabs.filter { $0.spaceId == space.id && !$0.isPrivate && $0.isHidden == true }
        let privateTabs = store.state.tabs.filter { $0.isPrivate }
        VStack(spacing: 0) {
            List {
                Section {
                    Button { store.newTab() } label: { Label("New Tab", systemImage: "plus") }.keyboardShortcut("t", modifiers: .command)
                    Button { store.newTab(isPrivate: true) } label: { Label("New Private Tab", systemImage: "eyeglasses") }.keyboardShortcut("n", modifiers: [.command, .shift])
                    Button { store.commandBarOpen = true } label: { Label("Search or command…", systemImage: "magnifyingglass") }.keyboardShortcut("l", modifiers: .command)
                }
                let favs = store.state.tabs.filter { t in t.favourite && !t.isPrivate && store.state.spaces.first(where: { $0.id == t.spaceId })?.profileId == space.profileId }
                if !favs.isEmpty { Section("Favourites") { ScrollView(.horizontal) { HStack { ForEach(favs) { t in chip(t).onTapGesture { store.select(t.id) } } } } } }
                let pinned = inSpace.filter { $0.pinned && !$0.favourite }
                if !pinned.isEmpty { Section("Pinned") { ForEach(pinned) { row($0) } } }
                ForEach(store.state.groups.filter { $0.spaceId == space.id }) { g in
                    Section {
                        if !g.collapsed { ForEach(inSpace.filter { $0.groupId == g.id }) { row($0) } }
                    } header: {
                        Button { store.toggleGroup(g.id) } label: { HStack { Circle().fill(Color(argb: g.colorArgb)).frame(width: 10, height: 10); Text(g.name); Spacer(); Image(systemName: g.collapsed ? "chevron.right" : "chevron.down") } }.buttonStyle(.plain)
                    }
                }
                Section("Today") { ForEach(inSpace.filter { !$0.pinned && !$0.favourite && $0.groupId == nil }) { row($0) } }
                if !hiddenTabs.isEmpty {
                    Section("Hidden") {
                        ForEach(hiddenTabs) { tab in
                            HStack {
                                Text(tab.displayTitle).lineLimit(1)
                                Spacer()
                                Button("Show") { store.toggleHidden(tab.id) }
                            }
                        }
                    }
                }
                if !privateTabs.isEmpty { Section("Private") { ForEach(privateTabs) { row($0) } } }
            }
            .listStyle(.sidebar)
            Divider()
            // Space switcher: drag a tab onto a Space to move it (iPad / Mac drag and drop).
            GlassGroup {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(store.state.spaces) { sp in
                            Text(sp.emoji).frame(width: 36, height: 36)
                                .background(Circle().fill(sp.id == space.id ? Color(argb: sp.colorArgb) : Color.gray.opacity(0.2)))
                                .onTapGesture { store.switchSpace(sp.id) }
                                .contextMenu { Button("Delete Space", role: .destructive) { store.deleteSpace(sp.id) } }
                                .dropDestination(for: String.self) { ids, _ in
                                    guard let id = ids.first, let t = store.state.tabs.first(where: { $0.id == id }), t.spaceId != sp.id else { return false }
                                    if store.profilesDiffer(t.spaceId, sp.id) { pendingMove = (id, sp.id) } else { store.move(tab: id, toSpace: sp.id) }
                                    return true
                                }
                        }
                        Button { showNewSpace = true } label: { Image(systemName: "plus") }.buttonStyle(.borderless)
                    }.padding(8)
                }
            }
            HStack {
                Button { store.geminiOpen.toggle() } label: { Text("✦").font(.title3) }.keyboardShortcut("g", modifiers: [.command, .shift])
                Spacer()
                Button { store.settingsSection = "security" } label: { Image(systemName: "shield.lefthalf.filled") }
                Button { store.settingsSection = "spaces" } label: { Image(systemName: "gearshape") }
            }.padding([.horizontal, .bottom], 12)
        }
        .alert("New Group", isPresented: Binding(get: { groupFor != nil }, set: { if !$0 { groupFor = nil } })) {
            TextField("Name", text: $groupName)
            Button("Create") { if let id = groupFor { store.createGroup(name: groupName, with: id) }; groupFor = nil; groupName = "" }
            Button("Cancel", role: .cancel) { groupFor = nil }
        }
        .alert("New Space", isPresented: $showNewSpace) {
            TextField("Name", text: $newSpaceName)
            Button("Create") { store.createSpace(name: newSpaceName, colorArgb: spaceColors[store.state.spaces.count % spaceColors.count], emoji: spaceEmojis[store.state.spaces.count % spaceEmojis.count]); newSpaceName = "" }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Switch Profile?", isPresented: Binding(get: { pendingMove != nil }, set: { if !$0 { pendingMove = nil } })) {
            Button("Move tab") { if let m = pendingMove { store.move(tab: m.tab, toSpace: m.space) }; pendingMove = nil }
            Button("Cancel", role: .cancel) { pendingMove = nil }
        } message: { Text("That Space uses a different Profile. The tab will be signed out of its sites.") }
    }

    private func chip(_ t: BrowserTab) -> some View {
        Text(String(t.displayTitle.first { $0.isLetter || $0.isNumber } ?? "•").uppercased())
            .frame(width: 32, height: 32).background(Circle().fill(Color.accentColor.opacity(0.85))).foregroundColor(.white)
    }

    private func row(_ t: BrowserTab) -> some View {
        let hidden = t.isPrivate && store.privateLocked
        return HStack {
            chip(t)
            Text(hidden ? "Private tab (locked)" : t.displayTitle).lineLimit(1)
            Spacer()
            if t.isPrivate { Image(systemName: "eyeglasses").font(.caption) }
            if t.temporary { Text("⏳").font(.caption) }
            Button { store.close(t.id) } label: { Image(systemName: "xmark").font(.caption) }.buttonStyle(.borderless)
        }
        .contentShape(Rectangle())
        .listRowBackground(store.state.activeTabId == t.id ? Color.accentColor.opacity(0.15) : Color.clear)
        .onTapGesture { store.select(t.id) }
        .draggable(t.id)
        .dropDestination(for: String.self) { ids, _ in if let id = ids.first { store.moveBefore(id, t.id); return true }; return false } // reorder
        #if canImport(UIKit)
        .hoverEffect() // pointer support on iPad
        #endif
        .contextMenu {
            Button(t.pinned ? "Unpin" : "Pin") { store.togglePin(t.id) }
            Button(t.favourite ? "Remove favourite" : "Make favourite") { store.toggleFavourite(t.id) }
            Button(t.temporary ? "Keep tab" : "Make temporary") { store.toggleTemporary(t.id) }
            Button("Hide tab") { store.toggleHidden(t.id) }
            Button("New group with this tab…") { groupFor = t.id }
            Button("Close tab", role: .destructive) { store.close(t.id) }
        }
    }
}


// MARK: - Compact tab rail for narrow foldables / expanded phone windows

struct CompactTabRail: View {
    @EnvironmentObject var store: BrowserStore
    @State private var showHidden = false

    private var visibleTabs: [BrowserTab] {
        store.state.tabs.filter { $0.spaceId == store.activeSpace.id && !$0.isPrivate && $0.isHidden != true }
    }
    private var hiddenTabs: [BrowserTab] {
        store.state.tabs.filter { $0.spaceId == store.activeSpace.id && !$0.isPrivate && $0.isHidden == true }
    }

    var body: some View {
        VStack(spacing: 8) {
            Button { store.newTab() } label: {
                Image(systemName: "plus").frame(width: 44, height: 44)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(visibleTabs) { tab in
                        Button { store.select(tab.id) } label: {
                            Image(systemName: store.state.activeTabId == tab.id ? "globe.americas.fill" : "globe")
                                .frame(width: 44, height: 44)
                                .background(store.state.activeTabId == tab.id ? Color.accentColor.opacity(0.16) : .clear,
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tab.displayTitle)
                        .contextMenu {
                            Button(tab.pinned ? "Unpin" : "Pin") { store.togglePin(tab.id) }
                            Button(tab.favourite ? "Remove favourite" : "Make favourite") { store.toggleFavourite(tab.id) }
                            Button("Hide tab") { store.toggleHidden(tab.id) }
                            Button("Close tab", role: .destructive) { store.close(tab.id) }
                        }
                    }
                }
            }
            if !hiddenTabs.isEmpty {
                Button { showHidden = true } label: {
                    Image(systemName: "eye.slash").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Show hidden tabs")
            }
            Spacer(minLength: 0)
            Button { store.settingsSection = "security" } label: {
                Image(systemName: "gearshape").frame(width: 44, height: 44)
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 8)
        .background(.regularMaterial)
        .sheet(isPresented: $showHidden) {
            NavigationStack {
                List(hiddenTabs) { tab in
                    HStack {
                        Text(tab.displayTitle).lineLimit(1)
                        Spacer()
                        Button("Show") { store.toggleHidden(tab.id); showHidden = false }
                    }
                }
                .navigationTitle("Hidden tabs")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showHidden = false } } }
            }
        }
    }
}

// MARK: - Detail

struct DetailView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.openWindow) private var openWindow
    @State private var pdfPicking = false
    /// Compact search bar: the toolbar keeps only the buttons chosen in Settings → Appearance (the menu always stays).
    private var compact: Bool { store.state.settings.searchBarStyle != "standard" }
    private func shows(_ id: String) -> Bool { !compact || store.state.settings.compactBarButtons.contains(id) }

    var body: some View {
        ZStack {
            if let tab = store.activeTab, !tab.url.isEmpty {
                if tab.isPrivate && store.privateLocked { PrivateLockView() }
                else {
                    HStack(spacing: 0) {
                        WebDetail(tab: tab)
                        if let split = store.state.tabs.first(where: { $0.id == store.state.splitTabId && $0.id != tab.id }) { Divider(); WebDetail(tab: split) }
                    }
                    if let b = store.securityBlocks[tab.id] { InterstitialView(tabId: tab.id, block: b) }
                }
            } else if let tab = store.activeTab, tab.isPrivate, store.privateLocked { PrivateLockView() }
            else { StartView() }
        }
        .sheet(isPresented: Binding(get: { store.organizeProposals != nil }, set: { if !$0 { store.organizeProposals = nil } })) { OrganizeTabsView(proposals: store.organizeProposals ?? []).environmentObject(store) }
        .fileImporter(isPresented: $pdfPicking, allowedContentTypes: [.pdf]) { r in if case .success(let u) = r { store.openPDFFile(u) } }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Group {
                    if shows("home") { Button { store.goHome() } label: { Image(systemName: "house") }.accessibilityLabel("Home") }
                    if shows("back") || shows("forward") { NavButtons() }
                }.buttonStyle(SpringButtonStyle())
            }
            ToolbarItem(placement: .principal) { if store.state.settings.searchBarPosition != "bottom" { AddressPill() } }
            ToolbarItemGroup(placement: .primaryAction) {
                Group {
                    if !compact, let l = store.netSpeed.label { Button { store.netSpeed.retest(store.state.settings.netSpeed) } label: { Text(l).font(.caption2) } }
                    if !compact, store.canFill(store.activeTab) { Button { store.fillCurrentPage() } label: { Image(systemName: "key.fill") } }
                    if shows("tabs") { Button { store.captureThumbs(); store.tabSwitcherOpen = true } label: { Image(systemName: "square.on.square") } }
                    if shows("bookmark") { Button { store.toggleBookmark() } label: { Image(systemName: "star") }.keyboardShortcut("d", modifiers: .command) }
                    if !compact { Button { store.geminiOpen.toggle() } label: { Text("✦") } }
                }.buttonStyle(SpringButtonStyle())
                Menu {
                    Button("Open PDF…") { pdfPicking = true }
                    Button("Reader view") { store.openReader() }
                    Button("Save for offline reading") { store.saveOffline() }
                    Button("Clip to research note") { store.clipToNote(nil) }
                    Button("Print") { store.activeSession?.printPage() }
                    Button("Open in Little window") { if let u = store.activeTab?.url, !u.isEmpty { openWindow(id: "little", value: u) } }
                    Button("Open in split view") { store.state.splitTabId = store.state.activeTabId }
                    Button("View archived copy") { if let u = store.activeTab?.url, u.hasPrefix("http") { store.navigate("https://web.archive.org/web/" + u, inNewTab: true) } }
                    Button("Organize tabs by topic") { store.organizeTabsByTopic() }
                    if store.state.tabs.contains(where: { $0.isPrivate }) { Button("Lock private tabs") { store.lockPrivate() } }
                    Button("Security & Privacy Centre") { store.settingsSection = "security" }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Search bar at the bottom (Settings → Appearance → Search bar), within thumb's reach.
            if store.state.settings.searchBarPosition == "bottom" { AddressPill(atBottom: true).padding(.horizontal, 12).padding(.vertical, 6) }
        }
    }
}

struct WebDetail: View {
    @EnvironmentObject var store: BrowserStore
    let tab: BrowserTab
    var body: some View {
        let session = store.session(for: tab)
        ProgressWrapper(session: session, tint: Color.fromSetting(store.state.settings.progressBarColor)) { WebViewHost(session: session) }.id(tab.id + tab.spaceId)
            .overlay { if store.coverTabId == tab.id { LoadingCoverView(session: session, tabId: tab.id) } }
    }
}

struct ProgressWrapper<Content: View>: View {
    @ObservedObject var session: WebSession
    var tint: Color? = nil   // Settings → Appearance → Loading bar colour (nil = system accent)
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) {
            if session.progress < 1 { ProgressView(value: session.progress).progressViewStyle(.linear).tint(tint) }
            content()
        }
    }
}

struct NavButtons: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View { if let s = store.activeSession { Inner(session: s) } else { EmptyView() } }
    struct Inner: View {
        @ObservedObject var session: WebSession
        var body: some View {
            Button { session.goBack() } label: { Image(systemName: "chevron.left") }.disabled(!session.canGoBack).keyboardShortcut("[", modifiers: .command)
            Button { session.goForward() } label: { Image(systemName: "chevron.right") }.disabled(!session.canGoForward).keyboardShortcut("]", modifiers: .command)
            Button { session.progress < 1 ? session.stop() : session.reload() } label: { Image(systemName: session.progress < 1 ? "xmark" : "arrow.clockwise") }.keyboardShortcut("r", modifiers: .command)
        }
    }
}

struct AddressPill: View {
    @EnvironmentObject var store: BrowserStore
    var atBottom = false
    var body: some View {
        if let s = store.activeSession { Host(session: s, atBottom: atBottom) } else { Pill(color: nil, light: true, atBottom: atBottom) }
    }

    /// Watches the page so the pill can take its colour.
    struct Host: View {
        @ObservedObject var session: WebSession
        let atBottom: Bool
        @EnvironmentObject var store: BrowserStore
        private let tick = Timer.publish(every: 2.5, on: .main, in: .common).autoconnect()
        var body: some View {
            Pill(color: session.pageColor, light: session.pageIsLight, atBottom: atBottom)
                .onReceive(tick) { _ in if store.state.settings.searchBarStyle == "compact_color" { session.refreshPageColor() } }   // follow the page as it scrolls or repaints
        }
    }

    struct Pill: View {
        @EnvironmentObject var store: BrowserStore
        let color: Color?
        let light: Bool
        let atBottom: Bool
        var body: some View {
            let style = store.state.settings.searchBarStyle        // standard | compact | compact_color
            let compact = style != "standard"
            let tint: Color? = style == "compact_color" ? color : nil
            let fg: Color? = tint == nil ? nil : (light ? Color.black : Color.white)
            HStack(spacing: 6) {
                if let t = store.activeTab, !t.url.isEmpty {
                    let secure = t.url.hasPrefix("https://")
                    Button { store.siteInfoOpen = true } label: { Image(systemName: secure ? "lock.fill" : "exclamationmark.triangle.fill").foregroundColor(secure ? (fg ?? Color.accentColor) : .red) }.buttonStyle(.plain)
                        .accessibilityLabel(secure ? "Secure connection. Site details" : "Not secure. Site details")
                    if t.isPrivate { Text("🕶").font(.caption) }
                }
                Button { store.commandBarOpen = true } label: {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(addressText(compact: compact))
                            .font(compact ? .footnote : .body)
                            .foregroundColor(fg)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .frame(minWidth: atBottom ? 0 : 180, maxWidth: atBottom ? .infinity : 420, alignment: .leading)
                }.buttonStyle(.plain)
            }
            .padding(.vertical, compact ? 3 : 6).padding(.horizontal, compact ? 10 : 12)
            .pillBackground(tint)
            .shadow(color: .black.opacity(compact ? 0.28 : 0), radius: compact ? 7 : 0, y: compact ? 2 : 0)   // compact = a floating oval
        }
        private func addressText(compact: Bool) -> String {
            guard let url = store.activeTab.flatMap({ $0.url.isEmpty ? nil : $0.url }) else { return "Search" }
            return compact ? (AirTrafficControl.host(of: url) ?? url) : url   // slim styles show just the site name
        }
    }
}

extension View {
    /// The pill's background: the page's own colour when there is one, otherwise the usual glass.
    @ViewBuilder func pillBackground(_ tint: Color?) -> some View {
        if let tint { self.background(tint, in: Capsule()) } else { self.glassCapsule() }
    }
}

struct StartView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var newsOpen = false
    @AppStorage("dailyNewsPaperEnabled") private var newsEnabled = true
    var body: some View {
        VStack(spacing: 14) {
            Image("HydrogenMark").resizable().scaledToFit().frame(width: 84, height: 84)
            Text("Hydrogen").font(.largeTitle).bold()
            Text("\(store.activeSpace.emoji) \(store.activeSpace.name)").font(.headline).foregroundColor(Color(argb: store.activeSpace.colorArgb))
            Button { store.commandBarOpen = true } label: { Label("Search", systemImage: "magnifyingglass").padding().frame(maxWidth: 420).glassCapsule() }.buttonStyle(.plain)
            if newsEnabled { Button { newsOpen = true } label: { Text("📰 Daily Business News") }.buttonStyle(.plain) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
        .dailyBusinessNews(paperOpen: $newsOpen) { url in store.navigate(url, inNewTab: true) }
    }
}

// MARK: - Full-page interstitial, private lock, site info, permission sheet

struct InterstitialView: View {
    @EnvironmentObject var store: BrowserStore
    let tabId: String
    let block: SecurityBlock
    @State private var details = false
    @State private var confirm = false
    var body: some View {
        let danger = block.kind == "cert"
        ZStack {
            (danger ? Color(red: 0.48, green: 0.12, blue: 0.12) : Color(red: 0.36, green: 0.29, blue: 0.10)).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(danger ? "⛔" : "⚠️").font(.system(size: 52))
                    Text(block.title).font(.title).bold().foregroundColor(.white)
                    Text(block.explanation).foregroundColor(.white.opacity(0.9))
                    Text(block.host).font(.footnote).foregroundColor(.white.opacity(0.7))
                    Button("Back to safety") { store.blockBack(tabId) }.buttonStyle(.borderedProminent).tint(.white).foregroundColor(.black)
                    Button(details ? "Hide details" : "Why was this blocked?") { details.toggle() }.foregroundColor(.white)
                    if details {
                        ForEach(block.details, id: \.self) { Text("• \($0)").font(.footnote).foregroundColor(.white.opacity(0.85)) }
                        if block.proceed != nil {
                            if !confirm { Button("I understand the risk — continue anyway") { confirm = true }.foregroundColor(Color(red: 1, green: 0.7, blue: 0.67)) }
                            else { Button("Continue to \(block.host) (unsafe)", role: .destructive) { store.blockProceed(tabId) }.buttonStyle(.borderedProminent) }
                        } else { Text(block.kind == "cert" ? "TheBrowser never bypasses certificate validation on Apple platforms." : "Bypassing is disabled in Strict mode.").font(.footnote).foregroundColor(.white.opacity(0.8)) }
                    }
                }.padding(24).frame(maxWidth: 560)
            }
        }
    }
}

struct PrivateLockView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        VStack(spacing: 12) {
            Text("🔒").font(.system(size: 56))
            Text("Private tabs are locked").font(.title2)
            Text("Unlock with Face ID, Touch ID or your passcode.").font(.footnote).foregroundColor(.secondary)
            Button("Unlock") { Task { await store.unlockPrivate() } }.buttonStyle(.borderedProminent)
            Button("Clear all private sessions", role: .destructive) { store.clearAllPrivate() }
            Text("Private browsing doesn't hide your activity from websites, your network or your internet provider.").font(.caption2).foregroundColor(.secondary).multilineTextAlignment(.center).padding(.top, 12)
        }.padding().frame(maxWidth: .infinity, maxHeight: .infinity).background(.regularMaterial)
    }
}

struct SiteInfoView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                if let t = store.activeTab {
                    let host = AirTrafficControl.host(of: t.url)
                    let ps = store.pageShield[t.id]
                    Section {
                        let https = t.url.hasPrefix("https://")
                        Label(https ? "Secure connection (HTTPS). WebKit validated the certificate; details appear only if there is a problem." : "Not secure: this page uses HTTP.", systemImage: https ? "lock.fill" : "exclamationmark.triangle.fill").foregroundColor(https ? .green : .orange)
                        if ps?.upgraded == true { Text("Upgraded from HTTP to HTTPS by HTTPS-First.").font(.footnote) }
                        Toggle("Protection for this site", isOn: Binding(get: { store.siteShieldOn(host) }, set: { _ in if let host { store.toggleSiteShield(host) } })).disabled(host == nil)
                    }
                    Section("Changed on this page (real events)") {
                        let list = ShieldEvent.allCases.filter { (ps?.counts[$0] ?? 0) > 0 }
                        if list.isEmpty { Text("Nothing blocked or changed on this page so far.").font(.footnote) }
                        ForEach(list, id: \.self) { e in HStack { Text(e.label); Spacer(); Text("\(ps?.counts[e] ?? 0)") } }
                        Text("WebKit doesn't report which requests its content rules blocked, so tracker and ad block counts can't be shown on Apple platforms. Rules are active when Protection is on.").font(.caption2).foregroundColor(.secondary)
                    }
                    Section("Permissions for this site") {
                        let origin = URL(string: t.url).flatMap { u in u.host.map { "\(u.scheme ?? "https")://\($0)" } } ?? ""
                        let pid = store.activeSpace.profileId
                        let rules = store.state.permissions.filter { $0.profileId == pid && $0.origin == origin }
                        if rules.isEmpty { Text("No saved permissions. Camera and microphone always ask first.").font(.footnote) }
                        ForEach(rules, id: \.kind) { r in Text("\(PermissionKinds.of(r.kind)?.label ?? r.kind): \(r.mode)") }
                    }
                    if t.isPrivate { Text("Private tab: extensions don't run and nothing is saved.").font(.footnote) }
                    Button("Site settings & Security Centre") { dismiss(); store.settingsSection = "permissions" }
                }
            }
            .navigationTitle("Site details")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.frame(minWidth: 420, minHeight: 520)
    }
}

struct PermissionSheet: View {
    @EnvironmentObject var store: BrowserStore
    let prompt: PermissionPrompt
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Allow \(URL(string: prompt.origin)?.host ?? prompt.origin)?").font(.title3).bold()
            ForEach(prompt.kinds, id: \.self) { k in if let p = PermissionKinds.of(k) { Text("• \(p.label): this site \(p.reason)").font(.callout) } }
            Text(prompt.isPrivate ? "Private tab: your choice lasts only until private sessions are cleared." : "Choose how long to allow it. You can change this later in Settings → Permissions.").font(.footnote).foregroundColor(.secondary)
            Button("Allow this time") { prompt.decide("once") }.buttonStyle(.borderedProminent)
            if !prompt.isPrivate { Button("Allow for 24 hours") { prompt.decide("day") } }
            Button("Always allow on this site") { prompt.decide("always") }
            Button("Block") { prompt.decide("block") }
            Button("Always block on this site", role: .destructive) { prompt.decide("block_always") }
        }.padding(24).presentationDetents([.medium]).interactiveDismissDisabled()
    }
}

struct ExtensionApprovalView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let ext: InstalledExtension
    @State private var chosen = Set<String>()
    @State private var ack = false
    var body: some View {
        NavigationStack {
            List {
                Section { Text("Version \(ext.version) · Publisher: \(ext.publisher.isEmpty ? "not stated (self-declared, unverified)" : ext.publisher)").font(.footnote) }
                Section("Sites it may read and change") {
                    ForEach(ext.hostPatterns, id: \.self) { p in
                        let broad = ExtensionSecurity.isBroad(p)
                        Toggle(p + (broad ? "  ⚠ every website" : ""), isOn: Binding(get: { chosen.contains(p) }, set: { on in if on { if !broad || ack { chosen.insert(p) } else { store.banner = "Tick the warning box first." } } else { chosen.remove(p) } }))
                            .foregroundColor(broad ? .red : .primary)
                    }
                    if ext.hostPatterns.contains(where: ExtensionSecurity.isBroad) { Toggle("I understand “all websites” lets it read everything I see and type on every page.", isOn: $ack).font(.footnote).foregroundColor(.red) }
                }
                if !ext.permissions.isEmpty { Section("Requested permissions") { Text(ext.permissions.joined(separator: ", ")).font(.footnote); Text("Powerful ones (\(ExtensionSecurity.powerful.sorted().prefix(5).joined(separator: ", "))…) are denied by default.").font(.caption2) } }
                if !ext.findings.isEmpty { Section("Security checks (heuristic, not a malware scan)") { ForEach(ext.findings, id: \.self) { Text("• \($0)").font(.footnote) } } }
                Section { Text("WebKit runs the extension. Not every Chrome API exists in WebKit; tab/window APIs aren't provided by this build. It never runs in private tabs.").font(.caption2) }
            }
            .navigationTitle("Enable \(ext.name)?")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(ext.granted ? "Cancel" : "Remove") { if !ext.granted { store.removeExtension(ext.id) }; store.extensionToApprove = nil } }
                ToolbarItem(placement: .confirmationAction) { Button("Enable") { store.approveExtension(ext.id, patterns: Array(chosen)) }.disabled(chosen.isEmpty) }
            }
            .onAppear { chosen = Set(ext.hostPatterns.filter { !ExtensionSecurity.isBroad($0) }) }
        }.frame(minWidth: 420, minHeight: 520)
    }
}

// MARK: - Command bar + tab switcher

struct CommandBarView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) var dismiss
    @State private var q = ""
    @State private var suggestions: [String] = []
    @FocusState private var focused: Bool

    private struct Item: Identifiable { let id = UUID(); let label: String; let sub: String; let run: () -> Void }

    private var items: [Item] {
        let l = q.lowercased()
        var out: [Item] = []
        if !l.isEmpty {
            out.append(Item(label: "Go / search: \(q)", sub: "Open in this tab") { store.navigate(q); dismiss() })
            out.append(Item(label: "Open in new tab: \(q)", sub: "Air Traffic Control applies") { store.navigate(q, inNewTab: true); dismiss() })
        }
        for sg in suggestions { out.append(Item(label: sg, sub: "Search suggestion") { store.navigate(sg); dismiss() }) }
        for sp in store.state.spaces where sp.id != store.state.activeSpaceId && (l.isEmpty || sp.name.lowercased().contains(l)) {
            out.append(Item(label: "Switch to \(sp.emoji) \(sp.name)", sub: "Space") { store.switchSpace(sp.id); dismiss() })
        }
        for t in store.state.tabs where !l.isEmpty && !(t.isPrivate && store.privateLocked) && (t.displayTitle.lowercased().contains(l) || t.url.lowercased().contains(l)) {
            out.append(Item(label: t.displayTitle, sub: t.isPrivate ? "Private tab" : "Tab") { store.select(t.id); dismiss() })
        }
        for b in store.state.bookmarks where b.profileId == store.activeSpace.profileId && !l.isEmpty && (b.title.lowercased().contains(l) || b.url.lowercased().contains(l)) {
            out.append(Item(label: b.title, sub: "Bookmark") { store.navigate(b.url); dismiss() })
        }
        if l.isEmpty || "private".contains(l) { out.append(Item(label: "New private tab", sub: "🕶") { store.newTab(openCommandBar: false, isPrivate: true); store.commandBarOpen = true }) }
        if l.isEmpty || ("gemini".contains(l) || "hydrogen ai".contains(l)) { out.append(Item(label: "Open Hydrogen AI", sub: "✦") { store.geminiOpen = true; dismiss() }) }
        if l.isEmpty || "security".contains(l) { out.append(Item(label: "Security & Privacy Centre", sub: "") { store.settingsSection = "security"; dismiss() }) }
        return out
    }

    var body: some View {
        VStack(spacing: 8) {
            TextField("Search, enter address, or type a command", text: $q)
                .textFieldStyle(.roundedBorder).focused($focused).onSubmit { items.first?.run() }
                .onChange(of: q) { _, new in Task { suggestions = store.state.settings.searchSuggestions ? await UrlResolver.suggestions(new, engine: store.state.settings.searchEngine) : [] } }
                #if canImport(UIKit)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.webSearch)
                #endif
            List(items) { i in Button { i.run() } label: { VStack(alignment: .leading) { Text(i.label).lineLimit(1); if !i.sub.isEmpty { Text(i.sub).font(.caption).foregroundColor(.secondary) } } } }
        }.padding().frame(minWidth: 420, minHeight: 360).onAppear { focused = true }
    }
}

struct TabSwitcherView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            let tabs = store.state.tabs.filter { $0.spaceId == store.state.activeSpaceId || $0.isPrivate }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                    ForEach(tabs) { t in
                        let hide = t.isPrivate && store.privateLocked
                        VStack(alignment: .leading, spacing: 4) {
                            ZStack {
                                Rectangle().fill(Color.gray.opacity(0.2))
                                if !hide, let img = store.thumbs[t.id] {
                                    #if canImport(UIKit)
                                    Image(uiImage: img).resizable().scaledToFill()
                                    #else
                                    Image(nsImage: img).resizable().scaledToFill()
                                    #endif
                                } else { Text(String(t.displayTitle.first ?? "•")).font(.largeTitle) }
                            }.frame(height: 110).clipped().cornerRadius(10)
                            HStack { if t.isPrivate { Text("🕶").font(.caption) }; Text(hide ? "Private tab (locked)" : t.displayTitle).font(.caption).lineLimit(1); Spacer(); Button { store.close(t.id) } label: { Image(systemName: "xmark").font(.caption) }.buttonStyle(.borderless) }
                        }.onTapGesture { store.select(t.id); dismiss() }
                    }
                }.padding()
            }
            .navigationTitle("\(store.activeSpace.emoji) \(store.activeSpace.name) · \(tabs.count) tabs")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("+ Tab") { dismiss(); store.newTab() }
                    Button("+ Private") { dismiss(); store.newTab(isPrivate: true) }
                }
            }
        }.frame(minWidth: 480, minHeight: 480)
    }
}

/// Little-Arc-style lightweight window (separate scene: floats on iPadOS 26 windowing and on macOS).
struct LittleWindowView: View {
    let url: String
    @StateObject private var session = WebSession(context: SessionContext(dataStore: .default(), ruleList: nil, extensionController: nil, shield: BrowserStore.shared.state.settings.shield, isPrivate: false, seed: UUID().uuidString, captureCredentials: false))
    @Environment(\.openURL) private var openURL
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: session.url.hasPrefix("https://") ? "lock.fill" : "exclamationmark.triangle.fill").font(.caption)
                Text(AirTrafficControl.host(of: session.url) ?? url).lineLimit(1)
                Spacer()
                Button("Open in TheBrowser") { BrowserStore.shared.openLink(url) }
            }.padding(8)
            ProgressWrapper(session: session, tint: Color.fromSetting(BrowserStore.shared.state.settings.progressBarColor)) { WebViewHost(session: session) }
        }.onAppear { session.load(url) }
    }
}

