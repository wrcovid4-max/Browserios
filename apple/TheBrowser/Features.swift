import Foundation
import SwiftUI

// iOS port of the Android `core/features` package. Field names match Android so settings and sync files line up.

extension KeyedDecodingContainer {
    /// Missing or mistyped keys fall back to the default, so older saved state always loads.
    func value<T: Decodable>(_ key: Key, _ fallback: T) -> T { ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback }
}

/// How *websites* look (not Hydrogen's own interface). Empty / 0 / 100 = leave the page alone.
struct SiteAppearance: Codable, Hashable {
    var fontFamily = ""
    var fontScalePercent = 100
    var minFontPx = 0
    var backgroundColor = ""
    var textColor = ""
    var darkPage = false
    var isDefault: Bool { self == SiteAppearance() }
    init() {}
    enum Keys: String, CodingKey { case fontFamily, fontScalePercent, minFontPx, backgroundColor, textColor, darkPage }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        fontFamily = c.value(.fontFamily, ""); fontScalePercent = c.value(.fontScalePercent, 100); minFontPx = c.value(.minFontPx, 0)
        backgroundColor = c.value(.backgroundColor, ""); textColor = c.value(.textColor, ""); darkPage = c.value(.darkPage, false)
    }
}

struct SiteSearchShortcut: Codable, Hashable, Identifiable {
    var keyword: String; var name: String; var urlTemplate: String
    var id: String { keyword }
}

struct FeatureSettings: Codable, Hashable {
    var tabSwitcherView = "grid"          // grid | list
    var tabSwitcherSort = "recent"        // recent | title | domain | opened
    var alwaysPrivate = false
    var disableHistory = false
    var disableBookmarks = false
    var excludeAdultFromHistory = true
    var privateSpaceIds: [String] = []
    var siteSearchShortcuts: [SiteSearchShortcut] = SiteSearch.defaults
    var doubleTapSpaceSiteSearch = true
    var globalAppearance = SiteAppearance()
    var siteAppearance: [String: SiteAppearance] = [:]
    var blockCookieBanners = false
    var readerFont = "default"            // default | serif | mono
    var readerJustify = false
    var autoReader = false                // open articles in Reader view by itself
    var playbackSpeed = 1.0
    var miniPlayer = true
    var appLinks = "ask"
    var syncBookmarks = true
    var syncSpaces = true
    var syncSettings = true
    var recapNotifyWeekly = false
    var recapNotifyAnnual = false
    var recapNotifyAchievements = false
    var autoExpandAddressBar = true
    var homeMenuIncluded: [String]? = nil
    var menuSettingsPage = ""             // the page the Home menu's Settings entry opens ("" = Settings)
    var iconNames: [String: String] = [:]
    var iconColours: [String: String] = [:]

