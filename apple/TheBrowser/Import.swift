import SwiftUI
import UniformTypeIdentifiers

/// What was found in the files the person picked. Nothing is stored until they confirm.
struct BrowserImportResult {
    var bookmarks: [Bookmark] = []
    var history: [HistoryEntry] = []
    var passwords: [Credential] = []
    var notes: [String] = []
    var isEmpty: Bool { bookmarks.isEmpty && history.isEmpty && passwords.isEmpty }
    mutating func add(_ o: BrowserImportResult) { bookmarks += o.bookmarks; history += o.history; passwords += o.passwords; notes += o.notes }
}

/// Reads what other browsers can export (Chrome, Safari, Arc, Dia, Firefox, Edge, Brave…) by looking inside each file:
/// Netscape bookmark HTML, Chromium "Bookmarks" JSON, Firefox bookmark backups, Google Takeout / Safari history JSON,
/// Arc's sidebar file and password CSV. Best effort: browsers change their export formats. Unknown files are reported, never guessed.
/// ZIP files are opened and each file inside is read the same way.
enum BrowserImport {
    static func parse(name: String, data: Data, profileId: String) -> BrowserImportResult {
        if data.starts(with: [0x50, 0x4B]) {
            let wanted = ["json", "html", "htm", "csv", "txt"]
            let files = MiniZip.entries(data, keep: { n in wanted.contains((n as NSString).pathExtension.lowercased()) })
            var r = BrowserImportResult()
            for f in files {
                var sub = parse(name: (f.name as NSString).lastPathComponent, data: f.data, profileId: profileId)
                if sub.isEmpty { sub.notes = [] }   // files inside a ZIP that are not bookmarks, history or passwords are skipped quietly
                r.add(sub)
            }
            if r.isEmpty { r.notes.append("Nothing Hydrogen recognises was found inside \(name).") }
            return r
        }
        let text = (String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF}")).trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return BrowserImportResult(notes: ["\(name) is empty."]) }
        let upper = text.uppercased()
        if text.hasPrefix("<") && (upper.contains("NETSCAPE-BOOKMARK") || upper.contains("<DT>") || upper.contains("<A HREF")) {
            return BrowserImportResult(bookmarks: BookmarksIO.import(text, profileId: profileId))
        }
        if text.hasPrefix("{") || text.hasPrefix("[") { return parseJSON(name: name, text: text, data: data, profileId: profileId) }
        let head = (text.split(separator: "\n").first.map(String.init) ?? "").lowercased()
        if head.contains("password") && (head.contains("url") || head.contains("uri") || head.contains("website") || head.contains("origin")) {
            let pw = CSV.parse(text)
            return pw.isEmpty ? BrowserImportResult(notes: ["\(name) looks like a password file, but no logins could be read from it."]) : BrowserImportResult(passwords: pw)
        }
        return BrowserImportResult(notes: ["Hydrogen did not recognise \(name)."])
    }

    private static func parseJSON(name: String, text: String, data: Data, profileId: String) -> BrowserImportResult {
        guard let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return BrowserImportResult(notes: ["\(name) is not valid JSON."]) }
        var r = BrowserImportResult()
        // Bookmark files have folders ("roots", "children") or Arc's "savedURL"; anything else with web addresses is history.
        if text.contains("\"roots\"") || text.contains("\"children\"") || text.contains("\"savedURL\"") { walkBookmarks(root, folder: "", pid: profileId, out: &r.bookmarks, top: true) }
        else { walkHistory(root, pid: profileId, out: &r.history) }
        if r.isEmpty { r.notes.append("\(name) is JSON, but it holds no bookmarks or history Hydrogen knows how to read.") }
        var seen = Set<String>(); r.bookmarks = r.bookmarks.filter { seen.insert($0.folder + "\u{0}" + $0.url).inserted }
        return r
    }

    private static func str(_ o: [String: Any], _ keys: [String]) -> String? {
        for k in keys { if let v = o[k] as? String, !v.isEmpty { return v } }
        return nil
    }
    private static func isWeb(_ u: String) -> Bool { u.hasPrefix("http://") || u.hasPrefix("https://") }

    private static func walkBookmarks(_ e: Any, folder: String, pid: String, out: inout [Bookmark], top: Bool = false) {
        if let a = e as? [Any] { for x in a { walkBookmarks(x, folder: folder, pid: pid, out: &out) }; return }
        guard let o = e as? [String: Any] else { return }
        let url = str(o, ["url", "uri", "savedURL"])
        let title = str(o, ["name", "title", "savedTitle"]) ?? ""
        if let url, isWeb(url) { out.append(Bookmark(id: UUID().uuidString, profileId: pid, url: url, title: title.isEmpty ? url : title, folder: folder)) }
        let children = o["children"] as? [Any]
        if let children {
            let skip = top || title.isEmpty || ["Bookmarks bar", "Other bookmarks", "Mobile bookmarks", "bookmark_bar", "other", "synced"].contains(title)
            let next = skip ? folder : (folder.isEmpty ? title : folder + " / " + title)
            for c in children { walkBookmarks(c, folder: next, pid: pid, out: &out) }
        }
        for (k, v) in o where k != "children" && (v is [String: Any] || v is [Any]) { walkBookmarks(v, folder: k == "roots" ? "" : folder, pid: pid, out: &out) }
    }

    private static func walkHistory(_ e: Any, pid: String, out: inout [HistoryEntry]) {
        if let a = e as? [Any] { for x in a { walkHistory(x, pid: pid, out: &out) }; return }
        guard let o = e as? [String: Any] else { return }
        if let url = str(o, ["url", "destination_url", "URL", "uri"]), isWeb(url) {
            out.append(HistoryEntry(id: UUID().uuidString, profileId: pid, url: url, title: str(o, ["title", "page_title", "name"]) ?? "", time: timeOf(o)))
        } else { for v in o.values where v is [String: Any] || v is [Any] { walkHistory(v, pid: pid, out: &out) } }
    }

    static func timeOf(_ o: [String: Any]) -> Int64 {
        for k in ["time_usec", "visit_time", "visitTime", "lastVisitTime", "lastVisitedDate", "last_visit_time", "time", "timestamp", "date"] {
            if let n = o[k] as? NSNumber { return toEpochMillis(n.doubleValue) }
        }
        return nowMillis()
    }

    /// Browsers use seconds, milliseconds, microseconds, or microseconds since 1601 (WebKit/Chrome).
    static func toEpochMillis(_ v: Double) -> Int64 {
        if v > 1.0e16 { return Int64(v / 1000.0 - 11_644_473_600_000.0) }
        if v > 1.0e14 { return Int64(v / 1000.0) }
        if v > 1.0e11 { return Int64(v) }
        if v > 1.0e8 { return Int64(v * 1000.0) }
        return nowMillis()
    }
}

