import Foundation

// iOS port of the Android recap engine (Hydrogen Weekly / Annual). The JSON layout matches Android, so recap.json is portable.
// Everything is computed on this device from real browsing events; private tabs never reach it.

struct DayAgg: Codable, Hashable {
    var pages = 0, sessions = 0, searches = 0, bookmarks = 0, downloads = 0, tabsOpened = 0, peakTabs = 0
    var nightSessions = 0, morningSessions = 0, longSessions = 0, tabSum = 0
    var ms: Int64 = 0, longestSessionMs: Int64 = 0
    var hosts: [String: Int] = [:], hours: [String: Int] = [:], categories: [String: Int] = [:], engines: [String: Int] = [:]
    var newHosts: [String] = []
    init() {}
    enum K: String, CodingKey { case pages, sessions, searches, bookmarks, downloads, tabsOpened, peakTabs, nightSessions, morningSessions, longSessions, tabSum, ms, longestSessionMs, hosts, hours, categories, engines, newHosts }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        pages = c.value(.pages, 0); sessions = c.value(.sessions, 0); searches = c.value(.searches, 0); bookmarks = c.value(.bookmarks, 0); downloads = c.value(.downloads, 0)
        tabsOpened = c.value(.tabsOpened, 0); peakTabs = c.value(.peakTabs, 0); nightSessions = c.value(.nightSessions, 0); morningSessions = c.value(.morningSessions, 0)
        longSessions = c.value(.longSessions, 0); tabSum = c.value(.tabSum, 0); ms = c.value(.ms, 0); longestSessionMs = c.value(.longestSessionMs, 0)
        hosts = c.value(.hosts, [:]); hours = c.value(.hours, [:]); categories = c.value(.categories, [:]); engines = c.value(.engines, [:]); newHosts = c.value(.newHosts, [])
    }
}

struct OpenSession: Codable, Hashable { var start: Int64; var last: Int64; var pages = 1; var peakTabs = 1; var startHour = 0 }

struct RecapData: Codable, Hashable {
    var version = 1
    var enabled = true
    var firstUse: Int64 = 0
    var days: [String: DayAgg] = [:]
    var firstSeen: [String: String] = [:]
    var open: OpenSession? = nil
    var unlocked: [String: Int64] = [:]
    var weeklyOpened: [String: [String]] = [:]
    var annualOpened: [Int] = []
    var weeklyAnnounced = ""
    var annualHidden = 0
    init() {}
    enum K: String, CodingKey { case version, enabled, firstUse, days, firstSeen, open, unlocked, weeklyOpened, annualOpened, weeklyAnnounced, annualHidden }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        version = c.value(.version, 1); enabled = c.value(.enabled, true); firstUse = c.value(.firstUse, 0); days = c.value(.days, [:]); firstSeen = c.value(.firstSeen, [:])
        open = (try? c.decodeIfPresent(OpenSession.self, forKey: .open)) ?? nil
        unlocked = c.value(.unlocked, [:]); weeklyOpened = c.value(.weeklyOpened, [:]); annualOpened = c.value(.annualOpened, [])
        weeklyAnnounced = c.value(.weeklyAnnounced, ""); annualHidden = c.value(.annualHidden, 0)
    }
}

let sessionGapMs: Int64 = 30 * 60_000
let lastPageCreditMs: Int64 = 60_000
let dwellCapMs: Int64 = 5 * 60_000
let longSessionMs: Int64 = 30 * 60_000
let maxTrackedHosts = 20_000
let maxHostsPerDay = 300

// MARK: - Calendar helpers (local time zone, Monday-first ISO weeks)

enum Cal {
    static var cal: Calendar { var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone.current; return c }
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f }()
    static func key(ms: Int64) -> String { fmt.timeZone = TimeZone.current; return fmt.string(from: Date(timeIntervalSince1970: Double(ms) / 1000)) }
    static func key(_ d: Date) -> String { fmt.timeZone = TimeZone.current; return fmt.string(from: d) }
    static func date(_ key: String) -> Date? { fmt.timeZone = TimeZone.current; return fmt.date(from: key) }
    static func hour(ms: Int64) -> Int { cal.component(.hour, from: Date(timeIntervalSince1970: Double(ms) / 1000)) }
    static func addDays(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: d) ?? d }
    static func weekStart(of d: Date) -> Date { let s = cal.startOfDay(for: d); let wd = cal.component(.weekday, from: s); return addDays(s, -((wd + 5) % 7)) }  // Monday
    static func dayDiff(_ a: Date, _ b: Date) -> Int { cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0 }
    static func year(_ d: Date) -> Int { cal.component(.year, from: d) }
    static func month(_ d: Date) -> Int { cal.component(.month, from: d) }
    static func weekdayMonday1(_ d: Date) -> Int { (cal.component(.weekday, from: d) + 5) % 7 + 1 }    // Mon=1…Sun=7
    static func weekOfYear(_ d: Date) -> Int { cal.component(.weekOfYear, from: d) }
}

