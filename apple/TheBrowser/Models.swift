import Foundation
import SwiftUI

// Field names and types deliberately match the Android :core model, so the sync file
// (see Sync.swift) is readable on both platforms. Android encodes every field; Swift ignores extras.

func nowMillis() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

struct Profile: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    /// WKWebsiteDataStore(forIdentifier:) UUID. nil = the default store.
    var dataStoreId: String? = nil
}

struct Space: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var colorArgb: Int64
    var emoji: String
    var profileId: String
}

struct TabGroup: Codable, Identifiable, Hashable {
    var id: String
    var spaceId: String
    var name: String
    var colorArgb: Int64
    var collapsed: Bool = false
}

struct BrowserTab: Codable, Identifiable, Hashable {
    var id: String
    var spaceId: String
    var url: String
    var title: String = ""
    var pinned: Bool = false
    var favourite: Bool = false
    var temporary: Bool = false
    /// Hidden tabs remain open but are removed from the normal tab list.
    var isHidden: Bool? = nil
    var groupId: String? = nil
    var lastActive: Int64 = nowMillis()
    /// Private tabs use a non-persistent data store and are never written to disk.
    var isPrivate: Bool = false

    var displayTitle: String {
        if !title.isEmpty { return title }
        if let h = AirTrafficControl.host(of: url) { return h }
        return url.isEmpty ? "New Tab" : url
    }
}

struct AtcRule: Codable, Identifiable, Hashable {
    var id: String
    var pattern: String
    var spaceId: String
    var enabled: Bool = true
    var exception: Bool = false
}

struct Bookmark: Codable, Identifiable, Hashable {
    var id: String; var profileId: String; var url: String; var title: String; var folder: String = ""
}

struct HistoryEntry: Codable, Identifiable, Hashable {
    var id: String; var profileId: String; var url: String; var title: String; var time: Int64
}

struct Clip: Codable, Hashable { var url: String; var title: String; var text: String = ""; var time: Int64 = 0 }

struct Note: Codable, Identifiable, Hashable {
    var id: String; var profileId: String; var title: String; var body: String = ""
    var clips: [Clip] = []; var updated: Int64 = 0
}

struct SavedArticle: Codable, Identifiable, Hashable {
    var id: String; var profileId: String; var title: String; var url: String; var savedAt: Int64; var wordCount: Int
}

/// mode: allow | block | ask. expiresAt > 0 means "temporarily allowed until then".
struct SitePermission: Codable, Hashable { var profileId: String; var origin: String; var kind: String; var mode: String; var expiresAt: Int64 = 0; var lastUsed: Int64 = 0 }

struct PermissionLogEntry: Codable, Hashable, Identifiable {
    var id = UUID().uuidString
    var time: Int64; var profileId: String; var origin: String; var kind: String; var decision: String; var source: String
}

struct PermissionKind: Identifiable {
    var id: String; var label: String; var reason: String
    var support: String        // prompted | policy | system | unsupported
    var defaultMode: String; var note = ""
}

