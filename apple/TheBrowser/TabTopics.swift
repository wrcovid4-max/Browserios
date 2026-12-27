import Foundation
import SwiftUI

/// Rule-based tab topics: work offline and send nothing anywhere. Same word lists as Hydrogen on Android.
struct TopicProposal: Identifiable {
    let id = UUID()
    var name: String
    var tabIds: [String]
}

enum TabTopics {
    private static let topics: [(String, [String])] = [
        ("Travel", ["booking.", "airbnb", "expedia", "tripadvisor", "skyscanner", "kayak", "agoda", "flight", "hotel", "airline", "visa", "itinerary", "travel", "trip", "tourism", "resort", "hostel"]),
        ("Shopping", ["amazon", "daraz", "ebay", "aliexpress", "olx", "shop", "cart", "checkout", "store", "deal", "price", "buy"]),
        ("Video & Music", ["youtube", "netflix", "spotify", "twitch", "soundcloud", "vimeo", "video", "music", "podcast", "playlist"]),
        ("News", ["news", "dawn.", "bbc", "cnn", "reuters", "tribune", "geo.tv", "aljazeera", "nytimes", "theguardian"]),
        ("Social", ["facebook", "instagram", "twitter", "x.com", "reddit", "linkedin", "tiktok", "whatsapp", "snapchat", "discord", "telegram"]),
        ("Work", ["docs.google", "drive.google", "notion", "slack", "github", "gitlab", "atlassian", "office.com", "sheets", "trello", "asana", "zoom"]),
        ("Study", ["wikipedia", "khanacademy", "coursera", "udemy", "edx", "savemyexams", "cambridge", "tutorial", "course", "lesson", "revision", "past paper"]),
        ("Tech", ["macrumors", "9to5mac", "appleinsider", "theverge", "techcrunch", "android", "iphone", "ios ", "gadget"]),
        ("Money", ["hbl.", "bank", "paypal", "easypaisa", "jazzcash", "wise.com", "invest", "stock", "crypto"]),
        ("Food", ["foodpanda", "kfc", "mcdonald", "recipe", "restaurant", "menu", "pizza", "burger"]),
    ]

    /// Groups tabs by the topic whose words they match most. Only topics with 2 or more tabs are returned.
    static func byRules(_ tabs: [BrowserTab]) -> [TopicProposal] {
        var order: [String] = []
        var buckets: [String: [String]] = [:]
        for t in tabs {
            let text = ((AirTrafficControl.host(of: t.url) ?? "") + " " + t.displayTitle + " " + t.url).lowercased()
            var best: (String, Int)? = nil
            for (name, words) in topics {
                let n = words.filter { text.contains($0) }.count
                if n > 0, n > (best?.1 ?? 0) { best = (name, n) }
            }
            if let b = best { if buckets[b.0] == nil { order.append(b.0) }; buckets[b.0, default: []].append(t.id) }
        }
        return order.compactMap { name in (buckets[name]?.count ?? 0) >= 2 ? TopicProposal(name: name, tabIds: buckets[name]!) : nil }
    }
}

/// Review the proposed groups, rename them, then apply. Nothing changes until Apply.
struct OrganizeTabsView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State var proposals: [TopicProposal]

    var body: some View {
        NavigationStack {
            Form {
                if proposals.isEmpty {
                    Text("No topics found. Open a few more tabs on the same subject and try again.")
                } else {
                    ForEach($proposals) { $p in
                        Section {
                            TextField("Group name", text: $p.name)
                            ForEach(p.tabIds, id: \.self) { id in
                                if let t = store.tab(id) { Text("• " + t.displayTitle).font(.caption).lineLimit(1) }
                            }
                        } header: { Text("\(p.tabIds.count) tabs") }
                    }
                }
                Section { Text("Simple word rules on this device group your tabs. Nothing is sent anywhere.").font(.caption) }
            }
            .navigationTitle("Organize tabs by topic")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Apply") { store.applyTopics(proposals); dismiss() }.disabled(proposals.isEmpty) }
            }
        }
    }
}