// MARK: - Site categories

enum SiteCategories {
    static let news = "News", tech = "Technology", edu = "Education", social = "Social", media = "Video & Music", shop = "Shopping", finance = "Finance"
    static let reference = "Reference", search = "Search", work = "Productivity", games = "Games", travel = "Travel", health = "Health", sports = "Sports", other = "Other"
    private static let exact: [String: String] = {
        var m: [String: String] = [:]
        func add(_ cat: String, _ ds: [String]) { for d in ds { m[d] = cat } }
        add(news, ["dawn.com", "bbc.com", "bbc.co.uk", "cnn.com", "reuters.com", "apnews.com", "nytimes.com", "theguardian.com", "aljazeera.com", "geo.tv", "tribune.com.pk", "thenews.com.pk", "arynews.tv", "washingtonpost.com", "bloomberg.com", "news.google.com", "wsj.com", "ft.com", "thehindu.com"])
        add(tech, ["github.com", "stackoverflow.com", "9to5mac.com", "macrumors.com", "appleinsider.com", "theverge.com", "techcrunch.com", "wired.com", "arstechnica.com", "developer.android.com", "developer.apple.com", "apple.com", "microsoft.com", "gsmarena.com", "xda-developers.com", "pakwheels.com", "news.ycombinator.com", "anthropic.com", "openai.com", "chatgpt.com", "claude.ai", "gemini.google.com", "huggingface.co", "gitlab.com", "npmjs.com", "pypi.org", "kotlinlang.org"])
        add(edu, ["savemyexams.com", "savemyexams.co.uk", "cambridgeinternational.org", "khanacademy.org", "coursera.org", "edx.org", "udemy.com", "duolingo.com", "brilliant.org", "quizlet.com", "physicsandmathstutor.com", "mit.edu", "stanford.edu", "scholar.google.com", "classroom.google.com", "pastpapers.co", "znotes.org"])
        add(social, ["facebook.com", "instagram.com", "x.com", "twitter.com", "reddit.com", "linkedin.com", "tiktok.com", "pinterest.com", "snapchat.com", "whatsapp.com", "telegram.org", "discord.com", "threads.net", "tumblr.com", "quora.com"])
        add(media, ["youtube.com", "youtu.be", "netflix.com", "spotify.com", "twitch.tv", "soundcloud.com", "primevideo.com", "disneyplus.com", "music.apple.com", "tv.apple.com", "vimeo.com", "dailymotion.com", "imdb.com", "anghami.com"])
        add(shop, ["amazon.com", "ebay.com", "daraz.pk", "aliexpress.com", "alibaba.com", "olx.com.pk", "foodpanda.pk", "kfc.com.pk", "walmart.com", "etsy.com", "temu.com", "shein.com", "mcdonalds.com"])
        add(finance, ["hbl.com", "paypal.com", "binance.com", "tradingview.com", "investing.com", "xe.com", "wise.com", "ubldigital.com", "meezanbank.com", "easypaisa.com.pk", "jazzcash.com.pk", "psx.com.pk", "finance.yahoo.com"])
        add(reference, ["wikipedia.org", "britannica.com", "merriam-webster.com", "dictionary.com", "translate.google.com", "wolframalpha.com", "archive.org", "wikihow.com", "fandom.com"])
        add(search, ["google.com", "bing.com", "duckduckgo.com", "yahoo.com", "search.brave.com", "ecosia.org", "startpage.com", "kagi.com", "yandex.com", "baidu.com"])
        add(work, ["docs.google.com", "drive.google.com", "mail.google.com", "outlook.com", "office.com", "notion.so", "slack.com", "zoom.us", "trello.com", "figma.com", "dropbox.com", "icloud.com", "calendar.google.com", "sheets.google.com", "slides.google.com", "canva.com", "overleaf.com"])
        add(games, ["steampowered.com", "epicgames.com", "roblox.com", "supercell.com", "minecraft.net", "ign.com", "gamespot.com", "playstation.com", "xbox.com", "itch.io", "warrobots.com"])
        add(travel, ["booking.com", "airbnb.com", "tripadvisor.com", "expedia.com", "skyscanner.com", "maps.google.com", "emirates.com", "pia.com.pk", "kayak.com", "agoda.com"])
        add(health, ["who.int", "webmd.com", "mayoclinic.org", "nhs.uk", "healthline.com", "cdc.gov", "nih.gov", "drugs.com"])
        add(sports, ["espn.com", "espncricinfo.com", "cricbuzz.com", "fifa.com", "icc-cricket.com", "pcb.com.pk", "nba.com", "premierleague.com", "formula1.com", "skysports.com"])
        return m
    }()
    private static let keywords: [(String, [String])] = [
        (news, ["news", "times", "tribune", "gazette", "herald", "post", "daily", "journal"]), (edu, ["edu", "academy", "school", "learn", "course", "study", "exam", "tutor", "university", "college"]),
        (tech, ["tech", "dev", "code", "software", "gadget", "android", "ios", "cloud", "cyber", "digital"]), (shop, ["shop", "store", "buy", "mart", "bazaar", "deal", "market"]),
        (finance, ["bank", "finance", "pay", "invest", "trade", "crypto", "stock", "forex"]), (media, ["video", "music", "movie", "film", "stream", "radio", "podcast"]),
        (games, ["game", "gaming", "play"]), (travel, ["travel", "hotel", "flight", "trip", "tour", "holiday"]), (health, ["health", "med", "clinic", "hospital", "fit", "doctor"]),
        (sports, ["sport", "cricket", "football", "soccer", "league"]), (social, ["social", "chat", "forum", "community"]),
    ]
    static func normalise(_ host: String) -> String {
        var h = host.trimmingCharacters(in: .whitespaces).lowercased()
        for p in ["www.", "m."] where h.hasPrefix(p) { h.removeFirst(p.count) }
        while h.hasSuffix(".") { h.removeLast() }; return h
    }
    private static let secondLevel: Set<String> = ["co", "com", "org", "net", "gov", "edu", "ac", "or", "ne", "go"]
    static func domainOf(_ raw: String) -> String {
        let h = normalise(raw)
        if h.isEmpty || h == "localhost" || h.allSatisfy({ $0.isNumber || $0 == "." }) || h.contains(":") { return h }
        let p = h.split(separator: ".").map(String.init)
        if p.count <= 2 { return h }
        if p.last!.count == 2, secondLevel.contains(p[p.count - 2]), p.count >= 3 { return p.suffix(3).joined(separator: ".") }
        return p.suffix(2).joined(separator: ".")
    }
    static func categoryOf(_ raw: String) -> String {
        let h = normalise(raw); if h.isEmpty { return other }
        if let c = exact[h] { return c }
        var cur = h
        while cur.contains(".") { if let c = exact[cur] { return c }; cur = String(cur[cur.index(after: cur.firstIndex(of: ".")!)...]) }
        if let c = exact[domainOf(h)] { return c }
        let label = domainOf(h).split(separator: ".").first.map(String.init) ?? ""
        for (cat, words) in keywords where words.contains(where: { $0.count >= 3 && label.contains($0) }) { return cat }
        return other
    }
    static func isLittleKnown(_ raw: String) -> Bool { let h = normalise(raw); return exact[h] == nil && exact[domainOf(h)] == nil }
    private static let genericCc: Set<String> = ["tv", "co", "io", "ai", "me", "fm", "ly", "to", "cc", "ws", "gg", "gl", "sh", "ac", "so", "ms", "nu", "la", "vc", "im", "ug", "gd", "tk", "ml", "ga", "cf", "gq"]
    static func countryOf(_ raw: String) -> String? {
        let h = normalise(raw); if h.allSatisfy({ $0.isNumber || $0 == "." }) { return nil }
        guard let tld = h.split(separator: ".").last.map(String.init), tld.count == 2, tld.allSatisfy({ $0 >= "a" && $0 <= "z" }), !genericCc.contains(tld) else { return nil }
        return tld
    }
}