enum PermissionKinds {
    static let all: [PermissionKind] = [
        PermissionKind(id: "camera", label: "Camera", reason: "lets the site see through your camera (video calls, photos).", support: "prompted", defaultMode: "ask"),
        PermissionKind(id: "microphone", label: "Microphone", reason: "lets the site hear you (calls, voice input).", support: "prompted", defaultMode: "ask"),
        PermissionKind(id: "location", label: "Location", reason: "lets the site know where you are.", support: "system", defaultMode: "ask", note: "WebKit asks through the system location prompt; the app can't store a per-site answer."),
        PermissionKind(id: "popups", label: "Pop-ups", reason: "lets the site open extra windows without you tapping a link.", support: "policy", defaultMode: "block"),
        PermissionKind(id: "javascript", label: "JavaScript", reason: "lets the site run code. Many sites break without it.", support: "policy", defaultMode: "allow", note: "Blocking applies to the next page load."),
        PermissionKind(id: "third_party_cookies", label: "Third-party cookies", reason: "lets other companies embedded in the page set cookies.", support: "system", defaultMode: "block", note: "Safari-style blocking is engine-managed; the shield rule applies to all sites."),
        PermissionKind(id: "notifications", label: "Notifications", reason: "would let the site send notifications.", support: "unsupported", defaultMode: "block", note: "Not available to third-party browsers in WKWebView."),
        PermissionKind(id: "clipboard", label: "Clipboard", reason: "would let the site read what you copied.", support: "unsupported", defaultMode: "block", note: "Engine-managed (paste needs your tap)."),
        PermissionKind(id: "auto_downloads", label: "Automatic downloads", reason: "would let the site start several downloads.", support: "unsupported", defaultMode: "ask", note: "Every download is shown to you and risky ones are warned."),
        PermissionKind(id: "background_sync", label: "Background sync", reason: "would let the site work in the background.", support: "unsupported", defaultMode: "block", note: "Not available in WKWebView."),
        PermissionKind(id: "motion", label: "Motion sensors", reason: "would let the site read device motion.", support: "system", defaultMode: "ask", note: "iOS asks through its own permission prompt."),
        PermissionKind(id: "usb", label: "USB", reason: "WebUSB.", support: "unsupported", defaultMode: "block", note: "Not available in WebKit."),
        PermissionKind(id: "bluetooth", label: "Bluetooth", reason: "Web Bluetooth.", support: "unsupported", defaultMode: "block", note: "Not available in WebKit."),
        PermissionKind(id: "serial", label: "Serial devices", reason: "Web Serial.", support: "unsupported", defaultMode: "block", note: "Not available in WebKit."),
        PermissionKind(id: "midi", label: "MIDI", reason: "Web MIDI.", support: "unsupported", defaultMode: "block", note: "Not available in WebKit."),
        PermissionKind(id: "screen_capture", label: "Screen capture", reason: "would let the site record your screen.", support: "unsupported", defaultMode: "block", note: "Not available in WKWebView."),
    ]
    static func of(_ id: String) -> PermissionKind? { all.first { $0.id == id } }
}

struct InstalledExtension: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var version: String
    var enabled = false
    var granted = false
    var permissions: [String] = []
    var hostPatterns: [String] = []
    /// Match patterns the USER approved. Broad (all-sites) patterns are denied unless chosen.
    var allowedPatterns: [String] = []
    var findings: [String] = []
    var publisher = ""
    var homepage = ""
}

struct ChatMessage: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var role: String // "user" | "model"
    var text: String
    var attachmentLabel: String? = nil
}

