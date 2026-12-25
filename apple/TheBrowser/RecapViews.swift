import SwiftUI

// Hydrogen Weekly / Annual story screens, achievements, archive and sharing (iOS counterpart of Android's RecapUi).

private func n(_ x: Int) -> String { let f = NumberFormatter(); f.numberStyle = .decimal; return f.string(from: NSNumber(value: x)) ?? "\(x)" }
private let dateFmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "d MMM yyyy"; return f }()
private func gradient(_ h: Double) -> [Color] { [Color(hue: (h.truncatingRemainder(dividingBy: 360)) / 360, saturation: 0.65, brightness: 0.65), Color(hue: ((h + 40).truncatingRemainder(dividingBy: 360)) / 360, saturation: 0.7, brightness: 0.35)] }

struct Slide: Identifiable { let id = UUID(); let section: String; let colours: [Color]; let body: (Bool) -> AnyView }

private struct Counter: View {
    let target: Int; let animate: Bool; var suffix = ""
    @State private var shown = 0
    var body: some View {
        Text(n(shown) + suffix).font(.system(size: 56, weight: .bold)).foregroundColor(.white).minimumScaleFactor(0.5).lineLimit(1)
            .onAppear { run() }.onChange(of: target) { _ in run() }
    }
    private func run() {
        guard animate, target > 0 else { shown = target; return }
        shown = 0; let steps = 24
        for i in 1...steps { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.045) { shown = Int(Double(target) * (1 - pow(1 - Double(i) / Double(steps), 3))) } }
    }
}
private func caption(_ t: String, _ a: Double = 0.85) -> some View { Text(t).foregroundColor(.white.opacity(a)).font(.callout).fixedSize(horizontal: false, vertical: true) }
private func headline(_ t: String) -> some View { Text(t).foregroundColor(.white).font(.system(size: 30, weight: .bold)).fixedSize(horizontal: false, vertical: true) }
private func statGrid(_ items: [(String, String)]) -> some View {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
        ForEach(items.indices, id: \.self) { i in
            VStack(alignment: .leading, spacing: 2) { Text(items[i].1).font(.title3.bold()).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6); Text(items[i].0).font(.caption).foregroundColor(.white.opacity(0.8)) }
                .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
private struct BarRow: View {
    let label: String; let value: Int; let maxV: Int; let animate: Bool
    @State private var f: CGFloat = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack { Text(label).foregroundColor(.white).font(.subheadline).lineLimit(1); Spacer(); Text(n(value)).foregroundColor(.white.opacity(0.85)).font(.footnote) }
            GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Color.white.opacity(0.2)); Capsule().fill(Color.white).frame(width: g.size.width * (maxV == 0 ? 0 : CGFloat(value) / CGFloat(maxV)) * f) } }.frame(height: 6)
        }.onAppear { withAnimation(.easeOut(duration: animate ? 0.8 : 0)) { f = 1 } }
    }
}
private struct Columns: View {
    let values: [Int]; let labels: [String]; let highlight: Int; let animate: Bool
    @State private var f: CGFloat = 0
    var body: some View {
        let mx = max(values.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(values.indices, id: \.self) { i in
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 3).fill(i == highlight ? Color.white : Color.white.opacity(0.45)).frame(height: max(2, 96 * CGFloat(values[i]) / CGFloat(mx) * f))
                    if !labels.isEmpty { Text(labels[i]).font(.system(size: 9)).foregroundColor(.white.opacity(0.8)).lineLimit(1) }
                }.frame(maxWidth: .infinity)
            }
        }.frame(height: 120, alignment: .bottom).onAppear { withAnimation(.easeOut(duration: animate ? 0.9 : 0)) { f = 1 } }
    }
}

// MARK: slides

