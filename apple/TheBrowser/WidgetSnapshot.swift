import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Writes the small snapshot the Home Screen widgets read (bookmarks and most-visited sites). No private-tab data is ever included.
enum WidgetSnapshot {
    private struct Item: Codable { var title: String; var url: String }
    private struct Snap: Codable { var bookmarks: [Item]; var frequent: [Item] }
    static func write(bookmarks: [Bookmark], history: [HistoryEntry], enabled: Bool) {
        guard let d = UserDefaults(suiteName: "group.com.thebrowser.hydrogen") else { return }   // nil when the App Group is not provisioned
        let bm = bookmarks.prefix(6).map { Item(title: $0.title, url: $0.url) }
        var counts: [String: Int] = [:]
        if enabled { for h in history { if let host = AirTrafficControl.host(of: h.url) { counts[host.replacingOccurrences(of: "www.", with: ""), default: 0] += 1 } } }
        let freq = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(6).map { Item(title: $0.key, url: "https://" + $0.key) }
        if let data = try? JSONEncoder().encode(Snap(bookmarks: Array(bm), frequent: Array(freq))) { d.set(data, forKey: "widgetSnapshot") }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