// MARK: - Recorder

enum RecapRecorder {
    static func isNight(_ h: Int) -> Bool { h >= 22 || h < 5 }
    static func isMorning(_ h: Int) -> Bool { h >= 5 && h <= 11 }
    private static func edit(_ d: inout RecapData, _ day: String, _ f: (inout DayAgg) -> Void) { var a = d.days[day] ?? DayAgg(); f(&a); d.days[day] = a }
    private static func bump(_ m: inout [String: Int], _ k: String, _ n: Int = 1) { m[k, default: 0] += n }

    static func closeSession(_ d: inout RecapData) {
        guard let s = d.open else { return }
        let dur = (s.last - s.start) + lastPageCreditMs
        edit(&d, Cal.key(ms: s.last)) { $0.ms += lastPageCreditMs }
        edit(&d, Cal.key(ms: s.start)) {
            if isNight(s.startHour) { $0.nightSessions += 1 }; if isMorning(s.startHour) { $0.morningSessions += 1 }
            if dur > longSessionMs { $0.longSessions += 1 }
            $0.longestSessionMs = max($0.longestSessionMs, dur); $0.tabSum += s.peakTabs
        }
        d.open = nil
    }
    static func closeIdle(_ d: inout RecapData, nowMs now: Int64) { if let s = d.open, now - s.last >= sessionGapMs { closeSession(&d) } }