func weeklySlides(_ w: WeeklyRecap, newBadges: [BadgeDef]) -> [Slide] {
    let s = w.stats, h = Double(Cal.dayDiff(Date(timeIntervalSince1970: 0), w.weekStart) % 360)
    let range = "\(dateFmt.string(from: w.weekStart)) – \(dateFmt.string(from: w.weekEnd))"
    func line(_ label: String, _ noun: String) -> String? {
        guard let c = w.comparison?.changes.first(where: { $0.label == label }) else { return nil }
        if c.delta == 0 { return "Same \(noun) as last week" }
        let sign = c.delta > 0 ? "+" : "−"
        if let p = c.percent { return "\(sign)\(abs(p))% \(noun) vs last week (\(sign)\(abs(c.delta)))" }
        return "\(sign)\(abs(c.delta)) \(noun) vs last week"
    }
    var out: [Slide] = []
    out.append(Slide(section: "Your Week in Numbers", colours: gradient(h)) { a in AnyView(VStack(alignment: .leading, spacing: 12) {
        caption("Hydrogen Weekly · \(range)"); headline("Your Week in Numbers"); Counter(target: s.pages, animate: a, suffix: " pages")
        caption(line("Pages visited", "pages") ?? "A comparison needs a previous week of data")
        statGrid([("Sessions", n(s.sessions)), ("Time browsing", RecapEngine.durationLabel(s.ms)), ("Websites", n(s.uniqueSites)), ("Avg session", RecapEngine.durationLabel(s.avgSessionMs)),
                  ("Browsing days", "\(s.activeDays) of 7"), ("Searches", n(s.searches)), ("Bookmarks", n(s.bookmarks)), ("Downloads", n(s.downloads)), ("Tabs opened", n(s.tabsOpened)), ("Most tabs at once", n(s.peakTabs))])
    }) })
    out.append(Slide(section: "Your Favourite Destination", colours: gradient(h + 30)) { a in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Favourite Destination"); headline(s.topSites.first?.name ?? "No clear favourite yet")
        if let t = s.topSites.first { caption("\(n(t.count)) pages this week") }
        if let c = w.comparison { if c.favouriteChanged == true { caption("Your favourite changed. Last week it was \(c.previousFavourite ?? "different").") } else if c.favouriteChanged == false { caption("Same favourite as last week.") } }
        ForEach(Array(s.topSites.prefix(5)), id: \.name) { BarRow(label: $0.name, value: $0.count, maxV: s.topSites.first?.count ?? 1, animate: a) }
        if let e = s.topEngine { caption("Most used search engine: \(e.name.capitalized)") }
        if let r = s.mostRevisited { caption("Most revisited: \(r.name) (\(r.count) days)") }
    }) })
    out.append(Slide(section: "Just One More Discovery", colours: gradient(h + 60)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Just One More Discovery"); headline("\(s.newSites.count) new websites"); caption("\(s.revisitedSites) websites you already knew came back too.")
        if let l = line("New websites", "new websites") { caption(l) }
        ForEach(Array(s.newSites.prefix(5)), id: \.self) { Text("• " + $0).foregroundColor(.white) }
    }) })
    out.append(Slide(section: "Your Busiest Day", colours: gradient(h + 90)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Busiest Day")
        if let d = s.busiestDay { headline(Cal.cal.weekdaySymbols[Cal.cal.component(.weekday, from: d.0) - 1]); caption("\(dateFmt.string(from: d.0)) · \(n(d.1)) pages") } else { headline("—") }
        caption("Most active hour: \(s.busiestHour.map { RecapEngine.hourLabel($0.0) } ?? "—")"); caption("You browsed on \(s.activeDays) of 7 days.")
    }) })
    out.append(Slide(section: "Your Browsing Personality", colours: gradient(h + 120)) { _ in AnyView(personalityBody(w.personality, "week")) })
    out.append(Slide(section: "Your Favourite Corner of the Web", colours: gradient(h + 150)) { a in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Favourite Corner of the Web"); headline(s.topCategories.first?.name ?? "—")
        ForEach(s.topCategories, id: \.name) { BarRow(label: $0.name, value: $0.count, maxV: s.topCategories.first?.count ?? 1, animate: a) }
    }) })
    out.append(Slide(section: "Down the Rabbit Hole", colours: gradient(h + 180)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Down the Rabbit Hole"); headline(s.longestSessionMs > 0 ? RecapEngine.durationLabel(s.longestSessionMs) : "—"); caption("Your longest session this week")
        caption("\(s.longSessions) session\(s.longSessions == 1 ? "" : "s") over 30 minutes")
    }) })
    out.append(Slide(section: "New Faces, New Places", colours: gradient(h + 210)) { _ in AnyView(VStack(alignment: .leading, spacing: 8) {
        caption("New Faces, New Places"); headline("\(s.newSites.count) first-time visits")
        ForEach(Array(s.newSites.prefix(8)), id: \.self) { Text("• " + $0).foregroundColor(.white) }
        if s.newSites.count > 8 { caption("…and \(s.newSites.count - 8) more") }
    }) })
    out.append(Slide(section: "Your Weekly Achievements", colours: gradient(h + 240)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Weekly Achievements"); headline(newBadges.isEmpty ? "No new badges this week" : "\(newBadges.count) new badge\(newBadges.count == 1 ? "" : "s")")
        ForEach(newBadges) { d in HStack(spacing: 12) { BadgeArtView(def: d, unlocked: true, size: 52); VStack(alignment: .leading) { Text(d.name).bold().foregroundColor(.white); Text(d.description).font(.caption).foregroundColor(.white.opacity(0.8)) } } }
        caption("Badges are never a reason to browse more. There is nothing to chase.", 0.6)
    }) })
    return out
}

private func personalityBody(_ p: Personality?, _ period: String) -> some View {
    VStack(alignment: .leading, spacing: 10) {
        caption("Your Browsing Personality")
        if let p {
            headline(p.primary.title); caption(p.primary.blurb); ForEach(p.evidence, id: \.self) { Text("• " + $0).foregroundColor(.white) }
            if let s = p.secondary { caption("Also: \(s.title)") }
        } else { headline("Not enough yet"); caption("A personality needs at least \(RecapEngine.minPagesForPersonality) pages in the \(period).") }
    }
}