/// Resilient decoding: a missing key falls back to its default, so older saved state still loads.
struct Settings: Codable, Hashable {
    var searchEngine = "google"
    var blockAiOverviews = false // Google search: results open in the plain Web view, without AI Overviews
    var googleDefaultApplied = false // one-time: moves an older install to Google as the default, like Hydrogen on Android
    // Latest Flash model per Google's Gemini API docs (checked 14 Nov 2026).
    var geminiModel = "gemini-3.7-flash"
    var translateTarget = "English"
    var sidebarCompact = false
    var trackingProtection = true
    var searchSuggestions = false
    var littleWindowForExternal = false
    var preferOnDeviceAI = false
    var readerFontPx = 18
    var readerTheme = "light"
    var readerLineHeight = 1.6
    var readerMarginPx = 16
    var shield = ShieldSettings()
    var netSpeed = NetSpeedSettings()
    var theme = ThemeSettings()
    var openPdfInViewer = true
    var privateAutoLock = true
    var passwordManager = true
    var neverSavePasswords: [String] = []
    var permissionDefaults: [String: String] = [:]
    var permissionExpiryHours = 24
    var inactivityRevokeDays = 90
    var searchToPage = true   // a well-known site name (e.g. "youtube") opens that site directly
    var funFacts = true       // "Did you know?" on the loading screen
    var progressBarColor = "default"   // page-loading bar: default (system accent) | #RRGGBB
    var searchBarPosition = "top"      // top | bottom
    var progressStyle = "bar"          // bar | circle (wavy circle around the logo on the loading screen)
    var fillUsesAppIcon = false        // Fill logo style: fill the chosen app icon instead of the Hydrogen mark
    var defaultZoom = 100              // percent text size on every website
    var compactBarButtons: [String] = ["back", "forward"]   // buttons kept in the toolbar when the search bar is compact: home, back, forward, tabs, bookmark
    var immersiveScroll = false        // hide the bars while scrolling down a page; they return on scrolling up
    var linkPreviews = true            // long-press a link to preview it in a small window
    var tabHoverPreview = true         // a picture of the page when the pointer rests on a tab
    var docsFocusMode = false          // Google Docs: hide the toolbars once you start typing
    var showRecents = true             // recent pages on Home
    var recentPagesCount = 5           // 1...10
    var toolbarLeft = ToolbarButtons.defaultLeft
    var toolbarRight = ToolbarButtons.defaultRight
    var features = FeatureSettings()   // tabs, privacy, search shortcuts, site appearance, reader, recaps, home menu, icons
    var searchBarStyle = "standard"    // standard | compact (slim, no colour) | compact_color (slim, takes the page's colour)

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        let def = Settings()
        searchEngine = try c.decodeIfPresent(String.self, forKey: .searchEngine) ?? def.searchEngine
        googleDefaultApplied = try c.decodeIfPresent(Bool.self, forKey: .googleDefaultApplied) ?? false
        blockAiOverviews = try c.decodeIfPresent(Bool.self, forKey: .blockAiOverviews) ?? false
        geminiModel = try c.decodeIfPresent(String.self, forKey: .geminiModel) ?? def.geminiModel
        translateTarget = try c.decodeIfPresent(String.self, forKey: .translateTarget) ?? def.translateTarget
        sidebarCompact = try c.decodeIfPresent(Bool.self, forKey: .sidebarCompact) ?? def.sidebarCompact
        trackingProtection = try c.decodeIfPresent(Bool.self, forKey: .trackingProtection) ?? def.trackingProtection
        searchSuggestions = try c.decodeIfPresent(Bool.self, forKey: .searchSuggestions) ?? def.searchSuggestions
        littleWindowForExternal = try c.decodeIfPresent(Bool.self, forKey: .littleWindowForExternal) ?? def.littleWindowForExternal
        preferOnDeviceAI = try c.decodeIfPresent(Bool.self, forKey: .preferOnDeviceAI) ?? def.preferOnDeviceAI
        readerFontPx = try c.decodeIfPresent(Int.self, forKey: .readerFontPx) ?? def.readerFontPx
        readerTheme = try c.decodeIfPresent(String.self, forKey: .readerTheme) ?? def.readerTheme
        readerLineHeight = try c.decodeIfPresent(Double.self, forKey: .readerLineHeight) ?? def.readerLineHeight
        readerMarginPx = try c.decodeIfPresent(Int.self, forKey: .readerMarginPx) ?? def.readerMarginPx
        shield = try c.decodeIfPresent(ShieldSettings.self, forKey: .shield) ?? def.shield
        netSpeed = try c.decodeIfPresent(NetSpeedSettings.self, forKey: .netSpeed) ?? def.netSpeed
        theme = try c.decodeIfPresent(ThemeSettings.self, forKey: .theme) ?? def.theme
        openPdfInViewer = try c.decodeIfPresent(Bool.self, forKey: .openPdfInViewer) ?? true
        privateAutoLock = try c.decodeIfPresent(Bool.self, forKey: .privateAutoLock) ?? def.privateAutoLock
        passwordManager = try c.decodeIfPresent(Bool.self, forKey: .passwordManager) ?? def.passwordManager
        neverSavePasswords = try c.decodeIfPresent([String].self, forKey: .neverSavePasswords) ?? []
        permissionDefaults = try c.decodeIfPresent([String: String].self, forKey: .permissionDefaults) ?? [:]
        permissionExpiryHours = try c.decodeIfPresent(Int.self, forKey: .permissionExpiryHours) ?? def.permissionExpiryHours
        inactivityRevokeDays = try c.decodeIfPresent(Int.self, forKey: .inactivityRevokeDays) ?? def.inactivityRevokeDays
        searchToPage = try c.decodeIfPresent(Bool.self, forKey: .searchToPage) ?? true
        funFacts = try c.decodeIfPresent(Bool.self, forKey: .funFacts) ?? true
        progressBarColor = try c.decodeIfPresent(String.self, forKey: .progressBarColor) ?? "default"
        searchBarPosition = try c.decodeIfPresent(String.self, forKey: .searchBarPosition) ?? "top"
        searchBarStyle = try c.decodeIfPresent(String.self, forKey: .searchBarStyle) ?? "standard"
        progressStyle = try c.decodeIfPresent(String.self, forKey: .progressStyle) ?? "bar"
        defaultZoom = try c.decodeIfPresent(Int.self, forKey: .defaultZoom) ?? 100
        fillUsesAppIcon = try c.decodeIfPresent(Bool.self, forKey: .fillUsesAppIcon) ?? false
        features = (try? c.decodeIfPresent(FeatureSettings.self, forKey: .features)) ?? FeatureSettings()
        immersiveScroll = try c.decodeIfPresent(Bool.self, forKey: .immersiveScroll) ?? false
        linkPreviews = try c.decodeIfPresent(Bool.self, forKey: .linkPreviews) ?? true
        tabHoverPreview = try c.decodeIfPresent(Bool.self, forKey: .tabHoverPreview) ?? true
        docsFocusMode = try c.decodeIfPresent(Bool.self, forKey: .docsFocusMode) ?? false
        showRecents = try c.decodeIfPresent(Bool.self, forKey: .showRecents) ?? true
        recentPagesCount = try c.decodeIfPresent(Int.self, forKey: .recentPagesCount) ?? 5
        toolbarLeft = try c.decodeIfPresent([String].self, forKey: .toolbarLeft) ?? ToolbarButtons.defaultLeft
        toolbarRight = try c.decodeIfPresent([String].self, forKey: .toolbarRight) ?? ToolbarButtons.defaultRight
        compactBarButtons = try c.decodeIfPresent([String].self, forKey: .compactBarButtons) ?? ["back", "forward"]
    }
    enum Keys: String, CodingKey {
        case searchEngine, googleDefaultApplied, blockAiOverviews, geminiModel, translateTarget, sidebarCompact, trackingProtection, searchSuggestions
        case littleWindowForExternal, preferOnDeviceAI, readerFontPx, readerTheme, readerLineHeight, readerMarginPx
        case shield, netSpeed, theme, openPdfInViewer, privateAutoLock, passwordManager, neverSavePasswords, permissionDefaults, permissionExpiryHours, inactivityRevokeDays, searchToPage, funFacts
        case progressBarColor, searchBarPosition, searchBarStyle, compactBarButtons, progressStyle, fillUsesAppIcon, defaultZoom, features
        case immersiveScroll, linkPreviews, showRecents, recentPagesCount, toolbarLeft, toolbarRight, tabHoverPreview, docsFocusMode
    }
}

