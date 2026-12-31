import SwiftUI
#if os(iOS)
import Translation
#endif

// MARK: - Content (TEST EDITION: refreshed by hand with each release, no live news feed yet)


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
    if td.isEmpty {
        var last: Error = URLError(.cannotParseResponse)
        for (sym, name) in tickers {
            do {
                let root = try await fetchJSON("https://query1.finance.yahoo.com/v8/finance/chart/\(sym)?range=1d&interval=1d")
                guard let meta = ((root["chart"] as? [String: Any])?["result"] as? [[String: Any]])?.first?["meta"] as? [String: Any],
                      let price = meta["regularMarketPrice"] as? Double, let prev = meta["chartPreviousClose"] as? Double, prev != 0 else { continue }
                m.quotes.append(Quote(symbol: sym, name: name, price: price, change: price - prev, pct: (price - prev) / prev * 100))
            } catch { last = error }
        }
        if m.quotes.isEmpty { m.quoteError = friendly(last, "Market data") }
    }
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
    do {
            let root = try await fetchJSON(fx.isEmpty ? "https://open.er-api.com/v6/latest/USD" : "https://v6.exchangerate-api.com/v6/\(fx)/latest/USD")
            if (root["error-type"] as? String)?.contains("quota") == true { throw RateLimited() }
            guard (root["result"] as? String) == "success", let cr = root[fx.isEmpty ? "rates" : "conversion_rates"] as? [String: Any] else { throw URLError(.cannotParseResponse) }
            for c in ["IRR", "SAR", "PKR", "CNY", "EUR", "INR", "GBP"] + custom { if let v = cr[c] as? Double { m.rates[c] = v } }
            if let irr = m.rates["IRR"] { m.rates["TMN"] = irr / 10 } // 1 Toman = 10 Rials
        } catch { m.rateError = friendly(error, "Exchange rates") }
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

private var paper: Color { PaperLook.current.paper }
private var ink: Color { PaperLook.current.ink }
private var upColor: Color { PaperLook.current.up }
private var downColor: Color { PaperLook.current.down }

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
            // Keep a copy of this release's edition, so it can still be read after the next update replaces it.
            .onAppear { EditionStore.save() }
            .onAppear { if paperEnabled && popupEnabled && lastShown != Self.today() { lastShown = Self.today(); popup = true } }
            .overlay {
                if popup && popupEnabled && paperEnabled {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { popup = false }
                        VStack(spacing: 8) {
                            Text("📰").font(.system(size: 36))
                            Text("Daily Business News").font(PaperLook.font(.title).bold()).foregroundColor(ink).multilineTextAlignment(.center)
                            Rectangle().fill(ink).frame(height: 1)
                            Text("Good morning. Today's top stories, the US markets and the dollar are ready.")
                                .font(PaperLook.font(.subheadline)).foregroundColor(ink).multilineTextAlignment(.center)
                            Text("TAP TO READ TODAY'S EDITION").font(PaperLook.font(.caption).bold()).foregroundColor(paper)
                                .padding(.horizontal, 14).padding(.vertical, 8).background(ink).padding(.top, 6)
                            Button("Not now") { popup = false }.font(PaperLook.font(.footnote)).foregroundColor(ink.opacity(0.7))
                        }
                        .padding(22).frame(maxWidth: 340).background(paper)
                        .overlay(Rectangle().stroke(ink, lineWidth: 2))
                        .onTapGesture { popup = false; paperOpen = true }
                    }
                    .fontDesign(nil)
                }
            }
            .fullScreenCover(isPresented: Binding(get: { paperOpen && paperEnabled }, set: { paperOpen = $0 })) { NewsPaperView(onClose: { paperOpen = false }, onOpenLink: { url in paperOpen = false; onOpenLink(url) }) }
    }
}