func annualSlides(_ a: AnnualRecap, data: RecapData, unlockedThisYear: [BadgeDef]) -> [Slide] {
    let s = a.stats, y = a.year, h = Double(y * 37 % 360)
    var monthly = [Int](repeating: 0, count: 12), hourly = [Int](repeating: 0, count: 24)
    for (k, v) in data.days { guard let d = Cal.date(k), Cal.year(d) == y else { continue }; monthly[Cal.month(d) - 1] += v.pages; for (hr, c) in v.hours { if let i = Int(hr), i < 24 { hourly[i] += c } } }
    let monthNames = Cal.cal.shortMonthSymbols.map { String($0.prefix(3)) }
    var out: [Slide] = []
    out.append(Slide(section: "Welcome to Hydrogen Annual", colours: gradient(h)) { _ in AnyView(VStack(alignment: .leading, spacing: 12) {
        Spacer().frame(height: 40); Text("HYDROGEN ANNUAL").font(.callout).tracking(4).foregroundColor(.white.opacity(0.85))
        Text("\(y)").font(.system(size: 84, weight: .bold)).foregroundColor(.white); Text("Every visit tells a story.").font(.title2).foregroundColor(.white); caption("Your Year.  Swipe to begin.")
    }) })
    out.append(Slide(section: "Your Year in Numbers", colours: gradient(h + 25)) { an in AnyView(VStack(alignment: .leading, spacing: 12) {
        caption("Your Year in Numbers"); Counter(target: s.pages, animate: an, suffix: " pages")
        statGrid([("Sessions", n(s.sessions)), ("Time browsing", RecapEngine.durationLabel(s.ms)), ("Websites", n(s.uniqueSites)), ("Avg per day", RecapEngine.durationLabel(a.avgDailyMs)), ("Avg session", RecapEngine.durationLabel(s.avgSessionMs)), ("Active days", n(s.activeDays)), ("Longest streak", "\(a.longestStreak) days")])
    }) })
    out.append(Slide(section: "A Year of Journeys", colours: gradient(h + 50)) { an in AnyView(VStack(alignment: .leading, spacing: 12) {
        caption("A Year of Journeys"); headline("\(n(s.sessions)) journeys"); Columns(values: monthly, labels: monthNames, highlight: (a.busiestMonth?.0 ?? 0) - 1, animate: an)
        statGrid([("Longest session", RecapEngine.durationLabel(s.longestSessionMs)), ("Avg tabs / session", String(format: "%.1f", s.avgTabsPerSession)), ("Searches", n(s.searches)), ("Bookmarks", n(s.bookmarks)), ("Downloads", n(s.downloads))])
    }) })
    out.append(Slide(section: "Your Favourite Destinations", colours: gradient(h + 75)) { an in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Favourite Destinations"); headline(s.topSites.first?.name ?? "—")
        ForEach(s.topSites, id: \.name) { BarRow(label: $0.name, value: $0.count, maxV: s.topSites.first?.count ?? 1, animate: an) }
        if let r = s.mostRevisited { caption("Most revisited: \(r.name) (\(r.count) days)") }; if let e = s.topEngine { caption("Search engine: \(e.name.capitalized) · \(n(e.count)) searches") }
    }) })
    out.append(Slide(section: "Your World of Interests", colours: gradient(h + 100)) { an in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your World of Interests"); headline(s.topCategories.first?.name ?? "—")
        ForEach(s.topCategories, id: \.name) { BarRow(label: $0.name, value: $0.count, maxV: s.topCategories.first?.count ?? 1, animate: an) }
        caption("\(a.categoryDiversity) categories · diversity \(Int(a.diversityScore * 100))%")
        if !a.countries.isEmpty { caption("\(a.countries.count) country domains: \(a.countries.prefix(8).map { $0.uppercased() }.joined(separator: ", "))") }
    }) })
    out.append(Slide(section: "Your Browsing Personality", colours: gradient(h + 125)) { _ in AnyView(personalityBody(a.personality, "year")) })
    out.append(Slide(section: "The Unexpected Discoveries", colours: gradient(h + 150)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("The Unexpected Discoveries"); headline("\(n(s.newSites.count)) new websites")
        if let i = a.interestingNewSite { caption("The one you kept coming back to: \(i.name) (\(i.count) pages)") }
        ForEach(Array(s.newSites.prefix(5)), id: \.self) { Text("• " + $0).foregroundColor(.white) }
    }) })
    out.append(Slide(section: "Your Busiest Month", colours: gradient(h + 175)) { an in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Busiest Month"); headline(a.busiestMonth.map { Cal.cal.monthSymbols[$0.0 - 1] } ?? "—"); Columns(values: monthly, labels: monthNames, highlight: (a.busiestMonth?.0 ?? 0) - 1, animate: an)
        if let w = a.busiestWeekday { caption("Busiest weekday: \(Cal.cal.weekdaySymbols[w.0 % 7])") }
    }) })
    out.append(Slide(section: "The Hour That Was Yours", colours: gradient(h + 200)) { an in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("The Hour That Was Yours"); headline(s.busiestHour.map { RecapEngine.hourLabel($0.0) } ?? "—")
        Columns(values: hourly, labels: (0..<24).map { $0 % 6 == 0 ? "\($0)" : "" }, highlight: s.busiestHour?.0 ?? -1, animate: an)
        if let p = a.favouritePeriod { caption("Favourite time of day: \(p)") }
    }) })
    out.append(Slide(section: "Your Achievements", colours: gradient(h + 225)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Achievements"); headline("\(unlockedThisYear.count) unlocked in \(y)"); caption("\(data.unlocked.count) of \(Achievements.catalogue.count) overall")
        ForEach(Array(unlockedThisYear.prefix(8))) { d in HStack(spacing: 12) { BadgeArtView(def: d, unlocked: true, size: 44); Text(d.name).bold().foregroundColor(.white) } }
    }) })
    out.append(Slide(section: "Your Annual Awards", colours: gradient(h + 250)) { _ in AnyView(VStack(alignment: .leading, spacing: 8) {
        caption("Your Annual Awards")
        ForEach(a.awards) { aw in VStack(alignment: .leading, spacing: 2) { Text(aw.title).font(.caption).foregroundColor(.white.opacity(0.85)); Text(aw.headline).font(.title3.bold()).foregroundColor(.white); Text("\(aw.detail) · \(aw.value)").font(.caption).foregroundColor(.white.opacity(0.8)) }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 16)) }
        if a.awards.isEmpty { caption("Awards appear once there is browsing data for the year.") }
    }) })
    out.append(Slide(section: "A Look Back at Last Year", colours: gradient(h + 275)) { _ in AnyView(VStack(alignment: .leading, spacing: 8) {
        caption("A Look Back at \(y - 1)")
        if let c = a.comparison {
            headline("\(y) vs \(y - 1)")
            ForEach(c.changes.indices, id: \.self) { i in let ch = c.changes[i]; Text("\(ch.label): \(n(ch.current)) vs \(n(ch.previous))" + (ch.percent.map { " (\($0 >= 0 ? "+" : "")\($0)%)" } ?? "")).foregroundColor(.white) }
            if let f = c.favouriteChanged { caption(f ? "Your favourite website changed from \(c.previousFavourite ?? "another site")." : "Same favourite website as last year.") }
        } else { headline("No \(y - 1) to compare"); caption("Hydrogen has no browsing data from last year, so it will not invent a comparison.") }
    }) })
    out.append(Slide(section: "Your Final Chapter", colours: gradient(h + 300)) { _ in AnyView(VStack(alignment: .leading, spacing: 10) {
        caption("Your Final Chapter"); headline("That was your \(y)."); caption("\(n(s.pages)) pages · \(n(s.uniqueSites)) websites · \(RecapEngine.durationLabel(s.ms))")
        if let p = a.personality { caption("You were \(p.primary.title).") }; caption("Thanks for browsing with Hydrogen. Every visit tells a story.", 0.9)
    }) })
    return out
}