    init() {}
    enum Keys: String, CodingKey {
        case tabSwitcherView, tabSwitcherSort, alwaysPrivate, disableHistory, disableBookmarks, excludeAdultFromHistory, privateSpaceIds
        case siteSearchShortcuts, doubleTapSpaceSiteSearch, globalAppearance, siteAppearance, blockCookieBanners, readerFont, readerJustify, autoReader
        case playbackSpeed, miniPlayer, appLinks, syncBookmarks, syncSpaces, syncSettings, recapNotifyWeekly, recapNotifyAnnual
        case recapNotifyAchievements, autoExpandAddressBar, homeMenuIncluded, menuSettingsPage, iconNames, iconColours
    }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        tabSwitcherView = c.value(.tabSwitcherView, "grid"); tabSwitcherSort = c.value(.tabSwitcherSort, "recent")
        alwaysPrivate = c.value(.alwaysPrivate, false); disableHistory = c.value(.disableHistory, false); disableBookmarks = c.value(.disableBookmarks, false)
        excludeAdultFromHistory = c.value(.excludeAdultFromHistory, true); privateSpaceIds = c.value(.privateSpaceIds, [])
        siteSearchShortcuts = c.value(.siteSearchShortcuts, SiteSearch.defaults); doubleTapSpaceSiteSearch = c.value(.doubleTapSpaceSiteSearch, true)
        globalAppearance = c.value(.globalAppearance, SiteAppearance()); siteAppearance = c.value(.siteAppearance, [:])
        blockCookieBanners = c.value(.blockCookieBanners, false); readerFont = c.value(.readerFont, "default"); readerJustify = c.value(.readerJustify, false)
        autoReader = c.value(.autoReader, false)
        playbackSpeed = c.value(.playbackSpeed, 1.0); miniPlayer = c.value(.miniPlayer, true); appLinks = c.value(.appLinks, "ask")
        syncBookmarks = c.value(.syncBookmarks, true); syncSpaces = c.value(.syncSpaces, true); syncSettings = c.value(.syncSettings, true)
        recapNotifyWeekly = c.value(.recapNotifyWeekly, false); recapNotifyAnnual = c.value(.recapNotifyAnnual, false)
        recapNotifyAchievements = c.value(.recapNotifyAchievements, false); autoExpandAddressBar = c.value(.autoExpandAddressBar, true)
        homeMenuIncluded = (try? c.decodeIfPresent([String].self, forKey: .homeMenuIncluded)) ?? nil
        menuSettingsPage = c.value(.menuSettingsPage, "")
        iconNames = c.value(.iconNames, [:]); iconColours = c.value(.iconColours, [:])
    }
}

// MARK: - Privacy

enum PrivacyRules {
    private static let adultWords: Set<String> = ["porn", "porno", "xxx", "sex", "sexy", "xvideos", "xnxx", "xhamster", "redtube", "youporn", "pornhub", "onlyfans", "erotic", "hentai", "nsfw", "camgirl", "livejasmin", "chaturbate", "stripchat", "brazzers", "rule34"]
    private static let adultDomains = ["pornhub.com", "xvideos.com", "xnxx.com", "xhamster.com", "redtube.com", "youporn.com", "onlyfans.com", "chaturbate.com", "stripchat.com", "livejasmin.com", "brazzers.com", "rule34.xxx", "e-hentai.org", "nhentai.net"]

    /// Whole-label words and well-known domains only, so innocent names ("essex.ac.uk") are never caught.
    static func isAdultHost(_ raw: String) -> Bool {
        var h = raw.lowercased()
        if h.hasPrefix("www.") { h.removeFirst(4) }
        while h.hasSuffix(".") { h.removeLast() }
        if h.isEmpty { return false }
        for tld in [".xxx", ".porn", ".sex", ".adult"] where h.hasSuffix(tld) { return true }
        if adultDomains.contains(where: { h == $0 || h.hasSuffix("." + $0) }) { return true }
        let labels = h.split(whereSeparator: { $0 == "." || $0 == "-" }).map(String.init)
        return labels.contains(where: { adultWords.contains($0) })
    }
    static func mayRecordHistory(_ f: FeatureSettings, tabIsPrivate: Bool, host: String) -> Bool {
        !tabIsPrivate && !f.disableHistory && !(f.excludeAdultFromHistory && isAdultHost(host))
    }
    static func mayAddBookmark(_ f: FeatureSettings, tabIsPrivate: Bool) -> Bool { !tabIsPrivate && !f.disableBookmarks }
    static func newTabIsPrivate(_ f: FeatureSettings, requested: Bool, spaceId: String) -> Bool { requested || f.alwaysPrivate || f.privateSpaceIds.contains(spaceId) }
    static func spaceIsSyncable(_ f: FeatureSettings, _ spaceId: String) -> Bool { !f.privateSpaceIds.contains(spaceId) }
}

// MARK: - Site search

