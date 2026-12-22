import WidgetKit
import SwiftUI

// Home Screen widgets: Search, Quick actions, Bookmarks, Frequent sites. They open Hydrogen through hydrogen:// links.
// Bookmarks and Frequent sites read a small snapshot the app writes into the shared App Group when it goes to the background.
// Private tabs are never bookmarked or counted, so none can appear here. Without the App Group (an unsigned build) they show a hint.

private let group = "group.com.thebrowser.hydrogen"
struct SnapshotItem: Codable, Hashable { var title: String; var url: String }
struct Snapshot: Codable { var bookmarks: [SnapshotItem] = []; var frequent: [SnapshotItem] = [] }
private func loadSnapshot() -> Snapshot? {
    guard let d = UserDefaults(suiteName: group)?.data(forKey: "widgetSnapshot") else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: d)
}
private func link(_ url: String) -> URL { var c = URLComponents(); c.scheme = "hydrogen"; c.host = "open"; c.queryItems = [URLQueryItem(name: "url", value: url)]; return c.url ?? URL(string: "hydrogen://open")! }

struct Entry: TimelineEntry { let date: Date; let snap: Snapshot? }
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snap: Snapshot(bookmarks: [SnapshotItem(title: "Dawn", url: "https://dawn.com")], frequent: [])) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: Date(), snap: loadSnapshot())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [Entry(date: Date(), snap: loadSnapshot())], policy: .after(Date().addingTimeInterval(3600)))) }
}

struct SearchWidgetView: View {
    var body: some View {
        Link(destination: URL(string: "hydrogen://search")!) {
            HStack { Image(systemName: "magnifyingglass"); Text("Search or type an address").lineLimit(1); Spacer(); Text("H").bold() }
                .foregroundColor(.secondary).padding()
        }
    }
}
struct ActionsWidgetView: View {
    private let items = [("New tab", "plus", "hydrogen://new-tab"), ("Private", "eyeglasses", "hydrogen://private-tab"), ("Search", "magnifyingglass", "hydrogen://search"), ("Downloads", "arrow.down.circle", "hydrogen://downloads")]
    var body: some View {
        HStack(spacing: 8) { ForEach(items, id: \.0) { it in Link(destination: URL(string: it.2)!) { VStack(spacing: 4) { Image(systemName: it.1).font(.title3); Text(it.0).font(.caption2) }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 12)) } } }.padding(8)
    }
}
struct ListWidgetView: View {
    let title: String; let items: [SnapshotItem]; let empty: String; @Environment(\.widgetFamily) var family
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.bold())
            if items.isEmpty { Text(empty).font(.caption).foregroundColor(.secondary) }
            ForEach(Array(items.prefix(family == .systemSmall ? 3 : 6)), id: \.self) { i in Link(destination: link(i.url)) { Text(i.title.isEmpty ? i.url : i.title).font(.caption).lineLimit(1).padding(6).frame(maxWidth: .infinity, alignment: .leading).background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 8)) } }
            Spacer(minLength: 0)
        }.padding(10)
    }
}
private struct Bg: ViewModifier { func body(content: Content) -> some View { if #available(iOS 17.0, *) { content.containerBackground(.background, for: .widget) } else { content } } }

struct SearchWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "HydrogenSearch", provider: Provider()) { _ in SearchWidgetView().modifier(Bg()) }.configurationDisplayName("Hydrogen search").description("Search or open an address in Hydrogen.").supportedFamilies([.systemSmall, .systemMedium]) } }
struct ActionsWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "HydrogenActions", provider: Provider()) { _ in ActionsWidgetView().modifier(Bg()) }.configurationDisplayName("Quick actions").description("New tab, private tab, search and downloads.").supportedFamilies([.systemMedium]) } }
struct BookmarksWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "HydrogenBookmarks", provider: Provider()) { e in ListWidgetView(title: "Bookmarks", items: e.snap?.bookmarks ?? [], empty: e.snap == nil ? "Open Hydrogen once to fill this widget." : "No bookmarks yet.").modifier(Bg()) }.configurationDisplayName("Bookmarks").description("Your favourite bookmarks.").supportedFamilies([.systemSmall, .systemMedium, .systemLarge]) } }
struct FrequentWidget: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "HydrogenFrequent", provider: Provider()) { e in ListWidgetView(title: "Frequent sites", items: e.snap?.frequent ?? [], empty: e.snap == nil ? "Open Hydrogen once to fill this widget." : "Visit a few sites and they will show up here.").modifier(Bg()) }.configurationDisplayName("Frequent sites").description("Websites you visit most.").supportedFamilies([.systemSmall, .systemMedium, .systemLarge]) } }

@main struct HydrogenWidgetBundle: WidgetBundle { var body: some Widget { SearchWidget(); ActionsWidget(); BookmarksWidget(); FrequentWidget() } }
