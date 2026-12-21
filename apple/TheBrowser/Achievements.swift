import Foundation
import SwiftUI

enum Rarity: Int, CaseIterable { case common, uncommon, rare, epic, legendary
    var label: String { ["Common", "Uncommon", "Rare", "Epic", "Legendary"][rawValue] }
    /// Common neutral, Uncommon green, Rare silver-blue, Epic purple, Legendary gold.
    var colour: Color { [Color(red: 0.56, green: 0.56, blue: 0.58), Color(red: 0.12, green: 0.62, blue: 0.33), Color(red: 0.23, green: 0.48, blue: 0.84), Color(red: 0.48, green: 0.25, blue: 0.89), Color(red: 0.78, green: 0.57, blue: 0.10)][rawValue] }
    var light: Color { [Color(red: 0.82, green: 0.82, blue: 0.84), Color(red: 0.48, green: 0.88, blue: 0.64), Color(red: 0.79, green: 0.84, blue: 0.91), Color(red: 0.84, green: 0.72, blue: 1.0), Color(red: 1.0, green: 0.88, blue: 0.54)][rawValue] }
}
enum BadgeCategory: String, CaseIterable { case milestones = "Browsing milestones", discovery = "Discovery", habits = "Browsing habits", consistency = "Consistency", annual = "Annual" }

struct BadgeDef: Identifiable, Hashable {
    let id: String, name: String, description: String, category: BadgeCategory, rarity: Rarity, target: Int, unit: String, emoji: String
}
struct BadgeStatus: Identifiable { let def: BadgeDef; let progress: Int; let unlockedAt: Int64?
    var id: String { def.id }
    var unlocked: Bool { unlockedAt != nil }
    var fraction: Double { def.target <= 0 ? 0 : Double(min(progress, def.target)) / Double(def.target) } }

struct AchievementContext {
    var pages = 0, sessions = 0, uniqueSites = 0, categories = 0, countries = 0, nightSessions = 0, morningSessions = 0, peakTabs = 0, bookmarks = 0, searches = 0, downloads = 0
    var longSessions = 0, bestStreak = 0, activeDays = 0, monthsInBestYear = 0, bestNewInWeek = 0, littleKnownRevisited = 0, firstWeekOfYear = 0, steadyYear = 0
    var completedYear = 0, daysSinceFirstUse = 0, annualOpened = 0, bestWeeklyOpenedInYear = 0
}