// MARK: story player

struct StoryPlayer: View {
    let title: String; let slides: [Slide]; var cards: [ShareCard] = []; var onFinished: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var paused = false
    @State private var replayKey = 0
    @State private var share: ShareCard?
    @State private var pickCard = false
    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $page) {
                ForEach(Array(slides.enumerated()), id: \.element.id) { i, s in
                    ZStack { LinearGradient(colors: s.colours, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                        ScrollView { s.body(!paused && !reduceMotion && page == i).padding(.horizontal, 24).padding(.top, 90).padding(.bottom, 100).frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity) }
                            .id("\(replayKey)-\(i)") }.tag(i)
                }
            }
            #if os(iOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #endif
            .ignoresSafeArea()
            VStack(spacing: 4) {
                HStack(spacing: 3) { ForEach(slides.indices, id: \.self) { i in Capsule().fill(i <= page ? Color.white : Color.white.opacity(0.3)).frame(height: 3) } }
                HStack {
                    Text(title).font(.footnote).foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Button { paused.toggle() } label: { Image(systemName: paused ? "play.fill" : "pause.fill") }.accessibilityLabel(paused ? "Resume animations" : "Pause animations")
                    Menu { ForEach(slides.indices, id: \.self) { i in Button("\(i + 1). \(slides[i].section)") { withAnimation { page = i } } } } label: { Image(systemName: "list.bullet") }.accessibilityLabel("Jump to a section")
                    Button { replayKey += 1; withAnimation { page = 0 } } label: { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("Replay recap")
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Exit recap")
                }.foregroundColor(.white).padding(.top, 2)
            }.padding(.horizontal, 12).padding(.top, 8)
            VStack { Spacer(); HStack {
                Button { withAnimation { page = max(0, page - 1) } } label: { Image(systemName: "chevron.left") }.disabled(page == 0)
                Button("Skip recap") { withAnimation { page = slides.count - 1 } }
                Spacer()
                if !cards.isEmpty && page == slides.count - 1 { Button("Share…") { pickCard = true } }
                Button { withAnimation { page = min(slides.count - 1, page + 1) } } label: { Image(systemName: "chevron.right") }.disabled(page == slides.count - 1)
            }.foregroundColor(.white).padding(16) }
        }
        .onChange(of: page) { p in if p == slides.count - 1 { onFinished() } }
        .confirmationDialog("Share a card", isPresented: $pickCard) { ForEach(cards) { c in Button(c.title) { share = c } } }
        .sheet(item: $share) { ShareCardSheet(card: $0) }
        #if os(iOS)
        .appStatusBar(hidden: true)
        #endif
    }
}

// MARK: sharing (image, text, copy; nothing is shared until the person chooses)

enum LineKind { case plain, site, stat, category }
struct ShareLine: Hashable { var text: String; var kind: LineKind = .plain }
struct ShareCard: Identifiable { let id = UUID(); var kicker: String; var title: String; var lines: [ShareLine]; var hue: Double
    func visible(_ hideSites: Bool, _ hideStats: Bool, _ hideCats: Bool) -> [ShareLine] { lines.filter { !(hideSites && $0.kind == .site) && !(hideStats && $0.kind == .stat) && !(hideCats && $0.kind == .category) } }
    func text(_ a: Bool, _ b: Bool, _ c: Bool) -> String { (["\(kicker) — \(title)"] + visible(a, b, c).map { $0.text } + ["Made with Hydrogen"]).joined(separator: "\n") } }