private struct SectionBar: View {
    let title: String
    var body: some View {
        Text(title).font(PaperLook.font(.footnote).bold()).tracking(3).foregroundColor(paper)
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
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "EEEE, MMMM d, yyyy"; return f.string(from: chosen == 0 ? Date() : edition.day)
    }
    private func rule(_ thick: Bool) -> some View {
        VStack(spacing: 2) { Rectangle().fill(ink).frame(height: thick ? 3 : 1); if thick { Rectangle().fill(ink).frame(height: 1) } }.padding(.vertical, 5)
    }
    private func chips(_ options: [String], selected: String, _ pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { o in
                    Button { pick(o) } label: {
                        Text(o).font(PaperLook.font(.caption).bold()).foregroundColor(o == selected ? paper : ink)
                            .padding(.horizontal, 12).padding(.vertical, 6).background(o == selected ? ink : Color.clear).overlay(Rectangle().stroke(ink, lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private func note(_ s: String) -> some View { Text(s).font(PaperLook.font(.callout).italic()).foregroundColor(ink) }

    @State private var showTranslation = false
    @State private var showCustomise = false
    @AppStorage("paperLook") private var lookName = "Cream"
    @AppStorage("paperFont") private var fontName = "Newspaper"
    @AppStorage("paperSize") private var sizeName = "Normal"
    @AppStorage("paperSyncFont") private var syncFont = false
    @AppStorage(AppFont.key) private var appFont = "default"
    @State private var translateText = ""
    @EnvironmentObject private var store: BrowserStore
    @AppStorage("dailyNewsCompanyTarget") private var companyTarget = "Wikipedia"
    @AppStorage("dailyNewsLearn") private var learn = true
    @AppStorage("dailyNewsTopicOrder") private var topicOrder = ""
    @AppStorage("dailyNewsOpens") private var opens = ""
    // Fixed while the paper is open, so stories never jump under the person's finger.
    @State private var order = DailyRanking.defaultOrder
    /// "All", or the one topic the whole paper is limited to.
    @AppStorage("dailyNewsOnly") private var only = "All"
    @State private var editions = [EditionStore.current]
    @State private var chosen = 0

    private var edition: Edition { editions.indices.contains(chosen) ? editions[chosen] : EditionStore.current }
    private var shown: [Story] { edition.stories.filter { only == "All" || DailyRanking.topic(group: $0.group, section: $0.section) == only } }
    private var editionLabels: [String] {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "d MMM"
        return editions.enumerated().map { $0.offset == 0 ? "Latest" : f.string(from: $0.element.day) }
    }
    private func pickerLabel(_ s: String) -> some View {
        Text(s).font(PaperLook.font(size: 10, weight: .bold)).tracking(2).foregroundColor(downColor).padding(.vertical, 4)
    }

    private func rank(_ s: Story) -> Int { order.firstIndex(of: DailyRanking.topic(group: s.group, section: s.section)) ?? order.count }
    private var groups: [(name: String, list: [Story])] {
        let list = shown
        let names = list.reduce(into: [String]()) { if !$0.contains($1.group) { $0.append($1.group) } }
        let plain = names.map { name in (name: name, list: list.filter { $0.group == name }) }
        if order == DailyRanking.defaultOrder { return plain }
        let sorted = plain.map { g in (name: g.name, list: g.list.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)) }
        return sorted.enumerated().sorted { a, b in (a.element.list.first.map(rank) ?? 99, a.offset) < (b.element.list.first.map(rank) ?? 99, b.offset) }.map(\.element)
    }
    /// Nothing is learnt in a private tab or while history is off.
    private func open(_ s: Story) {
        if learn && !store.state.settings.features.disableHistory && store.activeTab?.isPrivate != true {
            opens = DailyRanking.adding(DailyRanking.topic(group: s.group, section: s.section), to: opens)
        }
        onOpenLink(s.url)
    }

    var body: some View {
        FoldSplit { paperPage } side: {
            List(shown) { story in
                VStack(alignment: .leading) {
                    Text(story.section).font(.caption).foregroundStyle(.secondary)
                    Text(story.headline).font(PaperLook.font(.body))
                }
            }
        }
        .appTranslation(isPresented: $showTranslation, text: translateText)
        .id(lookName + fontName + sizeName + appFont + String(syncFont))
        .fontDesign(nil) // the paper chooses its own typeface
        .sheet(isPresented: $showCustomise) {
            NavigationStack {
                Form { PaperCustomiseSection() }
                    .navigationTitle("Customise")
                    .toolbar { Button("Done", systemImage: "xmark") { showCustomise = false }.tint(.primary) }
            }
        }
    }
    private var paperPage: some View {
        ZStack { paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { Text("Vol. I · Test Edition").font(PaperLook.font(.caption2).italic()); Spacer()
                        Button("Customise") { showCustomise = true }.font(PaperLook.font(.footnote)).tint(.primary)
                        Button("✕ Close", action: onClose).font(PaperLook.font(.callout)) }.foregroundColor(ink)
                    Text("The Hydrogen Daily").font(PaperLook.font(size: 30, weight: .black)).foregroundColor(ink)
                        .frame(maxWidth: .infinity).minimumScaleFactor(0.5).lineLimit(1)
                    Text("DAILY BUSINESS NEWS").font(PaperLook.font(.caption)).tracking(4).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(true)
                    Text(dateLine).font(PaperLook.font(.caption)).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(false)
                    pickerLabel("EDITION")
                    chips(editionLabels, selected: editionLabels.indices.contains(chosen) ? editionLabels[chosen] : "Latest") { chosen = editionLabels.firstIndex(of: $0) ?? 0 }
                    pickerLabel("FILTERS")
                    chips(["All"] + DailyRanking.defaultOrder, selected: only) { only = $0 }
                    if shown.isEmpty { note("No \(only) stories in this edition. Pick another date or topic above.").padding(.vertical, 16) }

                    ForEach(groups, id: \.name) { entry in
                        let group = entry.name, list = entry.list
                        SectionBar(title: group)
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, st in
                            Button { open(st) } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(st.section).font(PaperLook.font(size: 10, weight: .bold)).tracking(2).foregroundColor(downColor)
                                    Text(st.headline).font(PaperLook.font(size: (group == "TOP STORIES" && i == 0) ? 24 : 18, weight: .bold)).foregroundColor(ink)
                                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Text(st.summary).font(PaperLook.font(.subheadline)).foregroundColor(ink).multilineTextAlignment(.leading).padding(.top, 3)
                                    Text("Read at \(st.source) ›").font(PaperLook.font(size: 12, weight: .bold).italic()).foregroundColor(downColor).padding(.top, 2)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain)
                            .contextMenu { Button("Translate", systemImage: "translate") { translateText = st.headline + ". " + st.summary; showTranslation = true } }
                            if i < list.count - 1 { rule(false) }
                        }
                    }

                    SectionBar(title: "US STOCK EXCHANGE")
                    Text("FAANG & OTHERS").font(PaperLook.font(size: 11, weight: .bold)).tracking(2).foregroundColor(ink).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 6)
                    if let m = markets {
                        if m.quotes.isEmpty { note(m.quoteError ?? "Market data unavailable.") }
                        else {
                            ForEach(m.quotes) { q in
                                Button { if let url = DailyRanking.companyURL(q.symbol, target: companyTarget) { onOpenLink(url) } } label: { HStack {
                                    VStack(alignment: .leading) { Text(q.symbol).font(PaperLook.font(.callout).bold()); Text(q.name).font(PaperLook.font(size: 11)).opacity(0.7) }
                                    Spacer()
                                    Text(String(format: "$%.2f", q.price)).font(.system(.callout, design: .monospaced)).padding(.trailing, 12)
                                    Text((q.change >= 0 ? "▲ " : "▼ ") + String(format: "%+.2f%%", q.pct)).font(.system(.footnote, design: .monospaced).bold())
                                        .foregroundColor(q.change >= 0 ? upColor : downColor)
                                }.foregroundColor(ink).padding(.vertical, 3).contentShape(Rectangle()) }.buttonStyle(.plain)
                                Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
                            }
                            Text(plistKey("TWELVE_DATA_API_KEY").isEmpty ? "Latest quotes from Yahoo Finance; may be delayed." : "Latest quotes from Twelve Data; may be delayed.").font(PaperLook.font(size: 10).italic()).foregroundColor(ink.opacity(0.7)).padding(.top, 4)
                        }
                    } else { note("Setting the type…") }

                    SectionBar(title: "EXCHANGE RATE")
                    Text("1 USD buys you…").font(PaperLook.font(size: 13, weight: .bold).italic()).foregroundColor(ink).frame(maxWidth: .infinity, alignment: .center).padding(.bottom, 6)
                    if let m = markets {
                        if m.rates.isEmpty { note(m.rateError ?? "Exchange rates unavailable.") }
                        else {
                            ForEach(rateRows + custom.filter { c in !rateRows.contains { $0.0 == c } }.map { ($0, currencyLabel($0)) }, id: \.0) { code, label in
                                if let r = m.rates[code] {
                                    VStack(spacing: 0) {
                                        HStack { Text(label).font(PaperLook.font(.footnote).bold()); Spacer()
                                            Text(String(format: r >= 1000 ? "%.0f" : (r >= 100 ? "%.2f" : "%.4f"), r)).font(.system(.callout, design: .monospaced)) }.padding(.vertical, 3)
                                        Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
                                    }.foregroundColor(ink)
                                }
                            }
                            Button { onOpenLink("https://www.exchangerate-api.com") } label: { Text("Rates By Exchange Rate API. Iranian figures follow that provider; the open-market rate in Iran can differ.").font(PaperLook.font(size: 10).italic()).foregroundColor(ink.opacity(0.7)).multilineTextAlignment(.leading) }.buttonStyle(.plain).padding(.top, 4)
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
                                            Text(n.uppercased()).font(PaperLook.font(size: 10, weight: .bold)).tracking(2).foregroundColor(downColor)
                                            Text(times[i]).font(PaperLook.font(.callout).bold()).foregroundColor(ink)
                                        }
                                    }
                                }.padding(.top, 10)
                            } else { note("No timings for this selection.") }
                            Button { onOpenLink(dawnPrayers) } label: {
                                Text("Prayer Timings from Dawn Newspaper Pakistan").font(PaperLook.font(size: 11, weight: .bold).italic()).foregroundColor(downColor).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                            }.buttonStyle(.plain).padding(.top, 8)
                        }
                    } else { note("Setting the type…") }

                    rule(true).padding(.top, 14)
                    Text(edition.note).font(PaperLook.font(size: 10).italic()).foregroundColor(ink.opacity(0.7)).frame(maxWidth: .infinity)
                }.padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: 720)
            }
        }
        .onAppear { EditionStore.save(); editions = EditionStore.all(); order = DailyRanking.effectiveOrder(own: DailyRanking.clean(topicOrder), opens: DailyRanking.opens(opens), learn: learn) }
        .task(id: customCsv) { markets = nil; markets = await loadMarkets(custom: custom) }
    }
}


