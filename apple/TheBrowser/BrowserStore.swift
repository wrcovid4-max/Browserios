import SwiftUI
import WebKit
import CryptoKit

struct PendingSend: Identifiable {
    let id = UUID()
    let prompt: String
    let items: [(label: String, text: String)]
}

struct RoutePromptInfo: Identifiable { let id = UUID(); let url: String; let target: Space; let current: Space }
struct SavePromptInfo: Identifiable { let id = UUID(); let origin: String; let username: String; let password: String }

/// decide(mode): once | day | always | block | block_always
struct PermissionPrompt: Identifiable {
    let id = UUID(); let origin: String; let kinds: [String]; let isPrivate: Bool
    let decide: (String) -> Void
}

@MainActor
final class BrowserStore: ObservableObject {
    static let shared = BrowserStore()

    @Published var state: BrowserState { didSet { scheduleSave() } }
    @Published var stats = ProtectionStats()
    @Published var pageShield: [String: PageShield] = [:]
    @Published var securityBlocks: [String: SecurityBlock] = [:]
    @Published var thumbs: [String: PlatformImage] = [:]

    // UI flags
    @Published var commandBarOpen = false
    @Published var coverTabId: String? = nil              // loading screen shown over this tab
    @Published var organizeProposals: [TopicProposal]? = nil // "Organize tabs by topic" review sheet
    @Published var geminiOpen = false
    @Published var settingsSection: String?     // non-nil = settings sheet open on that section
    @Published var siteInfoOpen = false
    @Published var tabSwitcherOpen = false
    @Published var reader: ReaderArticle?
    @Published var linkPreview: LinkPreviewItem?
    @Published var chromeHiddenTab: String?     // the tab whose bars are tucked away while scrolling
    private var chromeToggledAt = Date.distantPast
    @Published var docsTypingTab: String?       // Google Docs focus mode: the tab being typed in
    @Published var hoverTabId: String?          // the tab the pointer is resting on
    private var loadStarted: [String: Date] = [:]
    @Published var routePrompt: RoutePromptInfo?
    @Published var pendingSend: PendingSend?
    @Published var permissionPrompt: PermissionPrompt?
    @Published var savePrompt: SavePromptInfo?
    @Published var banner: String?
    @Published var recap = RecapData()
    @Published var recapFresh: [BadgeDef] = []      // badges unlocked since the person last looked
    @Published var recapJump: String?               // "weekly" | "annual" | "achievements": open that screen in Settings → Recaps
    @Published var media: MediaInfo?
    @Published var shortcutsOpen = false
    @Published var privateLocked = false
    @Published var backgroundImage: PlatformImage?
    @Published var pdf: PDFPayload?
    @Published var credentials: [Credential]?   // decrypted only while unlocked
    @Published var breachResult: String?

    // Gemini
    @Published var messages: [ChatMessage] = []
    @Published var streaming = ""
    @Published var generating = false
    @Published var geminiError: String?
    private var geminiTask: Task<Void, Never>?
    private var sessionConsent = false
    private let gemini = GeminiClient()

    let downloads = DownloadCenter()
    let netSpeed = NetSpeedMonitor()
    private var sessions: [String: WebSession] = [:]
    private var autoReaderShown: [String: String] = [:] // tab → last address opened by itself, so closing it stays closed
    private var saveTask: Task<Void, Never>?
    private var ruleList: WKContentRuleList?
    private var privateStore: WKWebsiteDataStore?
    private let shieldSeed = UUID().uuidString
    private var privatePerms: [String: String] = [:]
    private var vaultTimer: Task<Void, Never>?

    let engineName = "WebKit · WKWebView"

    private static var dir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("TheBrowser", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static var stateURL: URL { dir.appendingPathComponent("state.json") }
    private static var statsURL: URL { dir.appendingPathComponent("protection_stats.json") }
    static var offlineDir: URL { let d = dir.appendingPathComponent("offline", isDirectory: true); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); return d }