func weeklyCards(_ w: WeeklyRecap) -> [ShareCard] {
    let s = w.stats, h = Double(Cal.dayDiff(Date(timeIntervalSince1970: 0), w.weekStart) % 360)
    var c = [ShareCard(kicker: "Hydrogen Weekly · \(dateFmt.string(from: w.weekStart)) – \(dateFmt.string(from: w.weekEnd))", title: "Your Week", lines: [ShareLine(text: "\(n(s.pages)) pages", kind: .stat), ShareLine(text: "\(n(s.uniqueSites)) websites", kind: .stat), ShareLine(text: "\(RecapEngine.durationLabel(s.ms)) browsing", kind: .stat), ShareLine(text: "Favourite: \(s.topSites.first?.name ?? "—")", kind: .site)], hue: h)]
    if let p = w.personality { c.append(ShareCard(kicker: "Hydrogen Weekly", title: p.primary.title, lines: [ShareLine(text: p.primary.blurb)] + p.evidence.map { ShareLine(text: $0, kind: .stat) }, hue: h + 60)) }
    if !s.topSites.isEmpty { c.append(ShareCard(kicker: "Hydrogen Weekly", title: "My top websites", lines: s.topSites.prefix(5).enumerated().map { ShareLine(text: "\($0.offset + 1). \($0.element.name)", kind: .site) }, hue: h + 120)) }
    if let t = s.topCategories.first { c.append(ShareCard(kicker: "Hydrogen Weekly", title: "Favourite corner of the web", lines: [ShareLine(text: t.name, kind: .category)], hue: h + 180)) }
    return c
}
func annualCards(_ a: AnnualRecap) -> [ShareCard] {
    let s = a.stats, h = Double(a.year * 37 % 360), k = "Hydrogen Annual \(a.year)"
    var c = [ShareCard(kicker: k, title: "Your Year", lines: [ShareLine(text: "\(n(s.pages)) pages", kind: .stat), ShareLine(text: "\(n(s.uniqueSites)) websites", kind: .stat), ShareLine(text: "\(RecapEngine.durationLabel(s.ms)) browsing", kind: .stat), ShareLine(text: "\(s.activeDays) active days", kind: .stat), ShareLine(text: "Longest streak: \(a.longestStreak) days", kind: .stat)], hue: h)]
    if let p = a.personality { c.append(ShareCard(kicker: k, title: p.primary.title, lines: [ShareLine(text: p.primary.blurb)] + p.evidence.map { ShareLine(text: $0, kind: .stat) }, hue: h + 60)) }
    if !s.topSites.isEmpty { c.append(ShareCard(kicker: k, title: "My top five websites", lines: s.topSites.prefix(5).enumerated().map { ShareLine(text: "\($0.offset + 1). \($0.element.name)", kind: .site) }, hue: h + 120)) }
    if let t = s.topCategories.first { c.append(ShareCard(kicker: k, title: "Favourite category", lines: [ShareLine(text: t.name, kind: .category)], hue: h + 180)) }
    if !a.awards.isEmpty { c.append(ShareCard(kicker: k, title: "My annual awards", lines: a.awards.map { ShareLine(text: "\($0.title): \($0.headline)", kind: ["destination", "returning", "discovery"].contains($0.id) ? .site : ($0.id == "world" ? .category : .plain)) }, hue: h + 240)) }
    return c
}

private struct ShareCardImage: View {
    let card: ShareCard; let lines: [ShareLine]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(card.kicker.uppercased()).font(.system(size: 17)).foregroundColor(.white.opacity(0.85))
            Text(card.title).font(.system(size: 40, weight: .bold)).foregroundColor(.white).fixedSize(horizontal: false, vertical: true)
            ForEach(lines.indices, id: \.self) { Text(lines[$0].text).font(.system(size: 23)).foregroundColor(.white).fixedSize(horizontal: false, vertical: true) }
            Spacer(); Text("Hydrogen").font(.system(size: 20, weight: .bold)).foregroundColor(.white.opacity(0.9))
        }.padding(44).frame(width: 540, height: 675, alignment: .topLeading).background(LinearGradient(colors: gradient(card.hue), startPoint: .top, endPoint: .bottom))
    }
}

struct ShareCardSheet: View {
    let card: ShareCard
    @Environment(\.dismiss) private var dismiss
    @State private var hideSites = false; @State private var hideStats = false; @State private var hideCats = false
    @State private var image: Image?
    var body: some View {
        NavigationStack {
            Form {
                Section("Leave out") {
                    Toggle("Hide website names", isOn: $hideSites); Toggle("Hide individual statistics", isOn: $hideStats); Toggle("Hide browsing categories", isOn: $hideCats)
                }
                Section("Preview") { Text(card.text(hideSites, hideStats, hideCats)).font(.footnote) }
                Section {
                    if let image { ShareLink(item: image, preview: SharePreview(card.title, image: image)) { Label("Share image", systemImage: "photo") } }
                    ShareLink(item: card.text(hideSites, hideStats, hideCats)) { Label("Share text", systemImage: "text.alignleft") }
                    Button { copy(card.text(hideSites, hideStats, hideCats)) } label: { Label("Copy text", systemImage: "doc.on.doc") }
                } footer: { Text("Nothing is shared until you choose an app.") }
            }
            .navigationTitle("Share").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { render() }.onChange(of: hideSites) { _ in render() }.onChange(of: hideStats) { _ in render() }.onChange(of: hideCats) { _ in render() }
        }
    }
    @MainActor private func render() {
        let r = ImageRenderer(content: ShareCardImage(card: card, lines: card.visible(hideSites, hideStats, hideCats))); r.scale = 2
        if let cg = r.cgImage { image = Image(decorative: cg, scale: 1) }
    }
    private func copy(_ t: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = t
        #else
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string)
        #endif
    }
}