enum SiteSearch {
    static let defaults: [SiteSearchShortcut] = [
        SiteSearchShortcut(keyword: "yt", name: "YouTube", urlTemplate: "https://www.youtube.com/results?search_query=%s"),
        SiteSearchShortcut(keyword: "w", name: "Wikipedia", urlTemplate: "https://en.wikipedia.org/w/index.php?search=%s"),
        SiteSearchShortcut(keyword: "gh", name: "GitHub", urlTemplate: "https://github.com/search?q=%s"),
        SiteSearchShortcut(keyword: "am", name: "Amazon", urlTemplate: "https://www.amazon.com/s?k=%s"),
        SiteSearchShortcut(keyword: "maps", name: "Google Maps", urlTemplate: "https://www.google.com/maps/search/%s"),
    ]
    static func valid(_ s: SiteSearchShortcut) -> Bool {
        let okKeyword = s.keyword.range(of: "^[a-z0-9]{1,12}$", options: .regularExpression) != nil
        return okKeyword && s.urlTemplate.contains("%s") && (s.urlTemplate.hasPrefix("https://") || s.urlTemplate.hasPrefix("http://")) && !s.name.trimmingCharacters(in: .whitespaces).isEmpty
    }
    static func add(_ list: [SiteSearchShortcut], _ s: SiteSearchShortcut) -> [SiteSearchShortcut] {
        var n = s; n.keyword = s.keyword.trimmingCharacters(in: .whitespaces).lowercased()
        guard valid(n) else { return list }
        return list.filter { $0.keyword != n.keyword } + [n]
    }
    /// "yt cats and dogs" → the search URL; nil when the first word is not a keyword or there is no query.
    static func resolve(_ input: String, _ list: [SiteSearchShortcut]) -> String? {
        let t = String(input.drop(while: { $0 == " " }))
        guard let space = t.firstIndex(of: " ") else { return nil }
        let word = t[t.startIndex..<space].lowercased()
        let rest = t[t.index(after: space)...].trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty, let s = list.first(where: { $0.keyword == word }) else { return nil }
        var allowed = CharacterSet.urlQueryAllowed; allowed.remove(charactersIn: "&+=#")
        let enc = rest.addingPercentEncoding(withAllowedCharacters: allowed) ?? rest
        return s.urlTemplate.replacingOccurrences(of: "%s", with: enc)
    }
    /// Two spaces after a known keyword arm it ("yt␣␣" → "yt ").
    static func armOnDoubleSpace(_ text: String, _ list: [SiteSearchShortcut]) -> (SiteSearchShortcut, String)? {
        guard text.hasSuffix("  ") else { return nil }
        let word = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !word.contains(" "), let s = list.first(where: { $0.keyword == word }) else { return nil }
        return (s, s.keyword + " ")
    }
}

// MARK: - Website appearance (CSS injected into pages)

enum SiteAppearanceCss {
    private static func isColour(_ s: String) -> Bool { s.range(of: "^#[0-9a-fA-F]{6}$", options: .regularExpression) != nil }
    private static func isFamily(_ s: String) -> Bool { s.range(of: "^[A-Za-z0-9 ,'\"_-]{1,80}$", options: .regularExpression) != nil }