// MARK: - Settings → Daily Hydrogen

struct DailyHydrogenSettingsView: View {
    @AppStorage("dailyNewsPopupEnabled") private var popupEnabled = true
    @AppStorage("dailyNewsPaperEnabled") private var paperEnabled = true
    @AppStorage("dailyNewsCurrencies") private var customCsv = ""
    @State private var code = ""
    @AppStorage("dailyNewsCompanyTarget") private var companyTarget = "Wikipedia"
    @AppStorage("dailyNewsLearn") private var learn = true
    @AppStorage("dailyNewsTopicOrder") private var topicOrder = ""
    @AppStorage("dailyNewsOpens") private var opens = ""
    @AppStorage("dailyNewsOnly") private var only = "All"

    private var list: [String] { customCsv.split(separator: ",").map(String.init).filter { $0.count == 3 } }
    private var known: Bool { code.count == 3 && Locale.commonISOCurrencyCodes.contains(code) }

    var body: some View {
        Form {
            PaperCustomiseSection()
            Section {
                Picker("Filters", selection: $only) { ForEach(["All"] + DailyRanking.defaultOrder, id: \.self) { Text($0) } }
            } footer: { Text("Fill the whole paper with one kind of story, such as only Sport or only Technology. Share prices, exchange rates and prayer times stay in the paper whichever you pick.") }
            Section {
                Picker("Tapping a company opens", selection: $companyTarget) { ForEach(DailyRanking.companyTargets, id: \.self) { Text($0) } }
            } footer: { Text("What opens when you tap a company in the share prices list.") }
            Section {
                Toggle("Show more of what I read", isOn: $learn)
                let shown = DailyRanking.effectiveOrder(own: DailyRanking.clean(topicOrder), opens: DailyRanking.opens(opens), learn: learn)
                ForEach(shown, id: \.self) { topic in
                    HStack {
                        Text(topic)
                        Spacer()
                        // Moving a topic by hand means the person wants their own order, so learning is switched off.
                        ForEach([(-1, "chevron.up", "Move up"), (1, "chevron.down", "Move down")], id: \.0) { by, icon, label in
                            Button { topicOrder = DailyRanking.move(shown, topic, by: by).joined(separator: ","); learn = false } label: { Image(systemName: icon) }
                                .buttonStyle(.borderless).accessibilityLabel("\(label) \(topic)")
                        }
                    }
                }
                if !opens.isEmpty { Button("Forget what I read") { opens = "" } }
            } header: { Text("Story order") } footer: { Text("Hydrogen counts which kind of story you open, on this device only, and moves those higher after a few opens. Moving a topic yourself turns that off.") }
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
