import SwiftUI

// MARK: - Content (TEST EDITION: refreshed by hand with each release, no live news feed yet)

private struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

private let editionNote = "Edition of 18 December 2026. Headlines are refreshed with each app update; the other sections are older."

private let stories: [Story] = [
    Story(group: "TOP STORIES", section: "MIDDLE EAST", headline: "Iran strikes eight ships in the Strait of Hormuz in a single day",
        summary: "Six were tankers; Iran says attacks will continue until the US agrees to a deal that ends the war, per a roundup of Thursday's events.", source: "Havana Times", url: "https://havanatimes.org/news/international-news-briefs-for-friday-december-18-2026/"),
    Story(group: "TOP STORIES", section: "LEBANON", headline: "UN Security Council sets out UNIFIL peacekeepers' withdrawal from Lebanon during 2027",
        summary: "The 15-member council voted for terms proposed by France after talks with the US and others, ending nearly five decades of the mission.", source: "Reuters via Yahoo News", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-18th-170026246.html"),
    Story(group: "TOP STORIES", section: "US POLITICS", headline: "Congress overrides Trump's veto of the Epstein files bill",
        summary: "The Senate vote was 98-1; the Justice Department says it will ask courts to block enforcement.", source: "Anadolu Agency", url: "https://aa.com.tr/en/world/morning-briefing-dec-18-2026/4163354"),
    Story(group: "TOP STORIES", section: "JAPAN", headline: "Japan says it will prepare military, industry and society for prolonged conflict",
        summary: "A new national security strategy calls for spending above ¥66.3 trillion over five years, drawing lessons from the war in Ukraine.", source: "Reuters via Yahoo News", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-18th-110015430.html"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Ukrainian missiles strike the bridge linking occupied Crimea to Russia",
        summary: "The Crimean Bridge was targeted again, with three people reported killed in a strike on occupied territory.", source: "Morning Star / Euronews", url: "https://morningstaronline.co.uk/article/world-brief-december-18"),
    Story(group: "TOP STORIES", section: "EUROPE", headline: "Hungary lifts its veto on Ukraine's EU accession",
        summary: "Euronews analysis says Moldova may be the real winner of the move.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/18/latest-news-bulletin-december-18th-2026-evening"),
    Story(group: "TOP STORIES", section: "PHILIPPINES", headline: "Philippine Senate convicts Vice President Sara Duterte in impeachment trial",
        summary: "The case concerned unexplained wealth.", source: "Anadolu Agency", url: "https://aa.com.tr/en/world/morning-briefing-dec-18-2026/4163354"),
    Story(group: "TOP STORIES", section: "MIGRATION", headline: "At least 15 die in refugee shipwreck off an Italian island",
        summary: "Deaths in the central Mediterranean have reached 1,180 so far in 2026.", source: "Morning Star", url: "https://morningstaronline.co.uk/article/world-brief-december-18"),
    Story(group: "TECHNOLOGY", section: "SOCIAL MEDIA", headline: "Instagram, Facebook, WhatsApp and Meta's AI agent Muse hit by outage",
          summary: "Thousands of US users reported problems; Meta said it was working to restore service as quickly as possible.", source: "Reuters", url: "https://www.reuters.com/technology/"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "South Korea unveils free, government-backed AI service",
          summary: "The service becomes available to the public from Tuesday.", source: "Reuters", url: "https://www.reuters.com/technology/"),
    Story(group: "SCIENCE", section: "PHYSICS", headline: "Physicists find strongest evidence yet for an exceptionally rare Higgs boson decay",
          summary: "The result could help explain how fundamental particles acquire mass.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/matter_energy/physics/"),
    Story(group: "SCIENCE", section: "SPACE", headline: "NASA's Roman Space Telescope captures a billion-pixel panorama of the Carina Nebula",
          summary: "The image reveals more than 2 million stars.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "Rescuers capture elusive tiger after eight-day search in southern India",
          summary: "Wildlife officials had darted the escaped animal earlier but it evaded capture.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/14/latest-news-bulletin-december-14th-2026-morning"),
    Story(group: "NATURE", section: "CONSERVATION", headline: "Benin outperforms nearly all industrialized nations on new Nature Index",
          summary: "The West African country ranks far higher than its income level would suggest.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/benin-outperforms-nearly-all-industrialized-nations-on-new-nature-index/"),
]

private let tickers: [(String, String)] = [("META", "Meta"), ("AAPL", "Apple"), ("AMZN", "Amazon"), ("NFLX", "Netflix"),
                                           ("GOOGL", "Alphabet"), ("MSFT", "Microsoft"), ("NVDA", "Nvidia"), ("TSLA", "Tesla")]
/// (code, label). TMN is derived: 1 Toman = 10 Rials, so USD→Toman = USD→Rial ÷ 10.
private let rateRows: [(String, String)] = [("IRR", "Iranian Rial (IRR)"), ("TMN", "Iranian Toman (1 Toman = 10 Rials)"), ("SAR", "Saudi Riyal (SAR)"),
    ("PKR", "Pakistani Rupee (PKR)"), ("CNY", "Chinese Yuan (CNY)"), ("EUR", "Euro (EUR)"), ("INR", "Indian Rupee (INR)"), ("GBP", "British Pound (GBP)")]
private let prayerSchools = ["Hanafi", "Shafi'i", "Jafariya"]
private let prayerCities = ["Lahore", "Karachi", "Islamabad", "Peshawar", "Quetta"]
private let prayerNames = ["Fajr", "Sunrise", "Zuhr", "Asr", "Maghrib", "Isha"]
private let dawnPrayers = "https://www.dawn.com/prayers-timings"

// MARK: - Data

private struct Quote: Identifiable { var id: String { symbol }; let symbol, name: String; let price, change, pct: Double }
private struct Markets {
    var quotes: [Quote] = []; var rates: [String: Double] = [:]; var quoteError: String?; var rateError: String?
    /// school → city → six times (Fajr, Sunrise, Zuhr, Asr, Maghrib, Isha), exactly as Dawn prints them.
    var prayers: [String: [String: [String]]] = [:]; var prayerError: String?
}

private func plistKey(_ name: String) -> String {
    let v = (Bundle.main.object(forInfoDictionaryKey: name) as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return v.hasPrefix("$(") ? "" : v
}

private struct RateLimited: Error {}

/// What the reader sees instead of an error number.
private func friendly(_ e: Error, _ what: String) -> String {
    e is RateLimited ? "Too many requests, check later." : "\(what) unavailable right now."
}

private func fetchJSON(_ url: String) async throws -> [String: Any] {
    guard let u = URL(string: url) else { throw URLError(.badURL) }
    var r = URLRequest(url: u); r.timeoutInterval = 20
    let (data, resp) = try await URLSession.shared.data(for: r)
    if let h = resp as? HTTPURLResponse, !(200...299).contains(h.statusCode) { throw h.statusCode == 429 ? RateLimited() : URLError(.badServerResponse) }
    return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
}

private var cachedMarkets: (at: Date, custom: [String], markets: Markets)?

private func currencyLabel(_ code: String) -> String {
    if let n = Locale(identifier: "en_US").localizedString(forCurrencyCode: code), n != code { return "\(n) (\(code))" }
    return code
}

private func loadMarkets(custom: [String]) async -> Markets {
    if let c = cachedMarkets, c.custom == custom, Date().timeIntervalSince(c.at) < 300 { return c.markets }
    var m = Markets()
    let td = plistKey("TWELVE_DATA_API_KEY")
    if td.isEmpty { m.quoteError = "Market data isn't set up in this build." }
    else {
        do {
            let syms = tickers.map { $0.0 }.joined(separator: ",")
            let root = try await fetchJSON("https://api.twelvedata.com/quote?symbol=\(syms)&apikey=\(td)")
            if (root["status"] as? String) == "error" { throw (root["code"] as? Int) == 429 ? RateLimited() : URLError(.cannotParseResponse) }
            m.quotes = tickers.compactMap { sym, name in
                guard let o = root[sym] as? [String: Any], (o["status"] as? String) != "error",
                      let close = Double(o["close"] as? String ?? "") else { return nil }
                return Quote(symbol: sym, name: name, price: close, change: Double(o["change"] as? String ?? "") ?? 0, pct: Double(o["percent_change"] as? String ?? "") ?? 0)
            }
            if m.quotes.isEmpty { m.quoteError = "No quotes returned." }
        } catch { m.quoteError = friendly(error, "Market data") }
    }
    let fx = plistKey("FX_API_KEY")
    if fx.isEmpty { m.rateError = "Exchange rates aren't set up in this build." }
    else {
        do {
            let root = try await fetchJSON("https://v6.exchangerate-api.com/v6/\(fx)/latest/USD")
            if (root["error-type"] as? String)?.contains("quota") == true { throw RateLimited() }
            guard (root["result"] as? String) == "success", let cr = root["conversion_rates"] as? [String: Any] else { throw URLError(.cannotParseResponse) }
            for c in ["IRR", "SAR", "PKR", "CNY", "EUR", "INR", "GBP"] + custom { if let v = cr[c] as? Double { m.rates[c] = v } }
            if let irr = m.rates["IRR"] { m.rates["TMN"] = irr / 10 } // 1 Toman = 10 Rials
        } catch { m.rateError = friendly(error, "Exchange rates") }
    }
    // Prayer times: Dawn's page has three tables in a fixed order (Jafariya, Hanafi, Shafi'i).
    do {
        guard let u = URL(string: dawnPrayers) else { throw URLError(.badURL) }
        var r = URLRequest(url: u); r.timeoutInterval = 20
        r.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) Hydrogen", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: r)
        let html = String(decoding: data, as: UTF8.self)
        let tables = matches(html, "<table.*?</table>")
        guard tables.count >= 3 else { throw URLError(.cannotParseResponse) }
        func parse(_ t: String) -> [String: [String]] {
            var out: [String: [String]] = [:]
            for row in matches(t, "<tr.*?</tr>") {
                let cells = matches(row, "<t[dh][^>]*>(.*?)</t[dh]>", group: 1).map {
                    $0.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression).replacingOccurrences(of: "&nbsp;", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if cells.count >= 7, cells[0] != "City" { out[cells[0]] = Array(cells[1...6]) }
            }
            return out
        }
        for (i, name) in ["Jafariya", "Hanafi", "Shafi'i"].enumerated() { let p = parse(tables[i]); if !p.isEmpty { m.prayers[name] = p } }
        if m.prayers.isEmpty { throw URLError(.cannotParseResponse) }
    } catch { m.prayerError = friendly(error, "Prayer times") }
    if !m.quotes.isEmpty && !m.rates.isEmpty { cachedMarkets = (Date(), custom, m) }
    return m
}

private func matches(_ text: String, _ pattern: String, group: Int = 0) -> [String] {
    guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else { return [] }
    let ns = text as NSString
    return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: group)) }
}

