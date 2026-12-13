import SwiftUI

// MARK: - Content (TEST EDITION: refreshed by hand with each release, no live news feed yet)

private struct Story: Identifiable {
    let id = UUID()
    let section: String, headline: String, summary: String, source: String
}

private let editionNote = "Test edition: headlines are placeholders refreshed with each app update."

private let stories: [Story] = [
    Story(section: "WORLD", headline: "Malaysia to convene special ASEAN foreign ministers' meeting on Cambodia–Thailand border tensions",
          summary: "Prime Minister Anwar Ibrahim said Malaysia, as ASEAN chair, will call the session soon.", source: "Nhan Dan"),
    Story(section: "UNITED NATIONS", headline: "Security Council postpones straw poll to choose next UN chief",
          summary: "Friday's secret ballot was delayed at Britain's urging, with about two weeks left to elect a successor to António Guterres.", source: "Reuters"),
    Story(section: "GULF", headline: "Houthi attack on Riyadh tower injures 13",
          summary: "The strike came after the group threatened a landmark in the Saudi capital; the coalition reports further intercepts.", source: "Anadolu Agency"),
    Story(section: "MIDDLE EAST", headline: "Iran courts neighbours as it seeks relief from US blockade and sanctions",
          summary: "Tehran is pressing regional capitals for economic breathing room.", source: "The Boston Globe"),
    Story(section: "UNITED STATES", headline: "Court rules Trump administration unlawfully ended TPS for some 600,000 Venezuelans",
          summary: "The ruling covers one of 14 countries whose protected status was terminated.", source: "Democracy Now"),
]

private let tickers: [(String, String)] = [("META", "Meta"), ("AAPL", "Apple"), ("AMZN", "Amazon"), ("NFLX", "Netflix"),
                                           ("GOOGL", "Alphabet"), ("MSFT", "Microsoft"), ("NVDA", "Nvidia"), ("TSLA", "Tesla")]
private let currencies = ["PKR", "EUR", "GBP", "JPY", "CNY", "INR", "AED", "SAR", "CAD", "AUD"]

// MARK: - Data

private struct Quote: Identifiable { var id: String { symbol }; let symbol, name: String; let price, change, pct: Double }
private struct Markets { var quotes: [Quote] = []; var rates: [(String, Double)] = []; var quoteError: String?; var rateError: String? }