// MARK: badges

struct BadgeArtView: View {
    let def: BadgeDef; let unlocked: Bool; var size: CGFloat = 64
    var body: some View {
        let c1 = unlocked ? def.rarity.colour : Color.gray, c2 = unlocked ? def.rarity.light : Color(white: 0.88)
        ZStack {
            Group {
                switch def.rarity { case .common: Circle().fill(LinearGradient(colors: [c2, c1], startPoint: .topLeading, endPoint: .bottomTrailing)).overlay(Circle().stroke(c1, lineWidth: size * 0.05))
                case .uncommon: Polygon(sides: 6).fill(LinearGradient(colors: [c2, c1], startPoint: .topLeading, endPoint: .bottomTrailing)).overlay(Polygon(sides: 6).stroke(c1, lineWidth: size * 0.05))
                case .rare: Polygon(sides: 8).fill(LinearGradient(colors: [c2, c1], startPoint: .topLeading, endPoint: .bottomTrailing)).overlay(Polygon(sides: 8).stroke(c1, lineWidth: size * 0.05))
                case .epic: Polygon(sides: 5).fill(LinearGradient(colors: [c2, c1], startPoint: .topLeading, endPoint: .bottomTrailing)).overlay(Polygon(sides: 5).stroke(c1, lineWidth: size * 0.05))
                case .legendary: Polygon(sides: 12).fill(LinearGradient(colors: [c2, c1], startPoint: .topLeading, endPoint: .bottomTrailing)).overlay(Polygon(sides: 12).stroke(c1, lineWidth: size * 0.05)) }
            }
            Text(unlocked ? def.emoji : "🔒").font(.system(size: size * 0.42))
        }.frame(width: size, height: size)
    }
}
struct Polygon: Shape {
    let sides: Int
    func path(in r: CGRect) -> Path {
        var p = Path(); let c = CGPoint(x: r.midX, y: r.midY), rad = min(r.width, r.height) / 2 * 0.96
        for i in 0..<sides { let a = 2 * Double.pi * Double(i) / Double(sides) - Double.pi / 2; let pt = CGPoint(x: c.x + rad * CGFloat(cos(a)), y: c.y + rad * CGFloat(sin(a))); if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
        p.closeSubpath(); return p
    }
}

struct AchievementsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var open: BadgeStatus?
    var body: some View {
        let st = Achievements.statuses(store.recap, now: nowMillis(), today: Date())
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(st.filter { $0.unlocked }.count) of \(st.count) earned").font(.headline)
                    ProgressView(value: Double(Achievements.completion(st)) / 100); Text("\(Achievements.completion(st))% complete").font(.caption).foregroundColor(.secondary)
                    Text("Badges recognise what you already do. They never ask you to browse more.").font(.caption2).foregroundColor(.secondary)
                }
            }
            let recent = st.filter { $0.unlocked }.sorted { ($0.unlockedAt ?? 0) > ($1.unlockedAt ?? 0) }.prefix(5)
            if !recent.isEmpty { Section("Recently unlocked") { ScrollView(.horizontal) { HStack(spacing: 12) { ForEach(Array(recent)) { r in BadgeArtView(def: r.def, unlocked: true, size: 60).onTapGesture { open = r } } } } } }
            ForEach(BadgeCategory.allCases, id: \.self) { cat in
                let list = st.filter { $0.def.category == cat }
                Section("\(cat.rawValue)  \(list.filter { $0.unlocked }.count)/\(list.count)") {
                    ForEach(list) { b in
                        HStack(spacing: 12) {
                            BadgeArtView(def: b.def, unlocked: b.unlocked, size: 52)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(b.def.name).font(.subheadline.bold()); Text(b.def.description).font(.caption).foregroundColor(.secondary)
                                if !b.unlocked { ProgressView(value: b.fraction); Text("\(n(min(b.progress, b.def.target))) / \(n(b.def.target)) \(b.def.unit)").font(.caption2).foregroundColor(.secondary) }
                                else { Text(b.def.rarity.label).font(.caption2).foregroundColor(b.def.rarity.colour) }
                            }
                        }.contentShape(Rectangle()).onTapGesture { open = b }
                    }
                }
            }
        }
        .navigationTitle("My Achievements")
        .sheet(item: $open) { BadgeDetailView(status: $0) }
        .onAppear { if store.recapJump == "achievements" { store.recapJump = nil } }
    }
}
struct BadgeDetailView: View {
    let status: BadgeStatus
    @Environment(\.dismiss) private var dismiss
    @State private var share: ShareCard?
    var body: some View {
        VStack(spacing: 14) {
            BadgeArtView(def: status.def, unlocked: status.unlocked, size: 150).padding(.top, 30)
            Text(status.def.name).font(.title2.bold()).multilineTextAlignment(.center)
            Text(status.def.rarity.label).foregroundColor(status.def.rarity.colour).bold()
            Text(status.def.description).multilineTextAlignment(.center)
            Text("Category: \(status.def.category.rawValue)").font(.footnote).foregroundColor(.secondary)
            if let at = status.unlockedAt {
                let day = dateFmt.string(from: Date(timeIntervalSince1970: Double(at) / 1000))
                Text("Unlocked \(day)").bold()
                Button("Share this badge") { share = ShareCard(kicker: "Hydrogen achievement", title: status.def.name, lines: [ShareLine(text: status.def.description), ShareLine(text: "\(status.def.rarity.label) · \(status.def.category.rawValue)"), ShareLine(text: "Unlocked \(day)", kind: .stat)], hue: Double(abs(status.def.id.hashValue) % 360)) }
            } else { ProgressView(value: status.fraction).padding(.horizontal, 40); Text("\(n(min(status.progress, status.def.target))) / \(n(status.def.target)) \(status.def.unit)") }
            Spacer(); Button("Close") { dismiss() }.padding(.bottom)
        }.padding().sheet(item: $share) { ShareCardSheet(card: $0) }
    }
}