    static func resolve(_ g: SiteAppearance, _ p: SiteAppearance?) -> SiteAppearance {
        guard let p else { return g }
        var r = SiteAppearance()
        r.fontFamily = p.fontFamily.isEmpty ? g.fontFamily : p.fontFamily
        r.fontScalePercent = p.fontScalePercent != 100 ? p.fontScalePercent : g.fontScalePercent
        r.minFontPx = p.minFontPx != 0 ? p.minFontPx : g.minFontPx
        r.backgroundColor = p.backgroundColor.isEmpty ? g.backgroundColor : p.backgroundColor
        r.textColor = p.textColor.isEmpty ? g.textColor : p.textColor
        r.darkPage = p.darkPage || g.darkPage
        return r
    }
    static func forHost(_ f: FeatureSettings, _ host: String) -> SiteAppearance {
        var h = host.lowercased(); if h.hasPrefix("www.") { h.removeFirst(4) }
        return resolve(f.globalAppearance, f.siteAppearance[h])
    }
    /// Empty string = inject nothing. Every value is validated, so a setting can never inject arbitrary CSS.
    static func css(_ a: SiteAppearance) -> String {
        if a.isDefault { return "" }
        var s = ""
        let fam = (!a.fontFamily.isEmpty && isFamily(a.fontFamily)) ? a.fontFamily : nil
        let scale = min(max(a.fontScalePercent, 50), 300)
        let bg = isColour(a.backgroundColor) ? a.backgroundColor : nil
        let fg = isColour(a.textColor) ? a.textColor : nil
        if let fam { s += "html body, html body *:not(i):not([class*=icon]):not([class*=fa-]):not(code):not(pre){font-family:\(fam),sans-serif !important}" }
        if scale != 100 { s += "html{-webkit-text-size-adjust:\(scale)% !important;text-size-adjust:\(scale)% !important}" }
        if a.minFontPx >= 8 && a.minFontPx <= 32 { s += "html body *{min-font-size:\(a.minFontPx)px}" }
        if let bg { s += "html,body{background-color:\(bg) !important}" }
        if let fg { s += "html body, html body p, html body li, html body span, html body h1, html body h2, html body h3, html body h4{color:\(fg) !important}" }
        if a.darkPage && bg == nil && fg == nil {
            s += "html{filter:invert(1) hue-rotate(180deg) !important;background:#fff}"
            s += "img,picture,video,canvas,svg image,iframe,[style*=background-image]{filter:invert(1) hue-rotate(180deg) !important}"   // media keeps its real colours
        } else if a.darkPage {
            if bg == nil { s += "html,body{background-color:#121212 !important}" }
            if fg == nil { s += "html body, html body p, html body li, html body span{color:#e6e6e6 !important}" }
        }
        return s
    }
    static func installJs(_ css: String) -> String {
        if css.isEmpty { return removeJs }
        let q = css.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        return "(function(){var id='hydrogen-site-appearance';var s=document.getElementById(id);if(!s){s=document.createElement('style');s.id=id;(document.head||document.documentElement).appendChild(s);}s.textContent='\(q)';})();"
    }
    static let removeJs = "(function(){var s=document.getElementById('hydrogen-site-appearance');if(s)s.remove();})();"
}

// MARK: - Reader and media

enum ReaderStyle {
    static let themes = ["light", "sepia", "dark", "night"]
    static func nextTheme(_ t: String) -> String { themes[((themes.firstIndex(of: t) ?? 0) + 1) % themes.count] }
    static func fontCss(_ f: String) -> String {
        switch f { case "mono": return "ui-monospace, 'SF Mono', Menlo, monospace"; case "serif": return "Georgia, 'Times New Roman', serif"; default: return "Georgia, serif" }
    }
    static func justifyCss(_ on: Bool) -> String { on ? "text-align:justify;hyphens:auto;-webkit-hyphens:auto;" : "" }
}

enum PlaybackSpeed {
    static let options: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]
    static func label(_ s: Double) -> String { s == s.rounded() ? "\(Int(s))×" : "\(s)×" }
    static func next(_ c: Double) -> Double { options.first(where: { $0 > c + 0.001 }) ?? options[0] }
    static func clamp(_ s: Double) -> Double { options.min(by: { abs($0 - s) < abs($1 - s) }) ?? 1 }
    static func js(_ s: Double) -> String { "document.querySelectorAll('video,audio').forEach(function(m){m.playbackRate=\(clamp(s));m.defaultPlaybackRate=\(clamp(s));});" }
}

/// Mini Player: reads and controls the page's own <video>/<audio>. Nothing is recorded.
struct MediaInfo: Equatable { var playing: Bool; var title: String; var speed: Double; var position: Double; var duration: Double
    var fraction: Double { duration <= 0 ? 0 : min(max(position / duration, 0), 1) } }
