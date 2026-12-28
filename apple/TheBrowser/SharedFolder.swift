import SwiftUI

/// A bookmark folder as plain text, so it can be sent through any app and added on another phone. Same format as Android.
enum SharedFolder {
    static let header = "HYDROGEN-FOLDER:"
    private static let limit = 500

    struct Folder { let name: String; let items: [(title: String, url: String)] }

    static func encode(_ name: String, _ items: [(title: String, url: String)]) -> String {
        var out = header + clean(name) + "\n"
        for i in items.filter({ web($0.url) }).prefix(limit) { out += "\(clean(i.title))\t\(i.url)\n" }
        return out
    }

    /// nil unless the text is a shared folder with at least one web link.
    static func parse(_ text: String) -> Folder? {
        let lines = text.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isNewline).map(String.init)
        guard let first = lines.first, first.hasPrefix(header) else { return nil }
        let name = clean(String(first.dropFirst(header.count)))
        var seen = Set<String>(), items: [(title: String, url: String)] = []
        for line in lines.dropFirst() {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            let url = (parts.last ?? "").trimmingCharacters(in: .whitespaces)
            guard web(url), seen.insert(url).inserted else { continue }
            let title = clean(parts.dropLast().joined(separator: " "))
            items.append((title.isEmpty ? url : title, url))
            if items.count == limit { break }
        }
        return items.isEmpty ? nil : Folder(name: name.isEmpty ? "Shared folder" : name, items: items)
    }

    private static func web(_ u: String) -> Bool { (u.hasPrefix("https://") || u.hasPrefix("http://")) && !u.contains(where: \.isWhitespace) }
    private static func clean(_ s: String) -> String { String(s.split(whereSeparator: { $0 == "\t" || $0.isNewline }).joined(separator: " ").trimmingCharacters(in: .whitespaces).prefix(200)) }
}

/// Paste a folder someone sent you, check what is in it, then add it.
struct AddSharedFolderView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        let folder = SharedFolder.parse(text)
        NavigationStack {
            Form {
                Section("Paste the shared folder") {
                    TextEditor(text: $text).frame(minHeight: 120).autocorrectionDisabled()
                    PasteButton(payloadType: String.self) { strings in Task { @MainActor in text = strings.first ?? "" } }
                }
                if let folder {
                    Section("\(folder.name): \(folder.items.count) link\(folder.items.count == 1 ? "" : "s")") {
                        ForEach(folder.items, id: \.url) { i in VStack(alignment: .leading) { Text(i.title).lineLimit(1); Text(i.url).font(.caption).foregroundStyle(.secondary).lineLimit(1) } }
                    }
                } else if !text.isEmpty { Text("That isn't a Hydrogen shared folder.").foregroundStyle(.secondary) }
            }
            .navigationTitle("Add a shared folder")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add") { if let folder { store.addSharedFolder(folder) }; dismiss() }.disabled(folder == nil) }
            }
        }.frame(minWidth: 380, minHeight: 420)
    }
}

extension BrowserStore {
    func addSharedFolder(_ folder: SharedFolder.Folder) {
        let pid = activeSpace.profileId
        guard PrivacyRules.mayAddBookmark(state.settings.features, tabIsPrivate: false) else { banner = "Bookmarks are turned off in Settings."; return }
        let have = Set(state.bookmarks.filter { $0.profileId == pid }.map(\.url))
        let fresh = folder.items.filter { !have.contains($0.url) }.map { Bookmark(id: UUID().uuidString, profileId: pid, url: $0.url, title: $0.title, folder: folder.name) }
        state.bookmarks += fresh
        banner = "Added \(fresh.count) links to \"\(folder.name)\"." + (fresh.count < folder.items.count ? " The rest were already bookmarked." : "")
    }
}