// MARK: Settings → Recaps & achievements

struct RecapSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var weekly: Date?
    @State private var annualYear: Int?
    @State private var confirmClear = false
    var body: some View {
        let today = Date(), data = store.recap
        let lastWeek = RecapEngine.latestCompletedWeekStart(today)
        let hasWeek = RecapEngine.statsFor(data, from: lastWeek, to: Cal.addDays(lastWeek, 6)).hasData
        let startYear = Cal.cal.date(from: DateComponents(year: Cal.year(today), month: 1, day: 1)) ?? today
        let hasYear = RecapEngine.statsFor(data, from: startYear, to: today).hasData
        let st = Achievements.statuses(data, now: nowMillis(), today: today)
        Form {
            Section { Toggle("Browsing recaps", isOn: Binding(get: { store.recap.enabled }, set: { store.recapSetEnabled($0) })) } footer: { Text("Counts pages, sessions and time on this device to build Hydrogen Weekly and Hydrogen Annual. Private tabs are never counted. Nothing leaves your device.") }
            Section("Hydrogen Weekly") {
                Button { weekly = lastWeek } label: { VStack(alignment: .leading) { Text("Your Week").bold(); Text(hasWeek ? "\(dateFmt.string(from: lastWeek)) – \(dateFmt.string(from: Cal.addDays(lastWeek, 6)))" + (data.weeklyAnnounced != Cal.key(lastWeek) ? "  ·  New" : "") : "Nothing recorded for last week yet.").font(.caption).foregroundColor(.secondary) } }.disabled(!hasWeek)
            }
            Section("Hydrogen Annual \(Cal.year(today))") {
                Button { annualYear = Cal.year(today) } label: { VStack(alignment: .leading) { Text("Your Year").bold(); Text(hasYear ? "Every visit tells a story." : "Browse a little and your year will appear here.").font(.caption).foregroundColor(.secondary) } }.disabled(!hasYear)
            }
            Section {
                NavigationLink { AchievementsView() } label: { VStack(alignment: .leading) { Text("My Achievements"); Text("\(st.filter { $0.unlocked }.count) of \(st.count) earned · \(Achievements.completion(st))%").font(.caption).foregroundColor(.secondary) } }
                NavigationLink { RecapArchiveView(onWeek: { weekly = $0 }, onYear: { annualYear = $0 }) } label: { Text("Recap archive") }
            }
            Section("Notifications") { RecapNotificationToggles() }
            Section { Button("Clear recap data", role: .destructive) { confirmClear = true } } footer: { Text("History, bookmarks and saved passwords are not touched.") }
        }
        .navigationTitle("Recaps & achievements")
        .confirmationDialog("Clear recap data?", isPresented: $confirmClear, titleVisibility: .visible) { Button("Clear", role: .destructive) { store.recapClear() } } message: { Text("This deletes your recap statistics and badges.") }
        .fullScreenCover(isPresented: Binding(get: { weekly != nil }, set: { if !$0 { weekly = nil } })) { if let w = weekly { WeeklyStory(weekStart: w) } }
        .fullScreenCover(isPresented: Binding(get: { annualYear != nil }, set: { if !$0 { annualYear = nil } })) { if let y = annualYear { AnnualStory(year: y) } }
        .onAppear {
            switch store.recapJump { case "weekly": if hasWeek { weekly = lastWeek }; case "annual": annualYear = RecapEngine.annualPeriodYear(today) ?? Cal.year(today); default: break }
            if store.recapJump != "achievements" { store.recapJump = nil }
        }
    }
}
struct RecapNotificationToggles: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Group {
            Toggle("Weekly recaps", isOn: bind(\.recapNotifyWeekly)); Toggle("Annual recap", isOn: bind(\.recapNotifyAnnual)); Toggle("Achievement unlocks", isOn: bind(\.recapNotifyAchievements))
        }
    }
    private func bind(_ kp: WritableKeyPath<FeatureSettings, Bool>) -> Binding<Bool> {
        Binding(get: { store.state.settings.features[keyPath: kp] }, set: { v in
            store.state.settings.features[keyPath: kp] = v
            if v { RecapNotifications.requestAuthorization() }
            RecapNotifications.reschedule(store.recap, store.state.settings.features)
        })
    }
}
struct WeeklyStory: View {
    @EnvironmentObject var store: BrowserStore
    let weekStart: Date
    var body: some View {
        let w = RecapEngine.weekly(store.recap, weekStart: weekStart)
        let badges = RecapEngine.achievementsUnlocked(store.recap, from: weekStart, to: Cal.addDays(weekStart, 6)).compactMap { Achievements.byId($0) }
        StoryPlayer(title: "Hydrogen Weekly", slides: weeklySlides(w, newBadges: badges), cards: weeklyCards(w))
            .onAppear { store.recapChange { RecapRecorder.markWeeklyOpened(&$0, weekKey: Cal.key(weekStart), year: Cal.year(weekStart)); $0.weeklyAnnounced = Cal.key(weekStart) } }
    }
}
struct AnnualStory: View {
    @EnvironmentObject var store: BrowserStore
    let year: Int
    var body: some View {
        let a = RecapEngine.annual(store.recap, year: year)
        let unlocked = store.recap.unlocked.filter { Cal.year(Date(timeIntervalSince1970: Double($0.value) / 1000)) == year }.keys.compactMap { Achievements.byId($0) }
        StoryPlayer(title: "Hydrogen Annual \(year)", slides: annualSlides(a, data: store.recap, unlockedThisYear: unlocked), cards: annualCards(a), onFinished: { store.recapChange { RecapRecorder.markAnnualOpened(&$0, year: year) } })
    }
}
struct RecapArchiveView: View {
    @EnvironmentObject var store: BrowserStore
    let onWeek: (Date) -> Void; let onYear: (Int) -> Void
    var body: some View {
        let weeks = RecapEngine.weeklyArchive(store.recap, today: Date()), years = RecapEngine.annualYears(store.recap)
        List {
            Section("Annual") {
                if years.isEmpty { Text("No years recorded yet.").foregroundColor(.secondary) }
                ForEach(years, id: \.self) { y in let a = RecapEngine.annual(store.recap, year: y)
                    Button { onYear(y) } label: { VStack(alignment: .leading) { Text("Hydrogen Annual \(y)").bold(); Text("\(n(a.stats.pages)) pages · \(RecapEngine.durationLabel(a.stats.ms)) · \(a.personality?.primary.title ?? "no personality yet") · \(a.awards.count) awards").font(.caption).foregroundColor(.secondary) } } }
            }
            Section("Weekly") {
                if weeks.isEmpty { Text("No completed weeks yet.").foregroundColor(.secondary) }
                ForEach(weeks, id: \.key) { w in
                    let u = RecapEngine.achievementsUnlocked(store.recap, from: w.weekStart, to: w.weekEnd).count
                    Button { onWeek(w.weekStart) } label: { VStack(alignment: .leading) { Text("Week \(w.weekOfYear) · \(dateFmt.string(from: w.weekStart)) – \(dateFmt.string(from: w.weekEnd))").bold()
                        Text("\(n(w.stats.pages)) pages · \(RecapEngine.durationLabel(w.stats.ms)) · favourite \(w.stats.topSites.first?.name ?? "—") · \(u) achievement\(u == 1 ? "" : "s")").font(.caption).foregroundColor(.secondary) } }
                }
            }
        }.navigationTitle("Recap archive")
    }
}