enum MiniPlayer {
    private static let pick = "var m=[].slice.call(document.querySelectorAll('video,audio')).filter(function(x){return x.duration>0&&isFinite(x.duration)&&!x.ended})[0];"
    static let pollJs = "(function(){" + pick + "if(!m)return '';return JSON.stringify({p:!m.paused,t:document.title,s:m.playbackRate,c:m.currentTime,d:m.duration});})()"
    static let toggleJs = "(function(){" + pick + "if(m){if(m.paused)m.play();else m.pause();}})()"
    static func seekJs(_ delta: Int) -> String { "(function(){" + pick + "if(m)m.currentTime=Math.max(0,Math.min(m.duration,m.currentTime+(\(delta))));})()" }
    static func parse(_ raw: String) -> MediaInfo? {
        guard let data = raw.data(using: .utf8), !raw.isEmpty,
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let d = (o["d"] as? NSNumber)?.doubleValue else { return nil }
        return MediaInfo(playing: (o["p"] as? Bool) ?? false, title: (o["t"] as? String) ?? "", speed: (o["s"] as? NSNumber)?.doubleValue ?? 1, position: (o["c"] as? NSNumber)?.doubleValue ?? 0, duration: d)
    }
}

// MARK: - Home menu (the customisable ⋯ menu on the Home page)

enum HomeMenu {
    static let existing = ["reader_view", "save_for_offline_reading", "clip_to_research_note", "print_page", "open_in_little_window", "open_in_split_view",
                           "view_archived_copy", "organize_tabs_by_topic", "lock_private_tabs", "open_pdf", "security_privacy_centre"]
    static let added = ["notes", "appearance_settings", "ask_hydrogen", "archives", "privacy_settings", "reload_without_blocking", "downloads", "settings",
                        "new_tab", "show_all_tabs", "reopen_closed_tab", "bookmarks", "history", "reading_list", "passwords", "dark_websites", "daily_hydrogen"]
    /// What the editor offers to add, by heading. The two "… Settings" shortcuts are left out: "Settings" can open any page.
    static let groups: [(title: String, ids: [String])] = [
        ("Tabs", ["new_tab", "show_all_tabs", "reopen_closed_tab", "organize_tabs_by_topic", "lock_private_tabs", "open_in_split_view", "open_in_little_window"]),
        ("This page", ["reader_view", "save_for_offline_reading", "clip_to_research_note", "print_page", "view_archived_copy", "reload_without_blocking", "open_pdf"]),
        ("Your library", ["bookmarks", "history", "downloads", "reading_list", "notes", "passwords", "daily_hydrogen"]),
        ("Tools", ["ask_hydrogen", "dark_websites", "security_privacy_centre", "settings"]),
    ]
    static var catalogue: [String] { existing + added }
    static func included(_ saved: [String]?) -> [String] {
        guard let saved else { return existing }
        var seen = Set<String>(); return saved.filter { catalogue.contains($0) && seen.insert($0).inserted }
    }
    static func available(_ inc: [String]) -> [String] { catalogue.filter { !inc.contains($0) } }
    static let info: [String: (label: String, symbol: String)] = [
        "reader_view": ("Reader view", "book"), "save_for_offline_reading": ("Save for offline reading", "arrow.down.circle"),
        "clip_to_research_note": ("Clip to research note", "paperclip"), "print_page": ("Print", "printer"), "open_in_little_window": ("Open in Little window", "macwindow"),
        "open_in_split_view": ("Open in split view", "rectangle.split.2x1"), "view_archived_copy": ("View archived copy", "clock.arrow.circlepath"),
        "organize_tabs_by_topic": ("Organize tabs by topic", "square.grid.2x2"), "lock_private_tabs": ("Lock private tabs", "lock"), "open_pdf": ("Open PDF…", "doc"),
        "security_privacy_centre": ("Security & Privacy Centre", "shield.lefthalf.filled"), "notes": ("Notes", "note.text"), "appearance_settings": ("Appearance Settings", "paintpalette"),
        "ask_hydrogen": ("Ask Hydrogen", "sparkles"), "archives": ("Archives", "archivebox"), "privacy_settings": ("Privacy Settings", "eyeglasses"),
        "reload_without_blocking": ("Reload without blocking", "arrow.clockwise.circle"), "downloads": ("Downloads", "arrow.down.to.line"), "settings": ("Settings", "gearshape"),
        "new_tab": ("New tab", "plus.square"), "show_all_tabs": ("Show all tabs", "square.on.square"), "reopen_closed_tab": ("Reopen closed tab", "arrow.uturn.backward"),
        "bookmarks": ("Bookmarks", "bookmark"), "history": ("History", "clock"), "reading_list": ("Reading list", "books.vertical"), "passwords": ("Passwords", "key"),
        "dark_websites": ("Dark websites", "moon"), "daily_hydrogen": ("Daily Hydrogen", "newspaper"),
    ]
}