enum Achievements {
    private static func b(_ id: String, _ n: String, _ d: String, _ c: BadgeCategory, _ r: Rarity, _ t: Int, _ u: String, _ e: String) -> BadgeDef { BadgeDef(id: id, name: n, description: d, category: c, rarity: r, target: t, unit: u, emoji: e) }
    /// The same 34 badges, with the same ids and rules, as Android.
    static let catalogue: [BadgeDef] = [
        b("hello_internet", "Hello, Internet!", "Visit your first website.", .milestones, .common, 1, "pages", "👋"),
        b("journey_begins", "The Journey Begins", "Visit 100 pages.", .milestones, .common, 100, "pages", "👣"),
        b("familiar_face", "A Familiar Face", "Visit 1,000 pages.", .milestones, .uncommon, 1_000, "pages", "🙂"),
        b("thousand_stories", "A Thousand Stories", "Visit 10,000 pages.", .milestones, .epic, 10_000, "pages", "📚"),
        b("hundred_journeys", "100 Journeys", "Complete 100 browsing sessions.", .milestones, .uncommon, 100, "sessions", "🧭"),
        b("long_journey", "The Long Journey", "Complete 500 browsing sessions.", .milestones, .rare, 500, "sessions", "🛣️"),
        b("thousand_adventures", "A Thousand Adventures", "Complete 1,000 browsing sessions.", .milestones, .epic, 1_000, "sessions", "🗺️"),
        b("one_more_thing", "Just One More Thing", "Visit 10 unique websites.", .discovery, .common, 10, "websites", "✨"),
        b("curious_one", "The Curious One", "Visit 50 unique websites.", .discovery, .uncommon, 50, "websites", "❓"),
        b("no_stone", "No Stone Unturned", "Visit 100 unique websites.", .discovery, .rare, 100, "websites", "🪨"),
        b("off_beaten_path", "Off the Beaten Path", "Discover 25 new domains in one week.", .discovery, .rare, 25, "new domains", "🥾"),
        b("little_known", "A Little-Known Treasure", "Discover a lesser-known website and come back to it on another day.", .discovery, .uncommon, 1, "websites", "💎"),
        b("world_of_interests", "A World of Interests", "Explore 10 different website categories.", .discovery, .rare, 10, "categories", "🌈"),
        b("world_homepage", "The World Is Your Homepage", "Visit websites from 20 identifiable country domains.", .discovery, .epic, 20, "countries", "🌍"),
        b("after_dark", "After Dark", "Complete 50 sessions during nighttime hours.", .habits, .rare, 50, "night sessions", "🌙"),
        b("first_light", "First Light", "Complete 50 sessions during morning hours.", .habits, .rare, 50, "morning sessions", "🌅"),
        b("room_for_one", "Room for One More", "Reach 25 simultaneously open tabs.", .habits, .uncommon, 25, "tabs", "🗂️"),
        b("mind_full_tabs", "A Mind Full of Tabs", "Reach 50 simultaneously open tabs.", .habits, .epic, 50, "tabs", "📑"),
        b("saved_later", "Saved for Later", "Save 50 bookmarks.", .habits, .uncommon, 50, "bookmarks", "🔖"),
        b("keeper_knowledge", "Keeper of Knowledge", "Save 200 bookmarks.", .habits, .epic, 200, "bookmarks", "🏛️"),
        b("answer_seeker", "The Answer Seeker", "Perform 500 searches.", .habits, .rare, 500, "searches", "🔎"),
        b("worth_keeping", "Worth Keeping", "Complete 100 downloads.", .habits, .rare, 100, "downloads", "⬇️"),
        b("rabbit_hole", "Down the Rabbit Hole", "Complete 10 sessions exceeding 30 minutes.", .habits, .uncommon, 10, "long sessions", "🐇"),
        b("three_days", "Three Days, One Journey", "Browse on three consecutive days.", .consistency, .common, 3, "days", "3️⃣"),
        b("week_wonder", "A Week of Wonder", "Browse on seven consecutive days.", .consistency, .uncommon, 7, "days", "📆"),
        b("here_all_month", "Here, All Month", "Browse on 30 consecutive days.", .consistency, .epic, 30, "days", "🗓️"),
        b("always_exploring", "Always Exploring", "Browse on 100 different days.", .consistency, .rare, 100, "days", "⛵"),
        b("every_chapter", "Every Chapter Counts", "Browse during all 12 months of a calendar year.", .consistency, .epic, 12, "months", "📖"),
        b("new_chapter", "A New Chapter", "Browse during the first week of the year (1–7 January).", .annual, .common, 1, "year starts", "📄"),
        b("twelve_months", "Twelve Months, Endless Stories", "Browse on at least 10 days in every month of one calendar year.", .annual, .legendary, 12, "steady months", "🔁"),
        b("year_was_yours", "The Year Was Yours", "Complete a full calendar year of browsing activity (every month of a year that has ended).", .annual, .legendary, 1, "years", "👑"),
        b("from_beginning", "Here from the Beginning", "Use Hydrogen for 365 days.", .annual, .legendary, 365, "days", "⚓"),
        b("remember_year", "Remember This Year", "Open Hydrogen Annual for the first time.", .annual, .common, 1, "recaps", "🎞️"),
        b("every_week", "Every Week Counts", "Open 40 weekly recaps in a calendar year.", .annual, .epic, 40, "weekly recaps", "✅"),
    ]
    static func byId(_ id: String) -> BadgeDef? { catalogue.first { $0.id == id } }

