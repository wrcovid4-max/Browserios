import Foundation

struct Ranked: Hashable { var name: String; var count: Int }

struct PeriodStats {
    var from: Date, to: Date
    var pages = 0, sessions = 0, uniqueSites = 0, activeDays = 0, searches = 0, bookmarks = 0, downloads = 0, tabsOpened = 0, peakTabs = 0, revisitedSites = 0, longSessions = 0, nightSessions = 0, morningSessions = 0
    var ms: Int64 = 0, longestSessionMs: Int64 = 0
    var busiestDay: (Date, Int)? = nil
    var busiestHour: (Int, Int)? = nil
    var topSites: [Ranked] = [], topCategories: [Ranked] = []
    var mostRevisited: Ranked? = nil, topEngine: Ranked? = nil
    var newSites: [String] = []
    var avgTabsPerSession = 0.0
    var hasData: Bool { pages > 0 }
    var avgSessionMs: Int64 { sessions == 0 ? 0 : ms / Int64(sessions) }
}

struct Change { var label: String; var current: Int; var previous: Int
    /// nil when the previous value is zero: a percentage of nothing is never invented.
    var percent: Int? { previous <= 0 ? nil : Int((Double(current - previous) * 100 / Double(previous)).rounded()) }
    var delta: Int { current - previous } }
struct Comparison { var changes: [Change]; var favouriteChanged: Bool?; var previousFavourite: String? }

enum PersonalityType: String, CaseIterable {
    case curious, knowledge, midnight, firstLight, digital, wanderer, renaissance, deep, news, minimalist, tabbed, allRounder
    var title: String {
        switch self {
        case .curious: return "The Curious Explorer"; case .knowledge: return "The Knowledge Seeker"; case .midnight: return "The Midnight Mind"; case .firstLight: return "The First Light"
        case .digital: return "The Digital Native"; case .wanderer: return "The World Wanderer"; case .renaissance: return "The Renaissance Mind"; case .deep: return "The Deep Thinker"
        case .news: return "The News Observer"; case .minimalist: return "The Digital Minimalist"; case .tabbed: return "The Many-Tabbed Mind"; case .allRounder: return "The All-Rounder"
        }
    }
    var blurb: String {
        switch self {
        case .curious: return "You keep finding websites you have never seen before."; case .knowledge: return "A large share of your time went to learning and reference sites."
        case .midnight: return "Most of your browsing happened after dark."; case .firstLight: return "Your browsing starts early, in the morning hours."
        case .digital: return "Technology and innovation are where you spend your time."; case .wanderer: return "Your browsing reached websites from many different countries."
        case .renaissance: return "You moved across a wide variety of subjects."; case .deep: return "You prefer long, focused sessions on a subject."
        case .news: return "You keep a regular eye on news and current affairs."; case .minimalist: return "A small set of favourite websites covers most of what you do."
        case .tabbed: return "You regularly keep many tabs open at once."; case .allRounder: return "Your interests are well balanced across the web."
        }
    }
}
struct Personality { var primary: PersonalityType; var secondary: PersonalityType?; var evidence: [String]; var scores: [PersonalityType: Double] }
struct Award: Identifiable { var id: String; var title: String; var headline: String; var detail: String; var value: String }

struct WeeklyRecap { var weekStart: Date, weekEnd: Date; var weekOfYear: Int; var stats: PeriodStats; var comparison: Comparison?; var personality: Personality?
    var key: String { Cal.key(weekStart) } }
struct AnnualRecap { var year: Int; var stats: PeriodStats; var longestStreak: Int; var avgDailyMs: Int64; var busiestMonth: (Int, Int)?; var busiestWeekday: (Int, Int)?
    var favouritePeriod: String?; var interestingNewSite: Ranked?; var categoryDiversity: Int; var diversityScore: Double; var countries: [String]
    var comparison: Comparison?; var personality: Personality?; var awards: [Award] }

enum RecapEngine {
    static let minPagesForPersonality = 25

    static func latestCompletedWeekStart(_ today: Date) -> Date { Cal.addDays(Cal.weekStart(of: today), -7) }
    /// Hydrogen Annual is promoted 1 December to 31 January; January belongs to the year that just ended.
    static func annualPeriodYear(_ today: Date) -> Int? { switch Cal.month(today) { case 12: return Cal.year(today); case 1: return Cal.year(today) - 1; default: return nil } }