private func plistKey(_ name: String) -> String {
    let v = (Bundle.main.object(forInfoDictionaryKey: name) as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return v.hasPrefix("$(") ? "" : v
}

private func fetchJSON(_ url: String) async throws -> [String: Any] {
    guard let u = URL(string: url) else { throw URLError(.badURL) }
    var r = URLRequest(url: u); r.timeoutInterval = 20
    let (data, resp) = try await URLSession.shared.data(for: r)
    if let h = resp as? HTTPURLResponse, !(200...299).contains(h.statusCode) { throw URLError(.badServerResponse) }
    return (try JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
}

private func loadMarkets() async -> Markets {
    var m = Markets()
    let td = plistKey("TWELVE_DATA_API_KEY")
    if td.isEmpty { m.quoteError = "Market data isn't set up in this build." }
    else {
        do {
            let syms = tickers.map { $0.0 }.joined(separator: ",")
            let root = try await fetchJSON("https://api.twelvedata.com/quote?symbol=\(syms)&apikey=\(td)")
            if (root["status"] as? String) == "error" { throw URLError(.cannotParseResponse) }
            m.quotes = tickers.compactMap { sym, name in
                guard let o = root[sym] as? [String: Any], (o["status"] as? String) != "error",
                      let close = Double(o["close"] as? String ?? "") else { return nil }
                return Quote(symbol: sym, name: name, price: close, change: Double(o["change"] as? String ?? "") ?? 0, pct: Double(o["percent_change"] as? String ?? "") ?? 0)
            }
            if m.quotes.isEmpty { m.quoteError = "No quotes returned." }
        } catch { m.quoteError = "Market data unavailable." }
    }
    let fx = plistKey("FX_API_KEY")
    if fx.isEmpty { m.rateError = "Exchange rates aren't set up in this build." }
    else {
        do {
            let root = try await fetchJSON("https://v6.exchangerate-api.com/v6/\(fx)/latest/USD")
            guard (root["result"] as? String) == "success", let cr = root["conversion_rates"] as? [String: Any] else { throw URLError(.cannotParseResponse) }
            m.rates = currencies.compactMap { c in (cr[c] as? Double).map { (c, $0) } }
        } catch { m.rateError = "Exchange rates unavailable." }
    }
    return m
}

// MARK: - Popup + paper

private let paper = Color(red: 0.95, green: 0.925, blue: 0.855)
private let ink = Color(red: 0.11, green: 0.10, blue: 0.086)
private let upColor = Color(red: 0.18, green: 0.35, blue: 0.18)
private let downColor = Color(red: 0.55, green: 0.165, blue: 0.12)

extension View {
    /// First time Home is shown each day, pops up "Daily Business News"; tapping it opens the paper.
    func dailyBusinessNews(paperOpen: Binding<Bool>) -> some View { modifier(DailyNewsModifier(paperOpen: paperOpen)) }
}

private struct DailyNewsModifier: ViewModifier {
    @Binding var paperOpen: Bool
    @AppStorage("dailyNewsLastShown") private var lastShown = ""
    @State private var popup = false

    private static func today() -> String { ISO8601DateFormatter().string(from: Date()).prefix(10).description }

    func body(content: Content) -> some View {
        content
            .onAppear { if lastShown != Self.today() { lastShown = Self.today(); popup = true } }
            .overlay {
                if popup {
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
            .fullScreenCover(isPresented: $paperOpen) { NewsPaperView { paperOpen = false } }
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
    @State private var markets: Markets?

    private var dateLine: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "EEEE, MMMM d, yyyy"; return f.string(from: Date())
    }
    private func rule(_ thick: Bool) -> some View {
        VStack(spacing: 2) { Rectangle().fill(ink).frame(height: thick ? 3 : 1); if thick { Rectangle().fill(ink).frame(height: 1) } }.padding(.vertical, 5)
    }
    private func note(_ s: String) -> some View { Text(s).font(.system(.callout, design: .serif).italic()).foregroundColor(ink) }

    var body: some View {
        ZStack { paper.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack { Text("Vol. I · Test Edition").font(.system(.caption2, design: .serif).italic()); Spacer()
                        Button("✕ Close", action: onClose).font(.system(.callout, design: .serif)) }.foregroundColor(ink)
                    Text("The Hydrogen Daily").font(.system(size: 38, weight: .black, design: .serif)).foregroundColor(ink)
                        .frame(maxWidth: .infinity).minimumScaleFactor(0.6).lineLimit(1)
                    Text("DAILY BUSINESS NEWS").font(.system(.caption, design: .serif)).tracking(4).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(true)
                    Text(dateLine).font(.system(.caption, design: .serif)).foregroundColor(ink).frame(maxWidth: .infinity)
                    rule(false)

                    SectionBar(title: "TOP STORIES")
                    ForEach(Array(stories.enumerated()), id: \.element.id) { i, s in
                        Text(s.section).font(.system(size: 10, weight: .bold, design: .serif)).tracking(2).foregroundColor(downColor)
                        Text(s.headline).font(.system(size: i == 0 ? 24 : 18, weight: .bold, design: .serif)).foregroundColor(ink).fixedSize(horizontal: false, vertical: true)
                        Text(s.summary).font(.system(.subheadline, design: .serif)).foregroundColor(ink).padding(.top, 3)
                        Text("— \(s.source)").font(.system(size: 11, design: .serif).italic()).foregroundColor(ink.opacity(0.7))
                        if i < stories.count - 1 { rule(false) }
                    }

                    SectionBar(title: "US STOCK EXCHANGE · FAANG & OTHERS")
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

                    SectionBar(title: "EXCHANGE RATE · 1 US DOLLAR BUYS")
                    if let m = markets {
                        if m.rates.isEmpty { note(m.rateError ?? "Exchange rates unavailable.") }
                        else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 0) {
                                ForEach(m.rates, id: \.0) { c, r in
                                    VStack(spacing: 0) {
                                        HStack { Text(c).font(.system(.callout, design: .serif).bold()); Spacer()
                                            Text(String(format: r >= 100 ? "%.2f" : "%.4f", r)).font(.system(.callout, design: .monospaced)) }.padding(.vertical, 3)
                                        Rectangle().fill(ink.opacity(0.25)).frame(height: 1)
                                    }.foregroundColor(ink)
                                }
                            }
                        }
                    } else { note("Setting the type…") }

                    rule(true).padding(.top, 14)
                    Text(editionNote).font(.system(size: 10, design: .serif).italic()).foregroundColor(ink.opacity(0.7)).frame(maxWidth: .infinity)
                }.padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: 720)
            }
        }
        .task { markets = await loadMarkets() }
    }
}