// MARK: - Popup + paper

private let paper = Color(red: 0.95, green: 0.925, blue: 0.855)
private let ink = Color(red: 0.11, green: 0.10, blue: 0.086)
private let upColor = Color(red: 0.18, green: 0.35, blue: 0.18)
private let downColor = Color(red: 0.55, green: 0.165, blue: 0.12)

extension View {
    /// First time Home is shown each day, pops up "Daily Business News"; tapping it opens the paper.
    func dailyBusinessNews(paperOpen: Binding<Bool>, onOpenLink: @escaping (String) -> Void = { _ in }) -> some View { modifier(DailyNewsModifier(paperOpen: paperOpen, onOpenLink: onOpenLink)) }
}

private struct DailyNewsModifier: ViewModifier {
    @Binding var paperOpen: Bool
    let onOpenLink: (String) -> Void
    @AppStorage("dailyNewsLastShown") private var lastShown = ""
    @AppStorage("dailyNewsPopupEnabled") private var popupEnabled = true
    @AppStorage("dailyNewsPaperEnabled") private var paperEnabled = true
    @State private var popup = false

    private static func today() -> String { ISO8601DateFormatter().string(from: Date()).prefix(10).description }

    func body(content: Content) -> some View {
        content
            .onAppear { if paperEnabled && popupEnabled && lastShown != Self.today() { lastShown = Self.today(); popup = true } }
            .overlay {
                if popup && popupEnabled && paperEnabled {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { popup = false }
                        VStack(spacing: 8) {
                            Text("📰").font(.system(size: 36))
                            Text("Daily Business News").font(.system(.title, design: .serif).bold()).foregroundColor(ink).multilineTextAlignment(.center)
                            Rectangle().fill(ink).frame(height: 1)
                            Text("Good morning. Today's top stories, the US markets and the dollar are ready.")
                                .font(.system(.subheadline, design: .serif)).foregroundColor(ink).multilineTextAlignment(.center)
                            Text("TAP TO READ TODAY'S EDITION").font(.system(.caption, design: .serif).bold()).foregroundColor(paper)
                                .padding(.horizontal, 14).padding(.vertical, 8).background(ink).padding(.top, 6)
                            Button("Not now") { popup = false }.font(.system(.footnote, design: .serif)).foregroundColor(ink.opacity(0.7))
                        }
                        .padding(22).frame(maxWidth: 340).background(paper)
                        .overlay(Rectangle().stroke(ink, lineWidth: 2))
                        .onTapGesture { popup = false; paperOpen = true }
                    }
                }
            }
            .fullScreenCover(isPresented: Binding(get: { paperOpen && paperEnabled }, set: { paperOpen = $0 })) { NewsPaperView(onClose: { paperOpen = false }, onOpenLink: { url in paperOpen = false; onOpenLink(url) }) }
    }
}