/// Names and colour tags for icons. They change how an icon is shown inside Hydrogen; the Home Screen label stays "Hydrogen".
enum IconLabels {
    static func name(_ f: FeatureSettings, _ id: String, _ fallback: String) -> String {
        if let n = f.iconNames[id], !n.trimmingCharacters(in: .whitespaces).isEmpty { return n }; return fallback
    }
    static func rename(_ f: FeatureSettings, _ id: String, _ new: String) -> FeatureSettings {
        var g = f; let n = String(new.trimmingCharacters(in: .whitespaces).prefix(24))
        if n.isEmpty { g.iconNames[id] = nil } else { g.iconNames[id] = n }; return g
    }
    static func recolour(_ f: FeatureSettings, _ id: String, _ hex: String?) -> FeatureSettings {
        var g = f
        guard let hex else { g.iconColours[id] = nil; return g }
        if hex.range(of: "^#[0-9a-fA-F]{6}$", options: .regularExpression) != nil { g.iconColours[id] = hex.uppercased() }
        return g
    }
    static func reset(_ f: FeatureSettings, _ id: String) -> FeatureSettings { var g = f; g.iconNames[id] = nil; g.iconColours[id] = nil; return g }
}

// MARK: - Tab switcher logic

enum TabLogic {
    static func domain(_ t: BrowserTab) -> String { var h = AirTrafficControl.host(of: t.url) ?? ""; if h.hasPrefix("www.") { h.removeFirst(4) }; return h }
    static func visible(_ tabs: [BrowserTab], query: String, sort: String) -> [BrowserTab] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var out = tabs.filter { $0.isHidden != true }
        if !q.isEmpty { out = out.filter { $0.displayTitle.lowercased().contains(q) || $0.url.lowercased().contains(q) } }
        switch sort {
        case "title": return out.sorted { $0.displayTitle.lowercased() < $1.displayTitle.lowercased() }
        case "domain": return out.sorted { (domain($0), $0.displayTitle.lowercased()) < (domain($1), $1.displayTitle.lowercased()) }
        case "opened": return out
        default: return out.sorted { $0.lastActive > $1.lastActive }
        }
    }
    static func duplicate(_ t: BrowserTab, newId: String) -> BrowserTab {
        var c = t; c.id = newId; c.pinned = false; c.favourite = false; c.lastActive = nowMillis(); return c
    }
}

// MARK: - Import preview

enum ImportTools {
    static func normalUrl(_ u: String) -> String {
        var s = u.trimmingCharacters(in: .whitespaces).lowercased()
        for p in ["https://", "http://", "www."] where s.hasPrefix(p) { s.removeFirst(p.count) }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }
    static func key(_ b: Bookmark) -> String { normalUrl(b.url) + "|" + b.folder.lowercased() }
    struct Preview { var newBookmarks: [Bookmark]; var duplicateBookmarks: [Bookmark]; var folders: [String]; var historyNew: Int; var historyDuplicates: Int }
    static func preview(_ r: BrowserImportResult, existing: [Bookmark], existingHistory: Set<String>) -> Preview {
        var have = Set(existing.map(key)); var n: [Bookmark] = []; var d: [Bookmark] = []
        for b in r.bookmarks { if have.insert(key(b)).inserted { n.append(b) } else { d.append(b) } }
        let hNew = r.history.filter { !existingHistory.contains("\($0.url)|\($0.time / 60_000)") }.count
        return Preview(newBookmarks: n, duplicateBookmarks: d, folders: Array(Set(r.bookmarks.map { $0.folder }.filter { !$0.isEmpty })).sorted(), historyNew: hNew, historyDuplicates: r.history.count - hNew)
    }
}