    private static func topRanked(_ m: [String: Int], _ n: Int) -> [Ranked] {
        m.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(n).map { Ranked(name: $0.key, count: $0.value) }
    }

    static func statsFor(_ d: RecapData, from: Date, to: Date) -> PeriodStats {
        let fk = Cal.key(from), tk = Cal.key(to)
        let inRange = d.days.filter { $0.key >= fk && $0.key <= tk }
        var s = PeriodStats(from: from, to: to)
        var hostCount: [String: Int] = [:], hostDays: [String: Int] = [:], cats: [String: Int] = [:], engines: [String: Int] = [:], hours: [Int: Int] = [:]
        var tabSum = 0
        for (_, a) in inRange {
            s.pages += a.pages; s.sessions += a.sessions; s.ms += a.ms; s.searches += a.searches; s.bookmarks += a.bookmarks; s.downloads += a.downloads
            s.tabsOpened += a.tabsOpened; s.peakTabs = max(s.peakTabs, a.peakTabs); s.longestSessionMs = max(s.longestSessionMs, a.longestSessionMs)
            s.longSessions += a.longSessions; s.nightSessions += a.nightSessions; s.morningSessions += a.morningSessions; tabSum += a.tabSum
            if a.pages > 0 { s.activeDays += 1 }
            for (h, n) in a.hosts { hostCount[h, default: 0] += n; hostDays[h, default: 0] += 1 }
            for (c, n) in a.categories { cats[c, default: 0] += n }
            for (e, n) in a.engines { engines[e, default: 0] += n }
            for (h, n) in a.hours { if let i = Int(h) { hours[i, default: 0] += n } }
        }
        s.uniqueSites = hostCount.count; s.topSites = topRanked(hostCount, 10); s.topCategories = topRanked(cats, 5); s.topEngine = topRanked(engines, 1).first
        s.newSites = d.firstSeen.filter { $0.value >= fk && $0.value <= tk }.map { $0.key }.sorted()
        let newSet = Set(s.newSites)
        s.revisitedSites = hostCount.keys.filter { !newSet.contains($0) && (d.firstSeen[$0].map { $0 < fk } ?? false) }.count
        s.busiestDay = inRange.filter { $0.value.pages > 0 }.max(by: { ($0.value.pages, $0.key) < ($1.value.pages, $1.key) }).flatMap { e in Cal.date(e.key).map { ($0, e.value.pages) } }
        s.busiestHour = hours.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }).map { ($0.key, $0.value) }
        s.mostRevisited = hostDays.filter { $0.value > 1 }.sorted { a, b in
            if a.value != b.value { return a.value > b.value }; let ca = hostCount[a.key] ?? 0, cb = hostCount[b.key] ?? 0; return ca != cb ? ca > cb : a.key < b.key
        }.first.map { Ranked(name: $0.key, count: $0.value) }
        s.avgTabsPerSession = s.sessions == 0 ? 0 : Double(tabSum) / Double(s.sessions)
        return s
    }

    static func compare(_ cur: PeriodStats, _ prev: PeriodStats) -> Comparison? {
        guard prev.hasData else { return nil }   // never manufacture a comparison from missing history
        let ch = [Change(label: "Pages visited", current: cur.pages, previous: prev.pages), Change(label: "Websites visited", current: cur.uniqueSites, previous: prev.uniqueSites),
                  Change(label: "New websites", current: cur.newSites.count, previous: prev.newSites.count), Change(label: "Browsing minutes", current: Int(cur.ms / 60_000), previous: Int(prev.ms / 60_000)),
                  Change(label: "Active days", current: cur.activeDays, previous: prev.activeDays)]
        let c = cur.topSites.first?.name, p = prev.topSites.first?.name
        return Comparison(changes: ch, favouriteChanged: (c != nil && p != nil) ? c != p : nil, previousFavourite: p)
    }

    static func weekly(_ d: RecapData, weekStart: Date) -> WeeklyRecap {
        let end = Cal.addDays(weekStart, 6)
        let s = statsFor(d, from: weekStart, to: end), prev = statsFor(d, from: Cal.addDays(weekStart, -7), to: Cal.addDays(weekStart, -1))
        return WeeklyRecap(weekStart: weekStart, weekEnd: end, weekOfYear: Cal.weekOfYear(weekStart), stats: s, comparison: compare(s, prev), personality: personality(d, s))
    }
    static func weeklyArchive(_ d: RecapData, today: Date) -> [WeeklyRecap] {
        let thisWeek = Cal.key(Cal.weekStart(of: today))
        var starts = Set<String>()
        for (k, a) in d.days where a.pages > 0 { if let dt = Cal.date(k) { starts.insert(Cal.key(Cal.weekStart(of: dt))) } }
        return starts.filter { $0 < thisWeek }.sorted(by: >).compactMap { Cal.date($0) }.map { weekly(d, weekStart: $0) }
    }
    static func annualYears(_ d: RecapData) -> [Int] {
        var ys = Set<Int>(); for (k, a) in d.days where a.pages > 0 { if let dt = Cal.date(k) { ys.insert(Cal.year(dt)) } }; return ys.sorted(by: >)
    }
    static func achievementsUnlocked(_ d: RecapData, from: Date, to: Date) -> [String] {
        d.unlocked.filter { let k = Cal.key(ms: $0.value); return k >= Cal.key(from) && k <= Cal.key(to) }.map { $0.key }
    }
    static func longestStreak(_ days: [Date]) -> Int {
        let s = Array(Set(days.map { Cal.key($0) })).sorted().compactMap { Cal.date($0) }; guard !s.isEmpty else { return 0 }
        var best = 1, run = 1
        for i in 1..<max(s.count, 1) where i < s.count { if Cal.dayDiff(s[i - 1], s[i]) == 1 { run += 1 } else { run = 1 }; best = max(best, run) }
        return best
    }
    private static func entropy(_ counts: [Int]) -> Double {
        let total = Double(counts.reduce(0, +)); if total <= 0 || counts.count < 2 { return 0 }
        let h = -counts.filter { $0 > 0 }.reduce(0.0) { let p = Double($1) / total; return $0 + p * log(p) }
        return h / log(Double(counts.count))
    }
    private static func period(_ h: Int) -> String { switch h { case 5...11: return "Morning"; case 12...16: return "Afternoon"; case 17...21: return "Evening"; default: return "Night" } }

    static func annual(_ d: RecapData, year: Int) -> AnnualRecap {
        let from = Cal.cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? Date(), to = Cal.cal.date(from: DateComponents(year: year, month: 12, day: 31)) ?? Date()
        let s = statsFor(d, from: from, to: to)
        let entries: [(Date, DayAgg)] = d.days.compactMap { k, v in Cal.date(k).map { ($0, v) } }.filter { Cal.year($0.0) == year && $0.1.pages > 0 }
        var byMonth: [Int: Int] = [:], byWeekday: [Int: Int] = [:], periods: [String: Int] = [:], allCats: [String: Int] = [:]
        for (dt, a) in entries {
            byMonth[Cal.month(dt), default: 0] += a.pages; byWeekday[Cal.weekdayMonday1(dt), default: 0] += a.pages
            for (h, n) in a.hours { if let i = Int(h) { periods[period(i), default: 0] += n } }
            for (c, n) in a.categories { allCats[c, default: 0] += n }
        }
        let siteTotals: [(String, Int)] = s.newSites.map { (h: String) -> (String, Int) in
            var n = 0
            for e in entries { n += e.1.hosts[h] ?? 0 }
            return (h, n)
        }
        let interesting = siteTotals.filter { $0.1 > 0 }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }.first.map { Ranked(name: $0.0, count: $0.1) }
        var cs = Set<String>(); for (_, a) in entries { for h in a.hosts.keys { if let c = SiteCategories.countryOf(h) { cs.insert(c) } } }
        let prev = statsFor(d, from: Cal.cal.date(from: DateComponents(year: year - 1, month: 1, day: 1)) ?? from, to: Cal.cal.date(from: DateComponents(year: year - 1, month: 12, day: 31)) ?? to)
        var a = AnnualRecap(year: year, stats: s, longestStreak: longestStreak(entries.map { $0.0 }), avgDailyMs: s.activeDays == 0 ? 0 : s.ms / Int64(s.activeDays),
                            busiestMonth: byMonth.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }).map { ($0.key, $0.value) },
                            busiestWeekday: byWeekday.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }).map { ($0.key, $0.value) },
                            favouritePeriod: periods.max(by: { $0.value < $1.value })?.key, interestingNewSite: interesting, categoryDiversity: allCats.count,
                            diversityScore: entropy(Array(allCats.values)), countries: cs.sorted(), comparison: compare(s, prev), personality: personality(d, s), awards: [])
        a.awards = awards(d, a); return a
    }

    static func hourLabel(_ h: Int) -> String { let n = h % 12; return "\(n == 0 ? 12 : n):00 \(h < 12 ? "AM" : "PM")" }
    static func durationLabel(_ ms: Int64) -> String { let m = ms / 60_000; return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(m) min" }

    private static func mostDiverseMonth(_ d: RecapData, _ year: Int) -> (Int, Int)? {
        var per: [Int: (Set<String>, Set<String>)] = [:]
        for (k, a) in d.days where a.pages > 0 { guard let dt = Cal.date(k), Cal.year(dt) == year else { continue }
            var p = per[Cal.month(dt)] ?? ([], []); p.0.formUnion(a.categories.keys); p.1.formUnion(a.hosts.keys); per[Cal.month(dt)] = p }
        return per.max(by: { ($0.value.0.count, $0.value.1.count, -$0.key) < ($1.value.0.count, $1.value.1.count, -$1.key) }).map { ($0.key, $0.value.0.count) }
    }
    static func awards(_ d: RecapData, _ a: AnnualRecap) -> [Award] {
        let s = a.stats; guard s.hasData else { return [] }
        var out: [Award] = []
        if let t = s.topSites.first { out.append(Award(id: "destination", title: "Your Digital Destination", headline: t.name, detail: "Your most visited website", value: "\(t.count) pages")) }
        if let r = s.mostRevisited { out.append(Award(id: "returning", title: "The Place You Kept Returning To", headline: r.name, detail: "Seen on the most different days", value: "\(r.count) days")) }
        if let c = s.topCategories.first { out.append(Award(id: "world", title: "Your World This Year", headline: c.name, detail: "Your most explored category", value: "\(c.count) pages")) }
        if let n = a.interestingNewSite { out.append(Award(id: "discovery", title: "The Unexpected Discovery", headline: n.name, detail: "The new website you came back to most", value: "\(n.count) pages")) }
        if let h = s.busiestHour { out.append(Award(id: "hour", title: "The Hour That Was Yours", headline: hourLabel(h.0), detail: "Your most active hour", value: "\(h.1) pages")) }
        if let b = s.busiestDay { out.append(Award(id: "day", title: "Your Day on the Web", headline: Cal.key(b.0), detail: "Your most active day", value: "\(b.1) pages")) }
        if s.longestSessionMs > 0 { out.append(Award(id: "rabbit", title: "The Rabbit Hole Award", headline: durationLabel(s.longestSessionMs), detail: "Your longest browsing session", value: durationLabel(s.longestSessionMs))) }
        if let m = mostDiverseMonth(d, a.year) { out.append(Award(id: "curious", title: "The Curious Mind Award", headline: DateFormatter().monthSymbols[m.0 - 1], detail: "Your most diverse month", value: "\(m.1) categories")) }
        if let e = s.topEngine { out.append(Award(id: "answers", title: "The Search for Answers", headline: e.name.prefix(1).uppercased() + e.name.dropFirst(), detail: "Your most used search engine", value: "\(e.count) searches")) }
        if let p = a.personality { out.append(Award(id: "perspective", title: "The Year in Perspective", headline: p.primary.title, detail: p.primary.blurb, value: p.evidence.first ?? "")) }
        return out
    }

    /// Personality from measurable patterns only; nil below the minimum page count so nothing is guessed from thin data.
    static func personality(_ d: RecapData, _ s: PeriodStats) -> Personality? {
        guard s.pages >= minPagesForPersonality else { return nil }
        let pages = Double(s.pages), fk = Cal.key(s.from), tk = Cal.key(s.to)
        var catCounts: [String: Int] = [:], hourly: [Int: Int] = [:], hostsSeen = Set<String>()
        for (k, a) in d.days where k >= fk && k <= tk {
            for (c, n) in a.categories { catCounts[c, default: 0] += n }
            for (h, n) in a.hours { if let i = Int(h) { hourly[i, default: 0] += n } }
            hostsSeen.formUnion(a.hosts.keys)
        }
        let catTotal = max(1, catCounts.values.reduce(0, +)); func share(_ c: String) -> Double { Double(catCounts[c] ?? 0) / Double(catTotal) }
        let nonOther = catCounts.filter { $0.key != SiteCategories.other }
        let night = Double(hourly.filter { RecapRecorder.isNight($0.key) }.values.reduce(0, +)) / pages
        let morning = Double(hourly.filter { RecapRecorder.isMorning($0.key) }.values.reduce(0, +)) / pages
        let newRatio = s.uniqueSites == 0 ? 0 : Double(s.newSites.count) / Double(s.uniqueSites)
        let top3 = Double(s.topSites.prefix(3).reduce(0) { $0 + $1.count }) / pages
        let countries = Set(hostsSeen.compactMap { SiteCategories.countryOf($0) }).count
        let longShare = s.sessions == 0 ? 0 : Double(s.longSessions) / Double(s.sessions)
        func cap(_ x: Double) -> Double { min(max(x, 0), 1) }
        let ent = entropy(Array(nonOther.values))
        let scores: [PersonalityType: Double] = [
            .curious: cap(newRatio / 0.5), .knowledge: cap((share(SiteCategories.edu) + share(SiteCategories.reference)) / 0.35), .midnight: cap(night / 0.4),
            .firstLight: cap(morning / 0.55), .digital: cap(share(SiteCategories.tech) / 0.3), .wanderer: cap(Double(countries) / 8),
            .renaissance: nonOther.count >= 6 ? cap(ent / 0.85) : 0, .deep: cap(max(longShare / 0.3, (Double(s.avgSessionMs) / 60_000) / 45)),
            .news: cap(share(SiteCategories.news) / 0.3), .minimalist: s.uniqueSites <= 15 ? cap(top3 / 0.8) : 0, .tabbed: cap((s.avgTabsPerSession - 3) / 9),
        ]
        let order = PersonalityType.allCases.filter { $0 != .allRounder }
        let ranked = order.sorted { (scores[$0] ?? 0) != (scores[$1] ?? 0) ? (scores[$0] ?? 0) > (scores[$1] ?? 0) : order.firstIndex(of: $0)! < order.firstIndex(of: $1)! }
        let best = ranked[0], bestScore = scores[best] ?? 0
        let primary: PersonalityType = bestScore < 0.55 ? .allRounder : best
        let second = ranked.first(where: { $0 != primary && (scores[$0] ?? 0) >= 0.55 && (scores[$0] ?? 0) >= bestScore * 0.75 })
        func pct(_ x: Double) -> String { "\(Int((x * 100).rounded()))%" }
        let ev: [String]
        switch primary {
        case .curious: ev = ["\(s.newSites.count) new websites", "\(pct(newRatio)) of sites were new to you"]
        case .knowledge: ev = ["\(pct(share(SiteCategories.edu) + share(SiteCategories.reference))) of pages on learning and reference sites"]
        case .midnight: ev = ["\(pct(night)) of pages between 10 PM and 5 AM", "\(s.nightSessions) night sessions"]
        case .firstLight: ev = ["\(pct(morning)) of pages between 5 AM and noon", "\(s.morningSessions) morning sessions"]
        case .digital: ev = ["\(pct(share(SiteCategories.tech))) of pages on technology sites"]
        case .wanderer: ev = ["\(countries) different country domains"]
        case .renaissance: ev = ["\(s.topCategories.count)+ categories with a balanced spread"]
        case .deep: ev = ["\(s.longSessions) sessions over 30 minutes", "Average session \(durationLabel(s.avgSessionMs))"]
        case .news: ev = ["\(pct(share(SiteCategories.news))) of pages on news sites"]
        case .minimalist: ev = ["\(s.uniqueSites) websites in total", "Top three sites made up \(pct(top3)) of pages"]
        case .tabbed: ev = ["About \(String(format: "%.1f", s.avgTabsPerSession)) tabs open per session", "Peak of \(s.peakTabs) tabs"]
        case .allRounder: ev = ["No single pattern dominated", "\(s.uniqueSites) websites across \(s.topCategories.count)+ categories"]
        }
        return Personality(primary: primary, secondary: second, evidence: ev, scores: scores)
    }
}