private struct SectionBar: View {
    let title: String
    var body: some View {
        Text(title).font(.system(.footnote, design: .serif).bold()).tracking(3).foregroundColor(paper)
            .frame(maxWidth: .infinity).padding(.vertical, 4).background(ink).padding(.top, 14).padding(.bottom, 4)
    }
}

private struct NewsPaperView: View {
    let onClose: () -> Void
    let onOpenLink: (String) -> Void
    @State private var markets: Markets?
    @State private var school = "Hanafi"
    @State private var city = "Lahore"
    @AppStorage("dailyNewsCurrencies") private var customCsv = ""
    private var custom: [String] { customCsv.split(separator: ",").map(String.init).filter { $0.count == 3 } }

    private var dateLine: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "EEEE, MMMM d, yyyy"; return f.string(from: Date())
    }
    private func rule(_ thick: Bool) -> some View {
        VStack(spacing: 2) { Rectangle().fill(ink).frame(height: thick ? 3 : 1); if thick { Rectangle().fill(ink).frame(height: 1) } }.padding(.vertical, 5)
    }
    private func chips(_ options: [String], selected: String, _ pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { o in
                    Button { pick(o) } label: {
                        Text(o).font(.system(.caption, design: .serif).bold()).foregroundColor(o == selected ? paper : ink)
                            .padding(.horizontal, 12).padding(.vertical, 6).background(o == selected ? ink : Color.clear).overlay(Rectangle().stroke(ink, lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private func note(_ s: String) -> some View { Text(s).font(.system(.callout, design: .serif).italic()).foregroundColor(ink) }

    var body: some View {
        ZStack { paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { Text("Vol. I · Test Edition").font(.system(.caption2, design: .serif).italic()); Spacer()
                        Button("✕ Close", action: onClose).font(.system(.callout, design: .serif)) }.foregroundColor(ink)
                    Text("The Hydrogen Daily").font(.system(size: 30, weight: .black, design: .serif)).foregroundColor(ink)
                        .frame(maxWidth: .infinity).minimumScaleFactor(0.5).lineLimit(1)
                    Text("DAILY BUSINESS NEWS").font(.system(.caption, design: .serif)).tracking(4).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(true)
                    Text(dateLine).font(.system(.caption, design: .serif)).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(false)

                    ForEach(["TOP STORIES", "TECHNOLOGY", "SCIENCE", "NATURE"], id: \.self) { group in
                        let list = stories.filter { $0.group == group }
                        SectionBar(title: group)
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, st in
                            Button { onOpenLink(st.url) } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(st.section).font(.system(size: 10, weight: .bold, design: .serif)).tracking(2).foregroundColor(downColor)
                                    Text(st.headline).font(.system(size: (group == "TOP STORIES" && i == 0) ? 24 : 18, weight: .bold, design: .serif)).foregroundColor(ink)
                                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Text(st.summary).font(.system(.subheadline, design: .serif)).foregroundColor(ink).multilineTextAlignment(.leading).padding(.top, 3)
                                    Text("Read at \(st.source) ›").font(.system(size: 12, weight: .bold, design: .serif).italic()).foregroundColor(downColor).padding(.top, 2)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                            if i < list.count - 1 { rule(false) }
                        }
                    }

                    SectionBar(title: "US STOCK EXCHANGE")
                    Text("FAANG & OTHERS").font(.system(size: 11, weight: .bold, design: .serif)).tracking(2).foregroundColor(ink).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 6)
                    if let m = markets {
                        if m.quotes.isEmpty { note(m.quoteError ?? "Market data unavailable.") }
                        else {
                            ForEach(m.quotes) { q in
                                HStack {
                                    VStack(alignment: .leading) { Text(q.symbol).font(.system(.callout, design: .serif).bold()); Text(q.name).font(.system(size: 11, design: .serif)).opacity(0.7) }
                                    Spacer()
                                    Text(String(format: "$%.2f", q.price)).font(.system(.callout, design: .monospaced)).padding(.trailing, 12)
                                    Text((q.change >= 0 ? "▲ " : "▼ ") + String(format: "%+.2f%%", q.pct)).font(.system(.footnote, design: .monospaced).bold())
                                        .foregroundColor(q.change >= 0 ? upColor : downColor)
                                }.foregroundColor(ink).padding(.vertical, 3)
                                Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
                            }
                            Text("Latest quotes from Twelve Data; may be delayed.").font(.system(size: 10, design: .serif).italic()).foregroundColor(ink.opacity(0.7)).padding(.top, 4)
                        }
                    } else { note("Setting the type…") }

                    SectionBar(title: "EXCHANGE RATE")
                    Text("1 USD buys you…").font(.system(size: 13, weight: .bold, design: .serif).italic()).foregroundColor(ink).frame(maxWidth: .infinity, alignment: .center).padding(.bottom, 6)
                    if let m = markets {
                        if m.rates.isEmpty { note(m.rateError ?? "Exchange rates unavailable.") }
                        else {
                            ForEach(rateRows + custom.filter { c in !rateRows.contains { $0.0 == c } }.map { ($0, currencyLabel($0)) }, id: \.0) { code, label in
                                if let r = m.rates[code] {
                                    VStack(spacing: 0) {
                                        HStack { Text(label).font(.system(.footnote, design: .serif).bold()); Spacer()
                                            Text(String(format: r >= 1000 ? "%.0f" : (r >= 100 ? "%.2f" : "%.4f"), r)).font(.system(.callout, design: .monospaced)) }.padding(.vertical, 3)
                                        Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
                                    }.foregroundColor(ink)
                                }
                            }
                            Text("Iranian figures follow the rates provider; the open-market rate in Iran can differ.").font(.system(size: 10, design: .serif).italic()).foregroundColor(ink.opacity(0.7)).padding(.top, 4)
                        }
                    } else { note("Setting the type…") }

                    SectionBar(title: "ISLAMIC PRAYER TIMINGS")
                    if let m = markets {
                        if m.prayers.isEmpty { note(m.prayerError ?? "Prayer times unavailable.") }
                        else {
                            chips(prayerSchools.filter { m.prayers[$0] != nil }, selected: school) { school = $0 }
                            chips(prayerCities, selected: city) { city = $0 }.padding(.top, 6)
                            if let times = m.prayers[school]?[city] ?? m.prayers[school]?.values.first {
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                                    ForEach(Array(prayerNames.enumerated()), id: \.offset) { i, n in
                                        VStack(spacing: 2) {
                                            Text(n.uppercased()).font(.system(size: 10, weight: .bold, design: .serif)).tracking(2).foregroundColor(downColor)
                                            Text(times[i]).font(.system(.callout, design: .serif).bold()).foregroundColor(ink)
                                        }
                                    }
                                }.padding(.top, 10)
                            } else { note("No timings for this selection.") }
                            Button { onOpenLink(dawnPrayers) } label: {
                                Text("Prayer Timings from Dawn Newspaper Pakistan").font(.system(size: 11, weight: .bold, design: .serif).italic()).foregroundColor(downColor).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                            }.buttonStyle(.plain).padding(.top, 8)
                        }
                    } else { note("Setting the type…") }

                    rule(true).padding(.top, 14)
                    Text(editionNote).font(.system(size: 10, design: .serif).italic()).foregroundColor(ink.opacity(0.7)).frame(maxWidth: .infinity)
                }.padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: 720)
            }
        }
        .task(id: customCsv) { markets = nil; markets = await loadMarkets(custom: custom) }
    }
}


