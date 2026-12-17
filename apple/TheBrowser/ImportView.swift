import SwiftUI
import UniformTypeIdentifiers

struct ImportSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var source: String = "Chrome"
    @State private var picking: Bool = false
    @State private var result: BrowserImportResult? = nil
    @State private var wantBookmarks: Bool = true
    @State private var wantHistory: Bool = true
    @State private var wantPasswords: Bool = false
    private let sources: [String] = ["Chrome", "Safari", "Arc", "Dia", "Firefox", "Edge", "Brave", "Other"]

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

    private var canImport: Bool {
        guard let r = result else { return false }
        return (wantBookmarks && !r.bookmarks.isEmpty) || (wantHistory && !r.history.isEmpty) || (wantPasswords && !r.passwords.isEmpty)
    }

    private func handle(_ urls: [URL]) {
        let pid = store.activeSpace.profileId
        var all = BrowserImportResult()
        for u in urls {
            let ok = u.startAccessingSecurityScopedResource()
            let data = try? Data(contentsOf: u)
            if ok { u.stopAccessingSecurityScopedResource() }
            if let d = data, d.count <= 64 * 1024 * 1024 {
                all.add(BrowserImport.parse(name: u.lastPathComponent, data: d, profileId: pid))
            } else {
                all.notes.append("\(u.lastPathComponent) could not be read or is larger than 64 MB.")
            }
        }
        wantBookmarks = !all.bookmarks.isEmpty
        wantHistory = !all.history.isEmpty
        wantPasswords = false
        result = all
    }

    private var intro: some View {
        Section {
            Text("Bring your bookmarks, history and saved passwords from another browser. Export them there (steps below), choose the files, and check what was found before anything is added. Everything stays on this device; items you already have are skipped, and everything goes into your current Profile.").font(.footnote)
        }
    }

    private var sourceSection: some View {
        Section("1. Which browser are you coming from?") {
            Picker("Browser", selection: $source) {
                ForEach(sources, id: \.self) { name in Text(name).tag(name) }
            }
            Text(howTo(source)).font(.footnote)
            Text("Menu names can differ between versions of each browser.").font(.caption2).foregroundColor(.secondary)
        }
    }

    private var pickSection: some View {
        Section("2. Choose the exported files") {
            Button("Choose files") { picking = true }
            Text("You can pick several at once. Hydrogen looks at what is inside each file, not at its name.").font(.caption2)
        }
    }

    private func reviewSection(_ r: BrowserImportResult) -> some View {
        Section("3. Check and import") {
            if r.isEmpty { Text("Nothing Hydrogen could read was found.").font(.footnote) }
            if !r.bookmarks.isEmpty { Toggle("Bookmarks (\(r.bookmarks.count))", isOn: $wantBookmarks) }
            if !r.history.isEmpty { Toggle("History (\(r.history.count))", isOn: $wantHistory) }
            if !r.passwords.isEmpty {
                Toggle("Passwords (\(r.passwords.count))", isOn: $wantPasswords)
                Text("Saved into Hydrogen's protected vault. Password files are plain text: delete the file after importing.").font(.caption2)
            }
            ForEach(Array(Set(r.notes)).sorted(), id: \.self) { note in
                Text("• " + note).font(.caption2).foregroundColor(.secondary)
            }
            if !r.isEmpty {
                Button("Import") {
                    store.importFromBrowser(r, bookmarks: wantBookmarks, history: wantHistory, passwords: wantPasswords)
                    result = nil
                }
                .disabled(!canImport)
            }
        }
    }

    var body: some View {
        Form {
            intro
            sourceSection
            pickSection
            if let r = result { reviewSection(r) }
        }
        .formStyle(.grouped).buttonStyle(SpringRowButtonStyle())
        .navigationTitle("Import from another browser")
        .fileImporter(isPresented: $picking, allowedContentTypes: [UTType.item], allowsMultipleSelection: true) { res in
            if case .success(let urls) = res { handle(urls) }
        }
    }
}