struct BrowserState: Codable {
    var profiles = [Profile(id: "default", name: "Personal")]
    var spaces = [Space(id: "space-home", name: "Home", colorArgb: 0xFF6C5CE7, emoji: "🏠", profileId: "default")]
    var groups: [TabGroup] = []
    var tabs: [BrowserTab] = []
    var rules: [AtcRule] = []
    var bookmarks: [Bookmark] = []
    var history: [HistoryEntry] = []
    var notes: [Note] = []
    var articles: [SavedArticle] = []
    var permissions: [SitePermission] = []
    var permissionLog: [PermissionLogEntry] = []
    var extensions: [InstalledExtension] = []
    var activeSpaceId = "space-home"
    var activeTabId: String? = nil
    var splitTabId: String? = nil
    var settings = Settings()

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        let def = BrowserState()
        profiles = try c.decodeIfPresent([Profile].self, forKey: .profiles) ?? def.profiles
        spaces = try c.decodeIfPresent([Space].self, forKey: .spaces) ?? def.spaces
        groups = try c.decodeIfPresent([TabGroup].self, forKey: .groups) ?? []
        tabs = try c.decodeIfPresent([BrowserTab].self, forKey: .tabs) ?? []
        rules = try c.decodeIfPresent([AtcRule].self, forKey: .rules) ?? []
        bookmarks = try c.decodeIfPresent([Bookmark].self, forKey: .bookmarks) ?? []
        history = try c.decodeIfPresent([HistoryEntry].self, forKey: .history) ?? []
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        articles = try c.decodeIfPresent([SavedArticle].self, forKey: .articles) ?? []
        permissions = try c.decodeIfPresent([SitePermission].self, forKey: .permissions) ?? []
        permissionLog = try c.decodeIfPresent([PermissionLogEntry].self, forKey: .permissionLog) ?? []
        extensions = try c.decodeIfPresent([InstalledExtension].self, forKey: .extensions) ?? []
        activeSpaceId = try c.decodeIfPresent(String.self, forKey: .activeSpaceId) ?? def.activeSpaceId
        activeTabId = try c.decodeIfPresent(String.self, forKey: .activeTabId)
        splitTabId = try c.decodeIfPresent(String.self, forKey: .splitTabId)
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
    }
    enum Keys: String, CodingKey {
        case profiles, spaces, groups, tabs, rules, bookmarks, history, notes, articles, permissions, permissionLog, extensions
        case activeSpaceId, activeTabId, splitTabId, settings
    }
}