    static func context(_ d: RecapData, now: Int64, today: Date) -> AchievementContext {
        var c = AchievementContext()
        let parsed: [(Date, DayAgg)] = d.days.compactMap { k, v in Cal.date(k).map { ($0, v) } }
        let active = parsed.filter { $0.1.pages > 0 }
        let dates = active.map { $0.0 }
        var cats = Set<String>(); var hostDays: [String: Set<String>] = [:]
        for (dt, a) in active {
            c.pages += a.pages; c.sessions += a.sessions; c.nightSessions += a.nightSessions; c.morningSessions += a.morningSessions; c.peakTabs = max(c.peakTabs, a.peakTabs)
            cats.formUnion(a.categories.keys); for h in a.hosts.keys { hostDays[h, default: []].insert(Cal.key(dt)) }
        }
        for (_, a) in parsed { c.bookmarks += a.bookmarks; c.searches += a.searches; c.downloads += a.downloads; c.longSessions += a.longSessions }
        cats.remove(SiteCategories.other)
        c.uniqueSites = d.firstSeen.count; c.categories = cats.count
        c.countries = Set(d.firstSeen.keys.compactMap { SiteCategories.countryOf($0) }).count
        c.bestStreak = RecapEngine.longestStreak(dates); c.activeDays = Set(dates.map { Cal.key($0) }).count
        var monthsByYear: [Int: Set<Int>] = [:]; var daysByYM: [Int: [Int: Set<String>]] = [:]
        for dt in dates { let y = Cal.year(dt), m = Cal.month(dt); monthsByYear[y, default: []].insert(m); daysByYM[y, default: [:]][m, default: []].insert(Cal.key(dt)) }
        c.monthsInBestYear = monthsByYear.values.map { $0.count }.max() ?? 0
        c.steadyYear = daysByYM.values.map { $0.values.filter { $0.count >= 10 }.count }.max() ?? 0
        c.completedYear = monthsByYear.filter { $0.key < Cal.year(today) && $0.value.count == 12 }.count
        var perWeek: [String: Int] = [:]
        for k in d.firstSeen.values { if let dt = Cal.date(k) { perWeek[Cal.key(Cal.weekStart(of: dt)), default: 0] += 1 } }
        c.bestNewInWeek = perWeek.values.max() ?? 0
        c.littleKnownRevisited = hostDays.filter { $0.value.count >= 2 && SiteCategories.isLittleKnown($0.key) }.count
        c.firstWeekOfYear = dates.contains { Cal.month($0) == 1 && Cal.cal.component(.day, from: $0) <= 7 } ? 1 : 0
        if d.firstUse > 0 { c.daysSinceFirstUse = max(0, Cal.dayDiff(Date(timeIntervalSince1970: Double(d.firstUse) / 1000), today)) }
        c.annualOpened = d.annualOpened.count; c.bestWeeklyOpenedInYear = d.weeklyOpened.values.map { $0.count }.max() ?? 0
        return c
    }

    static func progress(_ id: String, _ c: AchievementContext) -> Int {
        switch id {
        case "hello_internet", "journey_begins", "familiar_face", "thousand_stories": return c.pages
        case "hundred_journeys", "long_journey", "thousand_adventures": return c.sessions
        case "one_more_thing", "curious_one", "no_stone": return c.uniqueSites
        case "off_beaten_path": return c.bestNewInWeek
        case "little_known": return c.littleKnownRevisited
        case "world_of_interests": return c.categories
        case "world_homepage": return c.countries
        case "after_dark": return c.nightSessions
        case "first_light": return c.morningSessions
        case "room_for_one", "mind_full_tabs": return c.peakTabs
        case "saved_later", "keeper_knowledge": return c.bookmarks
        case "answer_seeker": return c.searches
        case "worth_keeping": return c.downloads
        case "rabbit_hole": return c.longSessions
        case "three_days", "week_wonder", "here_all_month": return c.bestStreak
        case "always_exploring": return c.activeDays
        case "every_chapter": return c.monthsInBestYear
        case "new_chapter": return c.firstWeekOfYear
        case "twelve_months": return c.steadyYear
        case "year_was_yours": return c.completedYear
        case "from_beginning": return c.daysSinceFirstUse
        case "remember_year": return c.annualOpened
        case "every_week": return c.bestWeeklyOpenedInYear
        default: return 0
        }
    }

    static func statuses(_ d: RecapData, now: Int64, today: Date) -> [BadgeStatus] {
        let c = context(d, now: now, today: today)
        return catalogue.map { def in let at = d.unlocked[def.id]; let p = progress(def.id, c); return BadgeStatus(def: def, progress: at != nil ? max(def.target, p) : p, unlockedAt: at) }
    }
    /// A badge is awarded once, ever.
    static func unlockNew(_ d: inout RecapData, nowMs now: Int64, today: Date) -> [BadgeDef] {
        let c = context(d, now: now, today: today)
        let fresh = catalogue.filter { d.unlocked[$0.id] == nil && progress($0.id, c) >= $0.target }
        for f in fresh { d.unlocked[f.id] = now }
        return fresh
    }
    static func completion(_ s: [BadgeStatus]) -> Int { s.isEmpty ? 0 : (s.filter { $0.unlocked }.count * 100) / s.count }
}