/// Compact cards on Home: a new Weekly, and Annual during December and January.
struct RecapHomeCards: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        let d = store.recap, today = Date(), week = RecapEngine.latestCompletedWeekStart(today)
        let newWeek = d.enabled && d.weeklyAnnounced != Cal.key(week) && RecapEngine.statsFor(d, from: week, to: Cal.addDays(week, 6)).hasData
        let y = RecapEngine.annualPeriodYear(today)
        let showAnnual: Bool = { guard d.enabled, let y, d.annualHidden != y else { return false }
            let a = Cal.cal.date(from: DateComponents(year: y, month: 1, day: 1)) ?? today, b = Cal.cal.date(from: DateComponents(year: y, month: 12, day: 31)) ?? today
            return RecapEngine.statsFor(d, from: a, to: b).hasData }()
        VStack(spacing: 8) {
            if showAnnual, let y { card("Hydrogen Annual \(y)", "Every visit tells a story.", "Open") { store.recapJump = "annual"; store.settingsSection = "recap" } dismiss: { store.recapChange { $0.annualHidden = y } } }
            if newWeek { card("Your Hydrogen Weekly is ready", "Seven days. Countless discoveries.", "See your week") { store.recapJump = "weekly"; store.settingsSection = "recap" } dismiss: { store.recapChange { $0.weeklyAnnounced = Cal.key(week) } } }
        }.frame(maxWidth: 420)
    }
    private func card(_ t: String, _ s: String, _ a: String, open: @escaping () -> Void, dismiss: @escaping () -> Void) -> some View {
        HStack { VStack(alignment: .leading, spacing: 2) { Text(t).font(.subheadline.bold()); Text(s).font(.caption); Text(a).font(.caption.bold()) }.foregroundColor(.white); Spacer()
            Button(action: dismiss) { Image(systemName: "xmark").foregroundColor(.white) }.accessibilityLabel("Dismiss") }
            .padding(12).background(LinearGradient(colors: [Color(red: 0.36, green: 0.29, blue: 0.86), Color(red: 0.12, green: 0.61, blue: 0.88)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 16)).onTapGesture(perform: open)
    }
}