/// The "Did you know?" loading screen shown while a page from the start page begins to load.
struct LoadingCoverView: View {
    @EnvironmentObject var store: BrowserStore
    @ObservedObject var session: WebSession
    let tabId: String
    @State private var fact = FunFacts.random()
    @State private var pulse = false
    @State private var wave = 0.0
    @State private var level = 0.0

    var body: some View {
        ZStack {
            Rectangle().fill(.background)
            let circle = store.state.settings.progressStyle == "circle"
            let ringColor = Color.fromSetting(store.state.settings.progressBarColor) ?? Color.accentColor
            ZStack {
                // Circle style: a wavy circle runs around the logo and the fun fact.
                if circle {
                    WavyCircle(phase: wave).stroke(ringColor.opacity(0.18), style: StrokeStyle(lineWidth: 6, lineCap: .round)).frame(width: 300, height: 300)
                    WavyCircle(phase: wave).trim(from: 0, to: CGFloat(min(max(session.progress, 0.04), 1))).stroke(ringColor, style: StrokeStyle(lineWidth: 6, lineCap: .round)).frame(width: 300, height: 300)
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: session.progress)
                }
                VStack(spacing: circle ? 12 : 18) {
                    if store.state.settings.progressStyle == "fill" {
                        LogoFill(level: level, size: 160, useAppIcon: store.state.settings.fillUsesAppIcon)
                    } else {
                        Image("HydrogenMark").resizable().scaledToFit().frame(width: 56, height: 56).opacity(pulse ? 1 : 0.45)
                    }
                    if store.state.settings.funFacts {
                        VStack(spacing: 4) {
                            Text("Did you know?").font(.subheadline.bold()).foregroundColor(.accentColor)
                            Text(fact).font(circle ? .caption : .callout).multilineTextAlignment(.center).foregroundColor(.secondary).lineLimit(circle ? 6 : nil)
                        }.padding(.horizontal, circle ? 0 : 32)
                    }
                }.frame(maxWidth: circle ? 210 : 360)
            }
        }
        .transition(.opacity)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
            withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) { wave = 2 * Double.pi }
            level = ConnectionGuess.fillStart
            fill(to: session.progress)
        }
        .onChange(of: session.progress) { p in fill(to: p); if p >= 0.45 { lift() } }
        .task { try? await Task.sleep(nanoseconds: 6_000_000_000); lift() } // safety net
    }

    /// The cover lifts once the page is 45% loaded, so the logo is full by then.
    private func fill(to progress: Double) {
        let start = ConnectionGuess.fillStart
        let target = progress >= 0.45 ? 1 : start + (1 - start) * (progress / 0.45) * 0.85
        if target > level { withAnimation(.easeInOut(duration: 0.7)) { level = target } }
    }

    private func lift() {
        Task { @MainActor in
            // Fill logo stays a little longer so it can be seen reaching the top.
            try? await Task.sleep(nanoseconds: store.state.settings.progressStyle == "fill" ? 900_000_000 : 350_000_000)
            withAnimation(.easeOut(duration: 0.3)) { if store.coverTabId == tabId { store.coverTabId = nil } }
        }
    }
}


/// A circle with a gentle wave along its edge. The wave travels as [phase] animates; the arc can be trimmed to show progress.
struct WavyCircle: Shape {
    var phase: Double
    var waves = 14
    var amplitude: CGFloat = 4
    var animatableData: Double { get { phase } set { phase = newValue } }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2 - amplitude
        let steps = 240
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let angle = t * 2 * Double.pi - Double.pi / 2
            let rr = r + amplitude * CGFloat(sin(t * Double(waves) * 2 * Double.pi + phase))
            let pt = CGPoint(x: c.x + rr * CGFloat(cos(angle)), y: c.y + rr * CGFloat(sin(angle)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}