extension Color {
    init(argb: Int64) {
        let v = UInt64(bitPattern: argb)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension Color {
    /// "#RRGGBB" (what the loading-bar setting stores) → a colour, or nil for "default" or anything else.
    static func fromSetting(_ s: String) -> Color? {
        guard s.count == 7, s.hasPrefix("#"), let v = Int64(s.dropFirst(), radix: 16) else { return nil }
        return Color(argb: 0xFF000000 | v)
    }
}

/// Reads the colours websites report (theme-color meta tag, computed background): "#rgb", "#rrggbb", "rgb(…)", "rgba(…)".
enum CSSColor {
    static func parse(_ input: String) -> (r: Double, g: Double, b: Double)? {
        let s = input.trimmingCharacters(in: .whitespaces).lowercased()
        if s.isEmpty || s == "transparent" { return nil }
        if s.hasPrefix("#") {
            var h = String(s.dropFirst())
            if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
            if h.count == 8 { h = String(h.prefix(6)) }
            guard h.count == 6, let v = Int(h, radix: 16) else { return nil }
            return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
        }
        if s.hasPrefix("rgb"), let open = s.firstIndex(of: "("), let close = s.firstIndex(of: ")"), open < close {
            let parts = s[s.index(after: open)..<close].split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" }).map(String.init)
            guard parts.count >= 3 else { return nil }
            func ch(_ x: String) -> Double? { x.hasSuffix("%") ? Double(x.dropLast()).map { $0 * 2.55 } : Double(x) }
            guard let r = ch(parts[0]), let g = ch(parts[1]), let b = ch(parts[2]) else { return nil }
            if parts.count > 3, let a = Double(parts[3].replacingOccurrences(of: "%", with: "")), a <= 0.05 { return nil }
            return (min(max(r, 0), 255) / 255, min(max(g, 0), 255) / 255, min(max(b, 0), 255) / 255)
        }
        return nil
    }
    static func isLight(_ c: (r: Double, g: Double, b: Double)) -> Bool { (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.59 }
}

let spaceColors: [Int64] = [0xFF6C5CE7, 0xFF0984E3, 0xFF00B894, 0xFFFDCB6E, 0xFFE17055, 0xFFD63031, 0xFFE84393, 0xFF636E72]
let spaceEmojis = ["🏠", "💼", "🎓", "🛒", "🎮", "🔬", "✈️", "💡"]

// MARK: - Air Traffic Control (same semantics as Android)

enum AtcDecision: Equatable {
    case none
    case route(rule: AtcRule, space: Space, needsProfileConsent: Bool)
}

enum AirTrafficControl {
    static func host(of url: String) -> String? {
        guard let h = URL(string: url.trimmingCharacters(in: .whitespaces))?.host?.lowercased(), !h.isEmpty else { return nil }
        return h
    }

    private static func normalise(_ pattern: String) -> String {
        var p = pattern.trimmingCharacters(in: .whitespaces).lowercased()
        for prefix in ["https://", "http://"] where p.hasPrefix(prefix) { p.removeFirst(prefix.count) }
        return String(p.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false).first ?? "")
    }

    /// `example.com` matches apex + www; `*.example.com` subdomains only; `*` = any run of characters.
    static func matches(pattern: String, host: String) -> Bool {
        let p = normalise(pattern), h = host.lowercased()
        if p.isEmpty { return false }
        if !p.contains("*") { return h == p || h == "www.\(p)" }
        let escaped = p.components(separatedBy: "*").map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: ".*")
        return h.range(of: "^\(escaped)$", options: .regularExpression) != nil
    }

    static func decide(url: String, rules: [AtcRule], spaces: [Space], currentSpaceId: String) -> AtcDecision {
        guard let h = host(of: url) else { return .none }
        let active = rules.filter { $0.enabled }
        if active.contains(where: { $0.exception && matches(pattern: $0.pattern, host: h) }) { return .none }
        let current = spaces.first(where: { $0.id == currentSpaceId })
        for r in active where !r.exception && matches(pattern: r.pattern, host: h) {
            guard let target = spaces.first(where: { $0.id == r.spaceId }) else { continue }
            return .route(rule: r, space: target, needsProfileConsent: target.profileId != current?.profileId)
        }
        return .none
    }
}

// MARK: - URL resolution + search

enum SearchEngines {
    static let all: [(id: String, name: String, template: String, suggest: String?)] = [
        ("duckduckgo", "DuckDuckGo", "https://duckduckgo.com/?q=%@", "https://duckduckgo.com/ac/?type=list&q=%@"),
        ("google", "Google", "https://www.google.com/search?q=%@", "https://suggestqueries.google.com/complete/search?client=firefox&q=%@"),
        ("bing", "Bing", "https://www.bing.com/search?q=%@", nil),
        ("brave", "Brave", "https://search.brave.com/search?q=%@", nil),
    ]
    static func engine(_ id: String) -> (id: String, name: String, template: String, suggest: String?) { all.first(where: { $0.id == id }) ?? all[0] }
}

enum UrlResolver {
    static func resolve(_ input: String, engine: String) -> String {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return "" }
        let l = t.lowercased()
        if l.hasPrefix("http://") || l.hasPrefix("https://") || l.hasPrefix("about:") { return t }
        if !t.contains(" ") && (t.contains(".") || l.hasPrefix("localhost")) { return "https://\(t)" } // HTTPS-first
        let q = t.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? t
        return SearchEngines.engine(engine).template.replacingOccurrences(of: "%@", with: q)
    }