    static func visit(_ d: inout RecapData, host raw: String, tabCount: Int, nowMs now: Int64) {
        guard d.enabled else { return }
        let host = SiteCategories.normalise(raw); guard !host.isEmpty else { return }
        if let p = d.open, now - p.last >= sessionGapMs { closeSession(&d) }
        let day = Cal.key(ms: now), hour = Cal.hour(ms: now), cat = SiteCategories.categoryOf(host)
        let isNew = d.firstSeen[host] == nil && d.firstSeen.count < maxTrackedHosts
        if isNew { d.firstSeen[host] = day }
        if var cur = d.open {
            let credit = max(0, min(now - cur.last, dwellCapMs))
            edit(&d, Cal.key(ms: cur.last)) { $0.ms += credit }
            cur.last = now; cur.pages += 1; cur.peakTabs = max(cur.peakTabs, tabCount); d.open = cur
        } else {
            edit(&d, day) { $0.sessions += 1 }
            d.open = OpenSession(start: now, last: now, pages: 1, peakTabs: max(1, tabCount), startHour: hour)
        }
        edit(&d, day) { a in
            if a.hosts[host] != nil || a.hosts.count < maxHostsPerDay { bump(&a.hosts, host) }
            a.pages += 1; bump(&a.hours, String(hour)); bump(&a.categories, cat); a.peakTabs = max(a.peakTabs, tabCount)
            if isNew && a.newHosts.count < maxHostsPerDay { a.newHosts.append(host) }
        }
        if d.firstUse == 0 { d.firstUse = now }
    }
    static func search(_ d: inout RecapData, engine: String, nowMs now: Int64) {
        guard d.enabled else { return }
        edit(&d, Cal.key(ms: now)) { $0.searches += 1; bump(&$0.engines, engine.isEmpty ? "unknown" : engine.lowercased()) }
        if d.firstUse == 0 { d.firstUse = now }
    }
    static func bookmark(_ d: inout RecapData, nowMs now: Int64) { guard d.enabled else { return }; edit(&d, Cal.key(ms: now)) { $0.bookmarks += 1 } }
    static func download(_ d: inout RecapData, nowMs now: Int64) { guard d.enabled else { return }; edit(&d, Cal.key(ms: now)) { $0.downloads += 1 } }
    static func tabOpened(_ d: inout RecapData, tabCount: Int, nowMs now: Int64) {
        guard d.enabled else { return }
        if var o = d.open { o.peakTabs = max(o.peakTabs, tabCount); d.open = o }
        edit(&d, Cal.key(ms: now)) { $0.tabsOpened += 1; $0.peakTabs = max($0.peakTabs, tabCount) }
    }
    static func markWeeklyOpened(_ d: inout RecapData, weekKey: String, year: Int) {
        var l = d.weeklyOpened[String(year)] ?? []; if !l.contains(weekKey) { l.append(weekKey); d.weeklyOpened[String(year)] = l }
    }
    static func markAnnualOpened(_ d: inout RecapData, year: Int) { if !d.annualOpened.contains(year) { d.annualOpened.append(year) } }
    static func clearAll(_ d: RecapData) -> RecapData { var n = RecapData(); n.enabled = d.enabled; return n }
}