// MARK: - Settings → Daily Hydrogen

struct DailyHydrogenSettingsView: View {
    @AppStorage("dailyNewsPopupEnabled") private var popupEnabled = true
    @AppStorage("dailyNewsPaperEnabled") private var paperEnabled = true
    @AppStorage("dailyNewsCurrencies") private var customCsv = ""
    @State private var code = ""

    private var list: [String] { customCsv.split(separator: ",").map(String.init).filter { $0.count == 3 } }
    private var known: Bool { code.count == 3 && Locale.commonISOCurrencyCodes.contains(code) }

    var body: some View {
        Form {
            Section {
                Toggle("Daily Hydrogen pop-up", isOn: $popupEnabled).disabled(!paperEnabled)
                Text("Show the “Daily Business News” pop-up the first time you open Home each day.").font(.footnote).foregroundColor(.secondary)
            }
            Section {
                Toggle("Daily Hydrogen newspaper", isOn: $paperEnabled)
                Text("Turn this off to remove the newspaper completely: no pop-up and no button on Home.").font(.footnote).foregroundColor(.secondary)
            }
            Section("Custom currency") {
                Text("Add any 3-letter currency code (for example AED, JPY or TRY) to the exchange-rate list in the paper.").font(.footnote).foregroundColor(.secondary)
                HStack {
                    TextField("Currency code", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .onChange(of: code) { v in code = String(v.uppercased().filter { $0.isLetter }.prefix(3)) }
                    Button("Add") {
                        if known && !list.contains(code) { customCsv = (list + [code]).joined(separator: ",") }
                        code = ""
                    }.disabled(!known)
                }
                if code.count == 3 && !known { Text("That isn't a recognised currency code.").font(.footnote).foregroundColor(.secondary) }
                ForEach(list, id: \.self) { c in
                    HStack { Text(currencyLabel(c)); Spacer()
                        Button("Remove", role: .destructive) { customCsv = list.filter { $0 != c }.joined(separator: ",") }.buttonStyle(.borderless) }
                }
            }
        }
        .navigationTitle("Daily Hydrogen")
    }
}