    init() {
        if let d = try? Data(contentsOf: Self.stateURL), let s = try? JSONDecoder().decode(BrowserState.self, from: d) { state = s } else { state = BrowserState() }
        if let d = try? Data(contentsOf: Self.statsURL), let s = try? JSONDecoder().decode(ProtectionStats.self, from: d) { stats = s }
        if let d = try? Data(contentsOf: Self.recapURL), let r = try? JSONDecoder().decode(RecapData.self, from: d) { recap = r }
        downloads.onDone = { [weak self] priv in Task { @MainActor in
            guard let self, !priv, !self.state.settings.features.disableHistory else { return }
            self.recapChange { RecapRecorder.download(&$0, nowMs: nowMillis()) }
        } }
        startMediaWatch()
        #if canImport(UIKit)
        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.saveRecapNow()
            RecapNotifications.reschedule(self.recap, self.state.settings.features)   // arms the next Monday / December notice
        }
        #endif
        downloads.onRisky = { [weak self] in self?.record(.dangerousDownload) }
        if !state.settings.googleDefaultApplied { state.settings.searchEngine = "google"; state.settings.googleDefaultApplied = true }
        maintainPermissions()
        netSpeed.apply(state.settings.netSpeed)
        loadBackgroundImage()
        Task { await rebuildRules() }
    }

    // MARK: recaps (Hydrogen Weekly / Annual): real events only, stored on this device, never for private tabs
    private static var recapURL: URL { dir.appendingPathComponent("recap.json") }
    private var recapSaveTask: Task<Void, Never>?
    private var lastBadgeCheck: Int64 = 0

    func recapChange(_ f: (inout RecapData) -> Void) {
        var next = recap
        f(&next)
        let t = nowMillis()
        if t - lastBadgeCheck > 30_000 {          // badge conditions scan every day; once per 30 s is plenty
            lastBadgeCheck = t
            let fresh = Achievements.unlockNew(&next, nowMs: t, today: Date())
            if !fresh.isEmpty { recapFresh += fresh; banner = "Achievement unlocked: \(fresh[0].name)"; RecapNotifications.achievement(fresh[0].name, enabled: state.settings.features.recapNotifyAchievements) }
        }
        if next == recap { return }
        recap = next
        recapSaveTask?.cancel()
        recapSaveTask = Task { try? await Task.sleep(nanoseconds: 3_000_000_000); if Task.isCancelled { return }; saveRecapNow() }
    }
    func saveRecapNow() { if let d = try? JSONEncoder().encode(recap) { try? d.write(to: Self.recapURL, options: .atomic) } }
    func recapSetEnabled(_ on: Bool) { recapChange { $0.enabled = on } }
    func recapClear() { recap = RecapRecorder.clearAll(recap); recapFresh = []; saveRecapNow() }

    private func recapVisit(_ tabId: String, _ url: String) {
        guard url.hasPrefix("http"), let t = tab(tabId), let host = AirTrafficControl.host(of: url) else { return }
        guard PrivacyRules.mayRecordHistory(state.settings.features, tabIsPrivate: t.isPrivate, host: host) else { return }
        let open = state.tabs.filter { !$0.isPrivate }.count
        recapChange { RecapRecorder.visit(&$0, host: host, tabCount: open, nowMs: nowMillis()) }
    }
    private func isSearchInput(_ input: String) -> Bool {
        let t = input.trimmingCharacters(in: .whitespaces), l = t.lowercased()
        if t.isEmpty || l.hasPrefix("http://") || l.hasPrefix("https://") || l.hasPrefix("about:") || l.hasPrefix("data:") { return false }
        return t.contains(" ") || !(t.contains(".") || l.hasPrefix("localhost"))
    }

    // MARK: website appearance + playback speed (applied after each page load)
    private var appearanceApplied = Set<String>()
    func applySiteAppearance(_ tabId: String, _ url: String) {
        guard let host = AirTrafficControl.host(of: url), let s = sessions[tabId] else { return }
        let f = state.settings.features
        let css = SiteAppearanceCss.css(SiteAppearanceCss.forHost(f, host))
        if !css.isEmpty || appearanceApplied.contains(tabId) {
            Task { _ = await s.evaluateString(SiteAppearanceCss.installJs(css)) }
            if css.isEmpty { appearanceApplied.remove(tabId) } else { appearanceApplied.insert(tabId) }
        }
        if f.playbackSpeed != 1 { Task { _ = await s.evaluateString(PlaybackSpeed.js(f.playbackSpeed)) } }
    }
    func reapplySiteAppearance() { for t in state.tabs { applySiteAppearance(t.id, t.url) } }
    func cyclePlaybackSpeed() {
        let n = PlaybackSpeed.next(state.settings.features.playbackSpeed)
        state.settings.features.playbackSpeed = n
        if let s = activeSession { Task { _ = await s.evaluateString(PlaybackSpeed.js(n)) } }
        banner = "Playback speed \(PlaybackSpeed.label(n))"
    }

    // MARK: Mini Player (controls for the media on the current page; polls only while the page has media and the setting is on)
    private var mediaTask: Task<Void, Never>?
    private var mediaDismissed: String?          // tab + address whose player the person closed
    private var mediaDismissedPlaying = false
    private var mediaKey: String { "\(state.activeTabId ?? "") \(activeTab?.url ?? "")" }
    /// Closes the player without touching the sound. It returns on another page, or when paused media starts again.
    func dismissMedia() {
        mediaDismissed = mediaKey
        mediaDismissedPlaying = media?.playing == true
        media = nil
    }
    func turnOffMiniPlayer() {
        state.settings.features.miniPlayer = false
        media = nil
        banner = "Player off. Turn it back on in Settings, Tabs, privacy & more."
    }
    func startMediaWatch() {
        if mediaTask != nil { return }
        mediaTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard let self else { return }
                guard self.state.settings.features.miniPlayer, let s = self.activeSession, self.activeTab?.url.isEmpty == false, self.settingsSection == nil, !self.tabSwitcherOpen else { self.media = nil; continue }
                let found = MiniPlayer.parse(await s.evaluateString(MiniPlayer.pollJs))
                if self.mediaDismissed == self.mediaKey {
                    if found?.playing != true { self.mediaDismissedPlaying = false }
                    else if !self.mediaDismissedPlaying { self.mediaDismissed = nil }   // started again
                }
                self.media = self.mediaDismissed == self.mediaKey ? nil : found
            }
        }
    }
    func mediaToggle() { if let s = activeSession { Task { _ = await s.evaluateString(MiniPlayer.toggleJs) } }; if var m = media { m.playing.toggle(); media = m } }
    func mediaSeek(_ seconds: Int) { if let s = activeSession { Task { _ = await s.evaluateString(MiniPlayer.seekJs(seconds)) } } }

    // MARK: reload without blocking: the site's protection is off for this one load, then restored
    private var unblockedReloads: [String: String] = [:]
    func reloadWithoutBlocking() {
        guard let t = activeTab, let host = AirTrafficControl.host(of: t.url)?.lowercased() else { activeSession?.reload(); return }
        if state.settings.shield.siteOff.contains(host) { activeSession?.reload(); return }
        updateShield { $0.siteOff.append(host) }
        unblockedReloads[t.id] = host
        banner = "Reloading \(host) without blocking, once."
        let id = t.id
        Task { try? await Task.sleep(nanoseconds: 1_000_000_000); activeSession?.reload()
               try? await Task.sleep(nanoseconds: 60_000_000_000); finishUnblockedReload(id) }   // safety net
    }
    private func finishUnblockedReload(_ tabId: String) {
        guard let host = unblockedReloads.removeValue(forKey: tabId) else { return }
        updateShield { if let i = $0.siteOff.firstIndex(of: host) { $0.siteOff.remove(at: i) } }
    }

    // MARK: tabs
    @discardableResult func duplicateTab(_ id: String) -> String? {
        guard let t = tab(id), let i = state.tabs.firstIndex(where: { $0.id == id }) else { return nil }
        let copy = TabLogic.duplicate(t, newId: UUID().uuidString)
        state.tabs.insert(copy, at: i + 1)
        state.activeTabId = copy.id; state.activeSpaceId = copy.spaceId
        return copy.id
    }
    func closeTabs(_ ids: Set<String>) { for id in ids { close(id) } }
    func pinTabs(_ ids: Set<String>, _ pinned: Bool) { for i in state.tabs.indices where ids.contains(state.tabs[i].id) { state.tabs[i].pinned = pinned } }

    // MARK: PDF
    /// Fetches the PDF with the tab's own cookies (so signed-in documents work) and opens it in the editor.
    func openPDF(_ url: URL, session: WebSession, isPrivate: Bool) async {
        var req = URLRequest(url: url); req.timeoutInterval = 60
        let cookies = await session.webView.configuration.websiteDataStore.httpCookieStore.allCookies().filter { c in url.host.map { $0.hasSuffix(c.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) } ?? false }
        HTTPCookie.requestHeaderFields(with: cookies).forEach { req.setValue($1, forHTTPHeaderField: $0) }
        do { let (d, _) = try await URLSession.shared.data(for: req); pdf = PDFPayload(data: d, name: url.lastPathComponent.isEmpty ? "document.pdf" : url.lastPathComponent, isPrivate: isPrivate) }
        catch { banner = "Couldn't open the PDF: \(error.localizedDescription)" }
    }
    func openPDFFile(_ url: URL) {
        let s = url.startAccessingSecurityScopedResource(); defer { if s { url.stopAccessingSecurityScopedResource() } }
        if let d = try? Data(contentsOf: url) { pdf = PDFPayload(data: d, name: url.lastPathComponent, isPrivate: false) } else { banner = "Couldn't read that PDF." }
    }

    // MARK: appearance
    private var bgURL: URL { Self.dir.appendingPathComponent("background.img") }
    func loadBackgroundImage() {
        guard state.settings.theme.imageFile != nil, let d = try? Data(contentsOf: bgURL) else { backgroundImage = nil; return }
        #if canImport(UIKit)
        backgroundImage = UIImage(data: d)
        #else
        backgroundImage = NSImage(data: d)
        #endif
    }
    func setBackgroundImage(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource(); defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { banner = "Couldn't read that picture."; return }
        try? d.write(to: bgURL, options: .atomic)
        state.settings.theme.imageFile = "background.img"; state.settings.theme.mode = "image"; loadBackgroundImage()
    }
    func removeBackgroundImage() { try? FileManager.default.removeItem(at: bgURL); state.settings.theme.imageFile = nil; backgroundImage = nil; if state.settings.theme.mode == "image" { state.settings.theme.mode = "default" } }

    // MARK: persistence (private tabs are stripped, never written)
    private func scheduleSave() {
        saveTask?.cancel()
        var snap = state
        snap.tabs = snap.tabs.filter { !$0.isPrivate }
        if let a = snap.activeTabId, !snap.tabs.contains(where: { $0.id == a }) { snap.activeTabId = nil }
        snap.splitTabId = snap.tabs.contains(where: { $0.id == snap.splitTabId }) ? snap.splitTabId : nil
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            if let d = try? JSONEncoder().encode(snap) { try? d.write(to: Self.stateURL, options: .atomic) }
        }
    }

    private func saveStats() { if let d = try? JSONEncoder().encode(stats) { try? d.write(to: Self.statsURL, options: .atomic) } }
    private func record(_ e: ShieldEvent) { stats.record(e); saveStats() }
    func resetStats() { stats = ProtectionStats(); saveStats() }

    var activeSpace: Space { state.spaces.first { $0.id == state.activeSpaceId } ?? state.spaces[0] }
    var activeTab: BrowserTab? { state.tabs.first { $0.id == state.activeTabId } }
    func tab(_ id: String) -> BrowserTab? { state.tabs.first { $0.id == id } }

    // MARK: engine sessions
    /// Per-Profile persistent data stores (shared on iOS 16); private tabs share one non-persistent store that is dropped when the last private tab closes.
    func dataStore(for t: BrowserTab) -> WKWebsiteDataStore {
        if t.isPrivate { if privateStore == nil { privateStore = .nonPersistent() }; return privateStore! }
        let pid = state.spaces.first { $0.id == t.spaceId }?.profileId ?? "default"
        if let p = state.profiles.first(where: { $0.id == pid }), let sid = p.dataStoreId, let _ = UUID(uuidString: sid) { return .default() }   // iOS 16: separate per-Profile website data needs iOS 17, so Profiles share one store here
        return .default()
    }

    func rebuildRules() async {
        let sh = state.settings.shield
        let t = sh.effective()
        let set = ContentRules.ToggleSet(trackers: t.trackers, ads: t.ads, social: t.social, thirdPartyCookies: t.thirdPartyCookies)
        let json = ContentRules.json(set, https: sh.httpsMode != "off")
        let id = "tb-" + SHA256.hash(data: Data(json.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        ruleList = try? await WKContentRuleListStore.default().compileContentRuleList(forIdentifier: id, encodedContentRuleList: json)
        refreshShield()
    }

    private func context(for t: BrowserTab) -> SessionContext {
        let sh = state.settings.shield
        var eff = sh
        if t.isPrivate { // private tabs always get the core protections
            var c = sh.effective(); c.trackers = true; c.ads = true; c.social = true; c.thirdPartyCookies = true; c.fpCanvas = true; c.fpWebgl = true; c.fpAudio = true; c.stripParams = true; c.bounce = true
            eff.level = "custom"; eff.custom = c
        }
        let pid = state.spaces.first { $0.id == t.spaceId }?.profileId ?? "default"
        let jsBlocked = Set(t.isPrivate ? [] : state.permissions.filter { $0.profileId == pid && $0.kind == "javascript" && $0.mode == "block" }.compactMap { URL(string: $0.origin)?.host })
        return SessionContext(dataStore: dataStore(for: t), ruleList: ruleList, 
                              shield: eff, isPrivate: t.isPrivate, seed: shieldSeed + (t.isPrivate ? "private" : ""),
                              captureCredentials: state.settings.passwordManager && !t.isPrivate, jsBlockedHosts: jsBlocked, blockAiOverviews: state.settings.blockAiOverviews, textZoom: state.settings.defaultZoom)
    }

    /// The same protections and Profile as the page on screen, without password capture.
    func previewContext() -> SessionContext {
        var c = context(for: activeTab ?? BrowserTab(id: "preview", spaceId: state.activeSpaceId, url: "", isPrivate: false))
        c.captureCredentials = false
        return c
    }

    /// Counts a menu command, only if Feature use is switched on and never for a private tab.
    func countUse(_ name: String) { if activeTab?.isPrivate != true { TelemetryStore.shared.record("usage", name) } }

    func isLoaded(_ tabId: String) -> Bool { sessions[tabId] != nil }
    func showHover(_ tabId: String) {
        hoverTabId = tabId
        if let s = sessions[tabId] { Task { if let image = await s.snapshot() { thumbs[tabId] = image } } }
    }

    func copyLink(_ url: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = url
        #else
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(url, forType: .string)
        #endif
        banner = "Link copied."
    }

    private func setBarsHidden(_ tabId: String, _ hidden: Bool) {
        guard state.settings.immersiveScroll, tabId == state.activeTabId, (chromeHiddenTab == tabId) != hidden,
              Date().timeIntervalSince(chromeToggledAt) > 0.45 else { return } // ignore the shift caused by the bars moving
        chromeToggledAt = Date()
        chromeHiddenTab = hidden ? tabId : nil
    }

    func refreshShield() {
        for (id, s) in sessions { if let t = tab(id) { s.updateContext(context(for: t)) } }
    }

    func session(for t: BrowserTab) -> WebSession {
        if let s = sessions[t.id] { return s }
        let s = WebSession(context: context(for: t))
        let id = t.id
        s.onOpenInNewTab = { [weak self] url in Task { @MainActor in self?.openLink(url) } }
        s.onFinished = { [weak self] url, title in Task { @MainActor in
            guard let self, let cur = self.tab(id) else { return }
            self.update(id) { $0.url = url; if !title.isEmpty { $0.title = title } }
            if !cur.isPrivate { self.addHistory(cur, url, title) }
            self.recapVisit(id, url)
            self.applySiteAppearance(id, url)
            self.finishUnblockedReload(id)
            self.maybeAutoReader(id, url)
            if self.state.settings.docsFocusMode, DocsFocus.applies(to: url) { _ = await self.sessions[id]?.evaluateString(DocsFocus.script) }
            if let started = self.loadStarted.removeValue(forKey: id), !cur.isPrivate { TelemetryStore.shared.record("performance", Telemetry.loadBucket(Date().timeIntervalSince(started))) }
        } }
        s.onShieldEvent = { [weak self] e, host in Task { @MainActor in
            guard let self else { return }
            self.record(e)
            var ps = self.pageShield[id] ?? PageShield(); ps.counts[e, default: 0] += 1
            if e == .httpsUpgrade { ps.upgraded = true }
            self.pageShield[id] = ps
        } }
        s.onSecurityBlock = { [weak self] b in Task { @MainActor in self?.securityBlocks[id] = b } }
        s.onPageCommitted = { [weak self] _ in Task { @MainActor in self?.pageShield[id] = PageShield(); self?.securityBlocks[id] = nil; if self?.chromeHiddenTab == id { self?.chromeHiddenTab = nil }; if self?.docsTypingTab == id { self?.docsTypingTab = nil }; self?.loadStarted[id] = Date() } }
        s.onScrollBars = { [weak self] hidden in Task { @MainActor in self?.setBarsHidden(id, hidden) } }
        s.onDocsTyping = { [weak self] typing in Task { @MainActor in
            guard let self else { return }
            if typing { if self.state.settings.docsFocusMode && id == self.state.activeTabId { self.docsTypingTab = id } }
            else if self.docsTypingTab == id { self.docsTypingTab = nil }
        } }
        s.canPreviewLinks = { [weak self] in self?.state.settings.linkPreviews == true && !t.isPrivate }
        s.onPreviewLink = { [weak self] url in Task { @MainActor in self?.linkPreview = LinkPreviewItem(url: url) } }
        s.onCopyLink = { [weak self] url in Task { @MainActor in self?.copyLink(url) } }
        s.onCredential = { [weak self] origin, user, pass in Task { @MainActor in self?.offerSave(origin, user, pass) } }
        s.interceptPDF = { [weak self] in self?.state.settings.openPdfInViewer ?? false }
        s.onPDF = { [weak self, weak s] url in Task { @MainActor in if let s { await self?.openPDF(url, session: s, isPrivate: t.isPrivate) } } }
        s.onPermission = { [weak self] info in Task { @MainActor in self?.handlePermission(id, info) } }
        downloads.attach(to: s, isPrivate: t.isPrivate)
        sessions[t.id] = s
        if !t.url.isEmpty { s.load(t.url) }
        if sessions.count > 6, let victim = sessions.keys.first(where: { $0 != state.activeTabId && $0 != state.splitTabId }) {
            Task { if let img = await sessions[victim]?.snapshot() { thumbs[victim] = img } }
            sessions[victim] = nil
        }
        return s
    }
    var activeSession: WebSession? { activeTab.map(session(for:)) }

    func captureThumbs() { for (id, s) in sessions { Task { if let i = await s.snapshot() { thumbs[id] = i } } } }

    private func update(_ id: String, _ f: (inout BrowserTab) -> Void) {
        if let i = state.tabs.firstIndex(where: { $0.id == id }) { f(&state.tabs[i]) }
    }

    // MARK: tabs
    /// Return the active tab to Hydrogen's start page without creating duplicate tabs.
    func goHome() {
        guard let tab = activeTab else {
            _ = newTab(openCommandBar: false)
            return
        }
        sessions[tab.id]?.goHome()
        update(tab.id) { $0.url = ""; $0.title = "New tab" }
        commandBarOpen = false
    }

    @discardableResult
    func newTab(url: String = "", spaceId: String? = nil, openCommandBar: Bool = true, isPrivate: Bool = false) -> String {
        let sid = spaceId ?? state.activeSpaceId
        let priv = PrivacyRules.newTabIsPrivate(state.settings.features, requested: isPrivate, spaceId: sid)   // Always Private Mode and Private Spaces
        let t = BrowserTab(id: UUID().uuidString, spaceId: sid, url: url, isPrivate: priv)
        state.tabs.append(t)
        if !priv { recapChange { RecapRecorder.tabOpened(&$0, tabCount: state.tabs.filter { !$0.isPrivate }.count, nowMs: nowMillis()) } }
        state.activeTabId = t.id; state.activeSpaceId = t.spaceId
        if url.isEmpty && openCommandBar { commandBarOpen = true }
        return t.id
    }

    func select(_ id: String) {
        guard let t = tab(id), t.isHidden != true else { return }
        state.activeTabId = id; state.activeSpaceId = t.spaceId
        update(id) { $0.lastActive = nowMillis() }
    }

    func toggleHidden(_ id: String) {
        guard let t = tab(id), !t.isPrivate else { return }
        let hide = t.isHidden != true
        if hide && state.activeTabId == id {
            if let next = state.tabs.first(where: { $0.spaceId == t.spaceId && !$0.isPrivate && $0.isHidden != true && $0.id != id }) {
                select(next.id)
            } else {
                _ = newTab(spaceId: t.spaceId, openCommandBar: false)
            }
        }
        update(id) { $0.isHidden = hide ? true : nil }
    }

    /// Addresses of closed normal tabs, newest last. Private tabs are never kept.
    @Published var recentlyClosed: [String] = []

    func reopenClosedTab() {
        guard let url = recentlyClosed.popLast() else { return }
        _ = newTab(url: url, openCommandBar: false)
    }

    func close(_ id: String) {
        guard let t = tab(id) else { return }
        if !t.isPrivate && !t.url.isEmpty { recentlyClosed = Array((recentlyClosed + [t.url]).suffix(25)) }
        sessions[id] = nil; pageShield[id] = nil; thumbs[id] = nil; securityBlocks[id] = nil
        state.tabs.removeAll { $0.id == id }
        if state.activeTabId == id { state.activeTabId = state.tabs.filter { $0.spaceId == t.spaceId }.max { $0.lastActive < $1.lastActive }?.id }
        if state.splitTabId == id { state.splitTabId = nil }
        if t.isPrivate && !state.tabs.contains(where: { $0.isPrivate }) { privateStore = nil; privatePerms.removeAll() } // drops cookies, storage and cache
    }

    func togglePin(_ id: String) { update(id) { $0.pinned.toggle(); if $0.pinned { $0.temporary = false; $0.groupId = nil } } }
    func toggleFavourite(_ id: String) { update(id) { $0.favourite.toggle(); $0.temporary = false } }
    func toggleTemporary(_ id: String) { update(id) { $0.temporary.toggle(); if $0.temporary { $0.pinned = false; $0.favourite = false } } }

    func moveBefore(_ id: String, _ beforeId: String) {
        guard id != beforeId, var me = tab(id), let target = tab(beforeId), me.spaceId == target.spaceId else { return }
        state.tabs.removeAll { $0.id == id }
        me.pinned = target.pinned; me.groupId = target.groupId
        if let i = state.tabs.firstIndex(where: { $0.id == beforeId }) { state.tabs.insert(me, at: i) }
    }

    func profilesDiffer(_ a: String, _ b: String) -> Bool {
        state.spaces.first(where: { $0.id == a })?.profileId != state.spaces.first(where: { $0.id == b })?.profileId
    }

    func move(tab id: String, toSpace spaceId: String) {
        sessions[id] = nil
        update(id) { $0.spaceId = spaceId; $0.groupId = nil }
        if state.activeTabId == id { state.activeSpaceId = spaceId }
    }

    // MARK: spaces, groups, profiles, rules
    func createSpace(name: String, colorArgb: Int64, emoji: String) {
        let sp = Space(id: UUID().uuidString, name: name.isEmpty ? "Space" : name, colorArgb: colorArgb, emoji: emoji, profileId: activeSpace.profileId)
        state.spaces.append(sp); state.activeSpaceId = sp.id; state.activeTabId = nil
    }
    func switchSpace(_ id: String) { state.activeSpaceId = id; state.activeTabId = state.tabs.filter { $0.spaceId == id && !$0.isPrivate }.max { $0.lastActive < $1.lastActive }?.id }
    func deleteSpace(_ id: String) {
        guard state.spaces.count > 1 else { banner = "You need at least one Space."; return }
        state.tabs.filter { $0.spaceId == id }.forEach { sessions[$0.id] = nil }
        state.tabs.removeAll { $0.spaceId == id }; state.groups.removeAll { $0.spaceId == id }; state.rules.removeAll { $0.spaceId == id }
        state.spaces.removeAll { $0.id == id }
        if state.activeSpaceId == id { state.activeSpaceId = state.spaces[0].id; state.activeTabId = nil }
    }
    func createGroup(name: String, with tabId: String) {
        let g = TabGroup(id: UUID().uuidString, spaceId: activeSpace.id, name: name.isEmpty ? "Group" : name, colorArgb: 0xFF0984E3)
        state.groups.append(g); update(tabId) { $0.groupId = g.id; $0.pinned = false }
    }
    // MARK: organize tabs by topic
    func organizeTabsByTopic() {
        let c = state.tabs.filter { $0.spaceId == state.activeSpaceId && !$0.isPrivate && ($0.isHidden ?? false) == false && $0.groupId == nil && $0.url.hasPrefix("http") }
        guard c.count >= 3 else { return }
        organizeProposals = TabTopics.byRules(c)
    }
    func applyTopics(_ proposals: [TopicProposal]) {
        let colours: [Int64] = [0xFF4285F4, 0xFF34A853, 0xFFFBBC05, 0xFFEA4335, 0xFF9C27B0, 0xFF00ACC1, 0xFFFF7043, 0xFF7CB342]
        for (i, p) in proposals.enumerated() where p.tabIds.count >= 2 {
            let g = TabGroup(id: UUID().uuidString, spaceId: state.activeSpaceId, name: p.name.isEmpty ? "Group" : p.name, colorArgb: colours[i % colours.count])
            state.groups.append(g)
            for id in p.tabIds { update(id) { $0.groupId = g.id } }
        }
        organizeProposals = nil
    }

    func toggleGroup(_ id: String) { if let i = state.groups.firstIndex(where: { $0.id == id }) { state.groups[i].collapsed.toggle() } }

    /// Profiles share one WKWebsiteDataStore on iOS 16 (separate stores need iOS 17).
    func createProfile(name: String) {
        let p = Profile(id: UUID().uuidString, name: name.isEmpty ? "Profile" : name, dataStoreId: UUID().uuidString)
        state.profiles.append(p)
    }
    func deleteProfile(_ id: String) async {
        guard id != "default", !state.spaces.contains(where: { $0.profileId == id }) else { banner = "Move or delete the Spaces that use this Profile first."; return }
        state.profiles.removeAll { $0.id == id }
        state.bookmarks.removeAll { $0.profileId == id }; state.history.removeAll { $0.profileId == id }; state.notes.removeAll { $0.profileId == id }
    }
    func addRule(pattern: String, spaceId: String, exception: Bool) {
        guard !pattern.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        state.rules.append(AtcRule(id: UUID().uuidString, pattern: pattern, spaceId: spaceId, exception: exception))
    }

    // MARK: navigation + Air Traffic Control
    func navigate(_ input: String, inNewTab: Bool = false) {
        let feat = state.settings.features
        let shortcut = SiteSearch.resolve(input, feat.siteSearchShortcuts)
        var url = shortcut ?? (state.settings.searchToPage ? KnownSites.destination(input) : nil) ?? UrlResolver.resolve(input, engine: state.settings.searchEngine)
        if activeTab?.isPrivate != true && !feat.disableHistory {
            if shortcut != nil {
                let kw = input.trimmingCharacters(in: .whitespaces).lowercased()
                let name = feat.siteSearchShortcuts.first(where: { kw.hasPrefix($0.keyword + " ") })?.name ?? "site search"
                recapChange { RecapRecorder.search(&$0, engine: name, nowMs: nowMillis()) }
            } else if isSearchInput(input) && KnownSites.destination(input) == nil {
                recapChange { RecapRecorder.search(&$0, engine: state.settings.searchEngine, nowMs: nowMillis()) }
            }
        }
        if state.settings.blockAiOverviews, let u = URL(string: url), let plain = WebSession.googleWithoutAiOverview(u) { url = plain.absoluteString }
        guard !url.isEmpty else { return }
        if activeTab?.url.isEmpty == true, let id = activeTab?.id { coverTabId = id } // Home -> page: show the loading screen
        if inNewTab || activeTab == nil || activeTab?.url.isEmpty == true { openLink(url, reuse: activeTab.flatMap { $0.url.isEmpty ? $0.id : nil }) }
        else if let t = activeTab { update(t.id) { $0.url = url; $0.title = "" }; sessions[t.id]?.load(url) }
    }

    func openLink(_ url: String, reuse: String? = nil) {
        let priv = activeTab?.isPrivate == true
        if !priv, case let .route(_, space, needsConsent) = AirTrafficControl.decide(url: url, rules: state.rules, spaces: state.spaces, currentSpaceId: state.activeSpaceId), space.id != state.activeSpaceId {
            if needsConsent { routePrompt = RoutePromptInfo(url: url, target: space, current: activeSpace); return } // never switch Profile silently
            place(url, space: space.id, reuse: reuse, isPrivate: false); return
        }
        place(url, space: state.activeSpaceId, reuse: reuse, isPrivate: priv)
    }

    private func place(_ url: String, space: String, reuse: String?, isPrivate: Bool) {
        if let r = reuse, let t = tab(r), t.spaceId == space { update(r) { $0.url = url }; sessions[r]?.load(url); select(r) }
        else { newTab(url: url, spaceId: space, openCommandBar: false, isPrivate: isPrivate) }
    }

    func resolveRoute(_ choice: String) {
        guard let p = routePrompt else { return }
        routePrompt = nil
        if choice == "target" { place(p.url, space: p.target.id, reuse: nil, isPrivate: false) }
        else if choice == "here" { place(p.url, space: p.current.id, reuse: nil, isPrivate: false) }
    }

    // MARK: security interstitials
    func blockProceed(_ id: String) { let b = securityBlocks[id]; securityBlocks[id] = nil; b?.proceed?() }
    func blockBack(_ id: String) {
        securityBlocks[id] = nil
        if let s = sessions[id], s.canGoBack { s.goBack() } else { update(id) { $0.url = ""; $0.title = "" } }
    }

    // MARK: shield settings
    func updateShield(_ f: (inout ShieldSettings) -> Void) { var s = state.settings.shield; f(&s); state.settings.shield = s; Task { await rebuildRules() } }
    func siteShieldOn(_ host: String?) -> Bool { host == nil || !state.settings.shield.siteOff.contains(host!.lowercased()) }
    func toggleSiteShield(_ host: String) {
        let h = host.lowercased()
        updateShield { if let i = $0.siteOff.firstIndex(of: h) { $0.siteOff.remove(at: i) } else { $0.siteOff.append(h) } }
        activeSession?.reload()
    }

    // MARK: website permission centre
    private func isActive(_ p: SitePermission) -> Bool { p.expiresAt == 0 || p.expiresAt > nowMillis() }
    private func logPerm(_ pid: String, _ origin: String, _ kind: String, _ decision: String, _ source: String) {
        state.permissionLog.insert(PermissionLogEntry(time: nowMillis(), profileId: pid, origin: origin, kind: kind, decision: decision, source: source), at: 0)
        if state.permissionLog.count > 500 { state.permissionLog.removeLast(state.permissionLog.count - 500) }
    }

    func defaultMode(_ kind: String) -> String { state.settings.permissionDefaults[kind] ?? PermissionKinds.of(kind)?.defaultMode ?? "ask" }

    private func handlePermission(_ tabId: String, _ info: PermissionPromptInfo) {
        guard let t = tab(tabId) else { info.decide(false); return }
        let priv = t.isPrivate
        let pid = state.spaces.first { $0.id == t.spaceId }?.profileId ?? "default"
        let origin = info.origin
        func saved(_ k: String) -> String? {
            priv ? privatePerms["\(origin)|\(k)"] : state.permissions.first { $0.profileId == pid && $0.origin == origin && $0.kind == k && isActive($0) }?.mode
        }
        let modes = info.kinds.map { saved($0) ?? defaultMode($0) }
        if modes.contains("block") { if !priv { info.kinds.forEach { logPerm(pid, origin, $0, "blocked", saved($0) != nil ? "saved rule" : "default") } }; info.decide(false); return }
        let grant = { [self] in
            if !priv { info.kinds.forEach { logPerm(pid, origin, $0, "allowed", saved($0) != nil ? "saved rule" : "prompt") } }
            info.decide(true)
        }
        if modes.allSatisfy({ $0 == "allow" }) { grant(); return }
        func put(_ mode: String, _ expires: Int64) {
            if priv { info.kinds.forEach { privatePerms["\(origin)|\($0)"] = mode }; return }
            state.permissions.removeAll { $0.profileId == pid && $0.origin == origin && info.kinds.contains($0.kind) }
            state.permissions += info.kinds.map { SitePermission(profileId: pid, origin: origin, kind: $0, mode: mode, expiresAt: expires, lastUsed: mode == "allow" ? nowMillis() : 0) }
        }
        permissionPrompt = PermissionPrompt(origin: origin, kinds: info.kinds, isPrivate: priv) { [self] mode in
            permissionPrompt = nil
            switch mode {
            case "block": if !priv { info.kinds.forEach { logPerm(pid, origin, $0, "blocked", "prompt") } }; info.decide(false)
            case "block_always": put("block", 0); if !priv { info.kinds.forEach { logPerm(pid, origin, $0, "blocked", "prompt") } }; info.decide(false)
            case "once": grant()
            case "day": put("allow", nowMillis() + Int64(state.settings.permissionExpiryHours) * 3_600_000); grant()
            default: put("allow", 0); grant()
            }
        }
    }

    func setSitePermission(_ pid: String, _ origin: String, _ kind: String, _ mode: String) {
        state.permissions.removeAll { $0.profileId == pid && $0.origin == origin && $0.kind == kind }
        if mode != "ask" { state.permissions.append(SitePermission(profileId: pid, origin: origin, kind: kind, mode: mode, lastUsed: mode == "allow" ? nowMillis() : 0)) }
        logPerm(pid, origin, kind, mode == "ask" ? "reset" : (mode == "allow" ? "allowed" : "blocked"), "saved rule")
        refreshShield()
    }
    func resetSite(_ pid: String, _ origin: String) { state.permissions.removeAll { $0.profileId == pid && $0.origin == origin }; logPerm(pid, origin, "all", "reset", "saved rule"); refreshShield() }
    func resetAllPermissions() { state.permissions.removeAll(); privatePerms.removeAll(); refreshShield(); banner = "All site permissions reset." }

    private func maintainPermissions() {
        let n = nowMillis(), cutoff = n - Int64(state.settings.inactivityRevokeDays) * 86_400_000
        let expired = state.permissions.filter { $0.expiresAt > 0 && $0.expiresAt <= n }
        let inactive = state.permissions.filter { $0.mode == "allow" && $0.expiresAt == 0 && ["camera", "microphone"].contains($0.kind) && $0.lastUsed > 0 && $0.lastUsed < cutoff }
        guard !expired.isEmpty || !inactive.isEmpty else { return }
        state.permissions.removeAll { p in expired.contains(p) || inactive.contains(p) }
        expired.forEach { logPerm($0.profileId, $0.origin, $0.kind, "expired", "maintenance") }
        inactive.forEach { logPerm($0.profileId, $0.origin, $0.kind, "revoked-inactive", "maintenance") }
    }

    // MARK: private browsing (non-persistent store + biometric lock)
    func lockPrivate() { if state.tabs.contains(where: { $0.isPrivate }) { privateLocked = true } }
    func unlockPrivate() async {
        if await Vault.authenticate(reason: "Unlock your private tabs") || !Vault.isAvailable { privateLocked = false } else { banner = "Private tabs stay locked." }
    }
    func clearAllPrivate() {
        state.tabs.filter { $0.isPrivate }.map { $0.id }.forEach(close)
        privateStore = nil; privatePerms.removeAll(); downloads.clearPrivate(); privateLocked = false
        banner = "All private sessions cleared."
    }
    func appBackgrounded() { if state.settings.privateAutoLock { lockPrivate() }; lockVault() }

    // MARK: history, bookmarks, notes, reader, offline
    private func addHistory(_ t: BrowserTab, _ url: String, _ title: String) {
        guard PrivacyRules.mayRecordHistory(state.settings.features, tabIsPrivate: t.isPrivate, host: AirTrafficControl.host(of: url) ?? "") else { return }
        let pid = state.spaces.first { $0.id == t.spaceId }?.profileId ?? "default"
        if let last = state.history.first(where: { $0.profileId == pid }), last.url == url, nowMillis() - last.time < 30_000 { return }
        state.history.insert(HistoryEntry(id: UUID().uuidString, profileId: pid, url: url, title: title, time: nowMillis()), at: 0)
        if state.history.count > 5000 { state.history.removeLast(state.history.count - 5000) }
    }
    /// Adds what was found in another browser's export. Stays on the device; duplicates in this Profile are skipped.
    func importFromBrowser(_ r: BrowserImportResult, bookmarks: Bool, history: Bool, passwords: Bool) {
        let pid = activeSpace.profileId
        // the same address + folder is the same bookmark (http/https, www and a trailing slash are ignored), matching the preview
        var haveBm = Set(state.bookmarks.filter { $0.profileId == pid }.map(ImportTools.key))
        let newBm = (bookmarks && PrivacyRules.mayAddBookmark(state.settings.features, tabIsPrivate: false)) ? r.bookmarks.filter { haveBm.insert(ImportTools.key($0)).inserted } : []
        var haveHist = Set(state.history.filter { $0.profileId == pid }.map { "\($0.url)|\($0.time / 60_000)" })
        let newHist = history ? r.history.filter { haveHist.insert("\($0.url)|\($0.time / 60_000)").inserted } : []
        state.bookmarks += newBm
        if !newHist.isEmpty { state.history = Array((state.history + newHist).sorted { $0.time > $1.time }.prefix(5000)) }
        var pw = 0
        if passwords {
            let have = Set(Vault.all().map { $0.origin + "|" + $0.username })
            for c in r.passwords where !have.contains(c.origin + "|" + c.username) { saveCredential(c); pw += 1 }
        }
        banner = "Imported \(newBm.count) bookmarks, \(newHist.count) history entries and \(pw) passwords."
    }
    func clearHistory(since: Int64?) { let pid = activeSpace.profileId; state.history.removeAll { $0.profileId == pid && (since == nil || $0.time >= since!) } }

    func toggleBookmark() {
        guard let t = activeTab, !t.url.isEmpty else { return }
        let pid = activeSpace.profileId
        if let i = state.bookmarks.firstIndex(where: { $0.profileId == pid && $0.url == t.url }) { state.bookmarks.remove(at: i) }
        else if !PrivacyRules.mayAddBookmark(state.settings.features, tabIsPrivate: t.isPrivate) { banner = t.isPrivate ? "Private tabs can't be bookmarked." : "Bookmarks are turned off in Settings." }
        else {
            state.bookmarks.append(Bookmark(id: UUID().uuidString, profileId: pid, url: t.url, title: t.displayTitle))
            recapChange { RecapRecorder.bookmark(&$0, nowMs: nowMillis()) }
        }
    }

    private func maybeAutoReader(_ tabId: String, _ url: String) {
        guard state.settings.features.autoReader, tabId == state.activeTabId, autoReaderShown[tabId] != url else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(700)) // give the page a moment to fill in its text
            guard canAutoOpen(tabId), let s = sessions[tabId], let a = Reader.parse(await s.evaluateString(Reader.extractJS)) else { return }
            // The person may have moved on while the text was being read.
            guard a.baseUrl.prefix(while: { $0 != "#" }) == url.prefix(while: { $0 != "#" }), Reader.worthAutoOpening(url, a), canAutoOpen(tabId) else { return }
            autoReaderShown[tabId] = url
            reader = a
        }
    }

    private func canAutoOpen(_ tabId: String) -> Bool {
        state.settings.features.autoReader && tabId == state.activeTabId && reader == nil && settingsSection == nil
            && !tabSwitcherOpen && !commandBarOpen && !siteInfoOpen
    }

    func openReader() {
        guard let s = activeSession else { return }
        Task { if let a = Reader.parse(await s.evaluateString(Reader.extractJS)) { reader = a } else { banner = "No article found on this page." } }
    }

    func saveOffline() {
        guard let s = activeSession, let t = activeTab else { return }
        Task {
            guard let a = Reader.parse(await s.evaluateString(Reader.extractJS)), let d = try? JSONEncoder().encode(a) else { banner = "No article found on this page."; return }
            let id = UUID().uuidString
            try? d.write(to: Self.offlineDir.appendingPathComponent("\(id).json"))
            state.articles.insert(SavedArticle(id: id, profileId: activeSpace.profileId, title: a.title, url: t.url, savedAt: nowMillis(), wordCount: a.wordCount), at: 0)
            banner = "Saved for offline reading."
        }
    }
    func openSaved(_ id: String) { if let d = try? Data(contentsOf: Self.offlineDir.appendingPathComponent("\(id).json")), let a = try? JSONDecoder().decode(ReaderArticle.self, from: d) { reader = a } }
    func deleteSaved(_ id: String) { try? FileManager.default.removeItem(at: Self.offlineDir.appendingPathComponent("\(id).json")); state.articles.removeAll { $0.id == id } }

    func addNote(_ title: String) -> String { let n = Note(id: UUID().uuidString, profileId: activeSpace.profileId, title: title.isEmpty ? "Untitled" : title, updated: nowMillis()); state.notes.insert(n, at: 0); return n.id }
    func clipToNote(_ noteId: String?) {
        guard let t = activeTab, let s = activeSession else { return }
        Task {
            let sel = String((await s.evaluateString("window.getSelection?window.getSelection().toString():''")).prefix(2000))
            let id = noteId ?? addNote("Research board")
            if let i = state.notes.firstIndex(where: { $0.id == id }) { state.notes[i].clips.append(Clip(url: t.url, title: t.displayTitle, text: sel, time: nowMillis())); state.notes[i].updated = nowMillis() }
            banner = "Clipped to note."
        }
    }

    // MARK: password manager (Keychain; app-level Face ID / Touch ID / passcode gate)
    func lockVault() { credentials = nil; vaultTimer?.cancel() }
    private func touchVault() { vaultTimer?.cancel(); vaultTimer = Task { try? await Task.sleep(nanoseconds: 120_000_000_000); if !Task.isCancelled { credentials = nil } } }

    func unlockVault() async {
        guard await Vault.authenticate(reason: "Unlock saved passwords") else { banner = "Not unlocked."; return }
        credentials = Vault.all(); touchVault()
    }
    func saveCredential(_ c: Credential) { Vault.save(c); credentials = Vault.all(); touchVault() }
    func deleteCredential(_ id: String) { Vault.delete(id); credentials = Vault.all() }
    func wipeVault() { Vault.wipe(); credentials = nil; breachResult = nil }

    private func offerSave(_ origin: String, _ user: String, _ pass: String) {
        let host = URL(string: origin)?.host ?? ""
        guard state.settings.passwordManager, !pass.isEmpty, !state.settings.neverSavePasswords.contains(host), !Vault.hasCredential(for: origin) else { return }
        savePrompt = SavePromptInfo(origin: origin, username: user, password: pass)
    }
    func acceptSave(neverForSite: Bool) {
        guard let p = savePrompt else { return }
        savePrompt = nil
        if neverForSite { if let h = URL(string: p.origin)?.host { state.settings.neverSavePasswords.append(h) }; return }
        Task { if await Vault.authenticate(reason: "Save this password") || !Vault.isAvailable { Vault.save(Credential(id: UUID().uuidString, origin: p.origin, username: p.username, password: p.password)); banner = "Saved." } }
    }

    func canFill(_ t: BrowserTab?) -> Bool {
        guard let t, !t.isPrivate, state.settings.passwordManager, !privateLocked, let u = URL(string: t.url), let h = u.host else { return false }
        return Vault.hasCredential(for: "\(u.scheme ?? "https")://\(h)")
    }

    /// Fills only an HTTPS page whose origin exactly matches the saved login, after authentication.
    func fillCurrentPage() {
        guard let t = activeTab, let u = URL(string: t.url), u.scheme == "https", let h = u.host, let s = activeSession else { banner = "Passwords are only filled on secure (HTTPS) pages."; return }
        let origin = "https://\(h)" + (u.port.map { ":\($0)" } ?? "")
        Task {
            guard await Vault.authenticate(reason: "Fill your saved login") else { return }
            guard let c = Vault.all().first(where: { $0.origin == origin }) else { banner = "No saved login for this site."; return }
            banner = await s.fillCredential(user: c.username, pass: c.password) ? "Filled." : "No login form found on this page."
        }
    }

    /// Breach check with k-anonymity: only the first 5 hex characters of each password's SHA-1 are sent (Have I Been Pwned range API).
    func checkBreaches() {
        guard let list = credentials else { banner = "Unlock the vault first."; return }
        Task {
            var hits = 0
            for c in list {
                let h = Insecure.SHA1.hash(data: Data(c.password.utf8)).map { String(format: "%02X", $0) }.joined()
                guard let url = URL(string: "https://api.pwnedpasswords.com/range/\(h.prefix(5))") else { continue }
                var r = URLRequest(url: url); r.setValue("true", forHTTPHeaderField: "Add-Padding"); r.timeoutInterval = 8
                if let (d, _) = try? await URLSession.shared.data(for: r), let text = String(data: d, encoding: .utf8),
                   text.split(whereSeparator: \.isNewline).contains(where: { $0.uppercased().hasPrefix(h.dropFirst(5)) && (Int($0.split(separator: ":").last ?? "0") ?? 0) > 0 }) { hits += 1 }
            }
            breachResult = "\(hits) of \(list.count) saved passwords appear in known data breaches."
        }
    }


    // MARK: Gemini (nothing leaves the device until the user confirms; never for private tabs)
    func requestSend(prompt: String, page: Bool, selection: Bool) {
        guard !prompt.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        if activeTab?.isPrivate == true && (page || selection) { geminiError = "Page content from private tabs is never sent to Gemini."; return }
        Task {
            var items: [(label: String, text: String)] = []
            if let t = activeTab, let s = sessions[t.id] {
                if page {
                    let txt = String((await s.evaluateString("document.body ? document.body.innerText : ''")).prefix(30_000))
                    if !txt.isEmpty { items.append(("Page: \(t.displayTitle)", "Title: \(t.displayTitle)\nURL: \(t.url)\n\n\(txt)")) }
                }
                if selection {
                    let txt = await s.evaluateString("window.getSelection ? window.getSelection().toString() : ''")
                    if !txt.isEmpty { items.append(("Selected text", txt)) }
                }
            }
            if (page || selection) && items.isEmpty { geminiError = selection && !page ? "Select some text on the page first." : "No readable text found. Wait for the page to load."; return }
            if items.isEmpty || sessionConsent { send(prompt, items) } else { pendingSend = PendingSend(prompt: prompt, items: items) }
        }
    }

    func confirmSend(remember: Bool) { guard let p = pendingSend else { return }; pendingSend = nil; if remember { sessionConsent = true }; send(p.prompt, p.items) }
    func stopGeneration() { geminiTask?.cancel() }
    func newConversation() { stopGeneration(); messages = []; geminiError = nil }

    private func send(_ prompt: String, _ items: [(label: String, text: String)]) {
        guard !generating else { return }
        let label = items.isEmpty ? nil : items.map { $0.label }.joined(separator: " · ")
        let history = messages
        messages.append(ChatMessage(role: "user", text: prompt, attachmentLabel: label))
        var composed = ""
        for i in items { composed += "[Attached by the user — \(i.label)]\n\(i.text)\n\n---\n" }
        composed += prompt
        generating = true; geminiError = nil; streaming = ""
        let model = GeminiClient.builtInModel
        geminiTask = Task {
            do {
                do { for try await chunk in gemini.stream(model: model, system: GeminiClient.systemPrompt, messages: history + [ChatMessage(role: "user", text: composed)]) { streaming += chunk } }
            } catch { geminiError = error.localizedDescription }
            if !streaming.isEmpty { messages.append(ChatMessage(role: "model", text: streaming)) }
            streaming = ""; generating = false
        }
    }

    // MARK: sync (file-based, same format and encryption as Android)
    func exportSync(_ scope: SyncScope, passphrase: String) -> String? {
        guard let json = try? Sync.toJSON(Sync.export(state, scope)) else { return nil }
        return passphrase.isEmpty ? json : try? Sync.encrypt(json, passphrase)
    }
    func importSync(_ text: String, passphrase: String) -> String {
        do {
            let json = Sync.isEncrypted(text) ? try Sync.decrypt(text, passphrase) : text
            let p = try Sync.fromJSON(json)
            state = Sync.merge(state, p)
            return "Merged: \(p.bookmarks.count) bookmarks, \(p.spaces.count) Spaces, \(p.rules.count) rules."
        } catch { return "Couldn't read that file (wrong passphrase or not a TheBrowser sync file)." }
    }
}