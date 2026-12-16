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
/// ZIP files are not opened here: tap the ZIP in the Files app to unzip it, then pick the files inside.
enum BrowserImport {
    static func parse(name: String, data: Data, profileId: String) -> BrowserImportResult {
        if data.starts(with: [0x50, 0x4B]) { return BrowserImportResult(notes: ["\(name) is a ZIP file. Open it in the Files app to unzip it, then choose the files inside."]) }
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

struct ImportSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var source = "Chrome"
    @State private var picking = false
    @State private var result: BrowserImportResult?
    @State private var wantBookmarks = true, wantHistory = true, wantPasswords = false
    private let sources = ["Chrome", "Safari", "Arc", "Dia", "Firefox", "Edge", "Brave", "Other"]

    private func howTo(_ s: String) -> String {
        switch s {
        case "Chrome": return "Bookmarks: on a computer, open Chrome's Bookmark Manager, tap ⋮ and choose Export bookmarks. History: Google Takeout can export your Chrome history; choose the BrowserHistory file. Passwords: Google Password Manager → Settings → Export."
        case "Safari": return "On a Mac, use File → Export → Bookmarks. Newer Safari also has File → Export Browsing Data to File, which makes a ZIP: unzip it in the Files app and choose the files inside. Passwords: in the Passwords app choose File → Export All Passwords."
        case "Arc": return "Hydrogen reads Arc's sidebar file, StorableSidebar.json (on a Mac, in Library/Application Support/Arc). Pinned and saved tabs come in as bookmarks. Best effort: Arc can change that file; history is not available from it."
        case "Dia": return "Dia is built on Chromium. If Dia offers a bookmarks export, choose that file. If not, export from the browser you used before Dia."
        case "Firefox": return "Bookmarks: Library → Bookmarks → Manage → Import and Backup → Export Bookmarks to HTML. Passwords: about:logins → ⋯ → Export Logins. Firefox has no history export."
        case "Edge": return "Favourites: Favorites menu → ⋯ → Export favorites. Passwords: Settings → Profiles → Passwords → ⋯ → Export passwords."
        case "Brave": return "Same as Chrome: Bookmark Manager → Export bookmarks, and Settings → Autofill → Passwords → Export."
        default: return "Hydrogen reads bookmark HTML, Chromium Bookmarks files, Firefox backups, history JSON and password CSV files."
        }
    }

    var body: some View {
        Form {
            Section { Text("Bring your bookmarks, history and saved passwords from another browser. Export them there (steps below), choose the files, and check what was found before anything is added. Everything stays on this device; items you already have are skipped, and everything goes into your current Profile.").font(.footnote) }
            Section("1. Which browser are you coming from?") {
                Picker("Browser", selection: $source) { ForEach(sources, id: \.self) { Text($0) } }
                Text(howTo(source)).font(.footnote)
                Text("Menu names can differ between versions of each browser.").font(.caption2).foregroundColor(.secondary)
            }
            Section("2. Choose the exported files") {
                Button("Choose files") { picking = true }
                Text("You can pick several at once. Hydrogen looks at what is inside each file, not at its name.").font(.caption2)
            }
            if let r = result {
                Section("3. Check and import") {
                    if r.isEmpty { Text("Nothing Hydrogen could read was found.").font(.footnote) }
                    if !r.bookmarks.isEmpty { Toggle("Bookmarks (\(r.bookmarks.count))", isOn: $wantBookmarks) }
                    if !r.history.isEmpty { Toggle("History (\(r.history.count))", isOn: $wantHistory) }
                    if !r.passwords.isEmpty {
                        Toggle("Passwords (\(r.passwords.count))", isOn: $wantPasswords)
                        Text("Saved into Hydrogen's protected vault. Password files are plain text: delete the file after importing.").font(.caption2)
                    }
                    ForEach(Array(Set(r.notes)).sorted(), id: \.self) { Text("• \($0)").font(.caption2).foregroundColor(.secondary) }
                    if !r.isEmpty {
                        Button("Import") { store.importFromBrowser(r, bookmarks: wantBookmarks, history: wantHistory, passwords: wantPasswords); result = nil }
                            .disabled(!((wantBookmarks && !r.bookmarks.isEmpty) || (wantHistory && !r.history.isEmpty) || (wantPasswords && !r.passwords.isEmpty)))
                    }
                }
            }
        }
        .formStyle(.grouped).navigationTitle("Import from another browser")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.item], allowsMultipleSelection: true) { res in
            guard case .success(let urls) = res else { return }
            let pid = store.activeSpace.profileId
            var all = BrowserImportResult()
            for u in urls {
                let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: u), d.count <= 64 * 1024 * 1024 { all.add(BrowserImport.parse(name: u.lastPathComponent, data: d, profileId: pid)) }
                else { all.notes.append("\(u.lastPathComponent) could not be read or is larger than 64 MB.") }
            }
            wantBookmarks = !all.bookmarks.isEmpty; wantHistory = !all.history.isEmpty; wantPasswords = false
            result = all
        }
    }
}