    /// Opt-in search suggestions; typing is sent to the chosen engine.
    static func suggestions(_ q: String, engine: String) async -> [String] {
        guard !q.isEmpty, let tpl = SearchEngines.engine(engine).suggest,
              let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: tpl.replacingOccurrences(of: "%@", with: enc)) else { return [] }
        var req = URLRequest(url: url); req.timeoutInterval = 3
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let root = try? JSONSerialization.jsonObject(with: data) as? [Any], root.count > 1,
              let list = root[1] as? [String] else { return [] }
        return Array(list.prefix(6))
    }
}

// MARK: - Tracking blocklist (same hosts as Android) → WKContentRuleList JSON

enum TrackerRules {
    static let hosts = [
        "doubleclick.net", "googlesyndication.com", "googleadservices.com", "google-analytics.com", "googletagmanager.com",
        "googletagservices.com", "facebook.net", "ads-twitter.com", "ads.linkedin.com", "bat.bing.com", "clarity.ms",
        "hotjar.com", "mixpanel.com", "segment.io", "segment.com", "amplitude.com", "fullstory.com", "mouseflow.com",
        "crazyegg.com", "optimizely.com", "scorecardresearch.com", "quantserve.com", "outbrain.com", "taboola.com",
        "criteo.com", "criteo.net", "adnxs.com", "rubiconproject.com", "pubmatic.com", "openx.net", "casalemedia.com",
        "moatads.com", "adsrvr.org", "demdex.net", "everesttech.net", "krxd.net", "bluekai.com", "chartbeat.com",
        "chartbeat.net", "app-measurement.com", "adjust.com", "appsflyer.com", "analytics.tiktok.com", "snap.licdn.com",
    ]

    static var json: String {
        let rules: [[String: Any]] = hosts.map { h in
            let escaped = h.replacingOccurrences(of: ".", with: "\\.")
            return ["trigger": ["url-filter": "^https?://([^/]+\\.)?\(escaped)[:/]", "load-type": ["third-party"]], "action": ["type": "block"]]
        }
        let data = (try? JSONSerialization.data(withJSONObject: rules)) ?? Data("[]".utf8)
        return String(data: data, encoding: .utf8) ?? "[]"
    }
}