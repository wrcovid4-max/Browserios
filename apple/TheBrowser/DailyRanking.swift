import Foundation

/// Orders Daily Hydrogen by topic (the same rules as on Android): the person's own order, or what they open most.
/// The counts stay on this device.
enum DailyRanking {
    static let defaultOrder = ["Politics", "Cyber Crime", "Economy", "Technology", "Science", "Nature", "Sport"]
    static let companyTargets = ["Wikipedia", "Website", "X", "Instagram", "Google Search"]
    /// Opens needed before reading habits change the order, so one tap doesn't reshuffle the paper.
    static let minOpens = 3

    private static let economy: Set<String> = ["ECONOMY", "ENERGY", "MARKETS", "BUSINESS", "TRADE", "OIL", "FINANCE"]
    private static let sport: Set<String> = ["SPORT", "SPORTS", "CRICKET", "FOOTBALL", "TENNIS", "HOCKEY"]

    static func topic(group: String, section: String) -> String {
        let g = group.uppercased(), s = section.uppercased()
        if g == "CYBER CRIME" { return "Cyber Crime" }
        if g.hasPrefix("TECH") { return "Technology" }
        if g == "SCIENCE" { return "Science" }
        if g == "NATURE" { return "Nature" }
        if g.hasPrefix("SPORT") || sport.contains(s) { return "Sport" }
        return economy.contains(s) ? "Economy" : "Politics"
    }

    /// A saved order with unknown names dropped and missing topics added at the end.
    static func clean(_ saved: String) -> [String] {
        var seen = Set<String>()
        var kept = saved.split(separator: ",").map(String.init).filter(defaultOrder.contains)
        if !kept.isEmpty && !kept.contains("Cyber Crime") { kept.insert("Cyber Crime", at: 1) } // saved before the section existed
        return (kept + defaultOrder).filter { seen.insert($0).inserted }
    }

    static func opens(_ saved: String) -> [String: Int] {
        var out: [String: Int] = [:]
        for pair in saved.split(separator: ",") {
            let p = pair.split(separator: ":")
            if p.count == 2, let n = Int(p[1]) { out[String(p[0])] = n }
        }
        return out
    }

    static func adding(_ topic: String, to saved: String) -> String {
        var o = opens(saved); o[topic, default: 0] += 1
        return o.map { "\($0.key):\($0.value)" }.sorted().joined(separator: ",")
    }

    /// Most-opened topics first; ties keep the person's own order.
    static func effectiveOrder(own: [String], opens: [String: Int], learn: Bool) -> [String] {
        guard learn, opens.values.reduce(0, +) >= minOpens else { return own }
        return own.enumerated().sorted { a, b in
            let x = opens[a.element] ?? 0, y = opens[b.element] ?? 0
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    static func move(_ order: [String], _ topic: String, by: Int) -> [String] {
        guard let from = order.firstIndex(of: topic) else { return order }
        var out = order
        out.remove(at: from)
        out.insert(topic, at: min(max(from + by, 0), out.count))
        return out
    }

    /// ticker → Wikipedia article, official website, X name, Instagram name.
    private static let companies: [String: [String]] = [
        "META": ["Meta_Platforms", "https://www.meta.com", "Meta", "meta"],
        "AAPL": ["Apple_Inc.", "https://www.apple.com", "Apple", "apple"],
        "AMZN": ["Amazon_(company)", "https://www.amazon.com", "amazon", "amazon"],
        "NFLX": ["Netflix", "https://www.netflix.com", "netflix", "netflix"],
        "GOOGL": ["Alphabet_Inc.", "https://abc.xyz", "Google", "google"],
        "MSFT": ["Microsoft", "https://www.microsoft.com", "Microsoft", "microsoft"],
        "NVDA": ["Nvidia", "https://www.nvidia.com", "nvidia", "nvidia"],
        "TSLA": ["Tesla,_Inc.", "https://www.tesla.com", "Tesla", "teslamotors"],
    ]

    static func companyURL(_ symbol: String, target: String) -> String? {
        guard let c = companies[symbol] else { return nil }
        switch target {
        case "Website": return c[1]
        case "Google Search": return "https://www.google.com/search?q=%24\(symbol)"
        case "X": return "https://x.com/\(c[2])"
        case "Instagram": return "https://www.instagram.com/\(c[3])/"
        default: return "https://en.wikipedia.org/wiki/\(c[0])"
        }
    }
}
