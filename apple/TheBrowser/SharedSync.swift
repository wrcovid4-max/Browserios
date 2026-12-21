import Foundation

/// The versioned, platform-neutral sync document shared with Hydrogen for Android (and a future Mac app). The JSON layout is identical.
/// Nothing here talks to a server: the file moves through a folder the person already syncs (Files / iCloud Drive).
enum SharedSync {
    static let format = "hydrogen-sync"
    static let version = 1

    struct SBookmark: Codable, Hashable { var id: String; var url: String; var title: String; var folder = ""; var favourite = false; var updated: Int64; var deleted = false }
    struct SSpace: Codable, Hashable { var id: String; var name: String; var colorArgb: Int64; var emoji: String; var updated: Int64; var deleted = false }
    struct SSetting: Codable, Hashable { var value: String; var updated: Int64 }
    struct Doc: Codable {
        var format = SharedSync.format; var version = SharedSync.version; var deviceId: String; var platform = "ios"; var generatedAt: Int64
        var bookmarks: [SBookmark] = []; var spaces: [SSpace] = []; var settings: [String: SSetting] = [:]
    }
    /// Remembers when each synced item last changed on this device, so a merge can tell newer from older.
    struct Ledger: Codable { var entries: [String: Entry] = [:]
        struct Entry: Codable { var hash: Int; var updated: Int64 }
        mutating func touch(_ key: String, _ content: String, _ now: Int64) -> Int64 {
            let h = StableHash.of(content)
            if let e = entries[key], e.hash == h { return e.updated }
            entries[key] = Entry(hash: h, updated: now); return now
        }
    }
    enum StableHash { static func of(_ s: String) -> Int { var h = 5381; for u in s.unicodeScalars { h = ((h << 5) &+ h) &+ Int(u.value) }; return h } }

    struct Conflict { var kind: String; var id: String; var winner: String; var reason: String }
    struct MergeResult { var doc: Doc; var conflicts: [Conflict]; var duplicatesRemoved: Int }
    struct Incompatible: Error { var message: String }

    static let compatibleSettings = ["searchEngine", "defaultZoom", "trackingProtection", "searchSuggestions", "searchBarPosition"]

    static func parse(_ data: Data) throws -> Doc {
        guard let d = try? JSONDecoder().decode(Doc.self, from: data), d.format == format else { throw Incompatible(message: "This is not a Hydrogen sync file.") }
        if d.version > version { throw Incompatible(message: "This sync file is from a newer Hydrogen (format \(d.version)). Update Hydrogen to read it.") }
        return d
    }
    static func encode(_ d: Doc) -> Data? { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; return try? e.encode(d) }

    private static func settingValues(_ s: Settings) -> [String: String] {
        ["searchEngine": s.searchEngine, "defaultZoom": String(s.defaultZoom), "trackingProtection": String(s.trackingProtection),
         "searchSuggestions": String(s.searchSuggestions), "searchBarPosition": s.searchBarPosition]
    }

    /// This device's document. Private Spaces and anything switched off in Settings stay out.
    static func export(_ s: BrowserState, _ f: FeatureSettings, ledger: inout Ledger, deviceId: String, now: Int64) -> Doc {
        var bms: [SBookmark] = []
        if f.syncBookmarks {
            let pid = s.spaces.first(where: { $0.id == s.activeSpaceId })?.profileId ?? "default"
            for b in s.bookmarks where b.profileId == pid || b.profileId == "default" {
                bms.append(SBookmark(id: b.id, url: b.url, title: b.title, folder: b.folder, favourite: false, updated: ledger.touch("b:" + b.id, "\(b.url)|\(b.title)|\(b.folder)", now)))
            }
        }
        var sps: [SSpace] = []
        if f.syncSpaces { for sp in s.spaces where PrivacyRules.spaceIsSyncable(f, sp.id) { sps.append(SSpace(id: sp.id, name: sp.name, colorArgb: sp.colorArgb, emoji: sp.emoji, updated: ledger.touch("s:" + sp.id, "\(sp.name)|\(sp.colorArgb)|\(sp.emoji)", now))) } }
        var st: [String: SSetting] = [:]
        if f.syncSettings { for (k, v) in settingValues(s.settings) { st[k] = SSetting(value: v, updated: ledger.touch("p:" + k, v, now)) } }
        return Doc(deviceId: deviceId, generatedAt: now, bookmarks: bms, spaces: sps, settings: st)
    }

    /// Newest change wins. Equal timestamps with different content are settled by device id (the same on both sides) and reported.
    static func merge(_ local: Doc, _ remote: Doc) -> MergeResult {
        var conflicts: [Conflict] = []
        func byId<T>(_ a: [T], _ b: [T], id: (T) -> String, upd: (T) -> Int64, same: (T, T) -> Bool, kind: String) -> [T] {
            var order: [String] = []; var out: [String: T] = [:]
            for x in a { if out[id(x)] == nil { order.append(id(x)) }; out[id(x)] = x }
            for r in b {
                guard let l = out[id(r)] else { order.append(id(r)); out[id(r)] = r; continue }
                if same(l, r) { continue }
                let takeRemote = upd(r) > upd(l) || (upd(r) == upd(l) && remote.deviceId > local.deviceId)
                conflicts.append(Conflict(kind: kind, id: id(r), winner: takeRemote ? "remote" : "local", reason: upd(r) == upd(l) ? "same time, resolved by device order" : "newer change won"))
                if takeRemote { out[id(r)] = r }
            }
            return order.compactMap { out[$0] }
        }
        let b1 = byId(local.bookmarks, remote.bookmarks, id: { $0.id }, upd: { $0.updated }, same: { "\($0.url)|\($0.title)|\($0.folder)|\($0.deleted)" == "\($1.url)|\($1.title)|\($1.folder)|\($1.deleted)" }, kind: "bookmark")
        let s1 = byId(local.spaces, remote.spaces, id: { $0.id }, upd: { $0.updated }, same: { "\($0.name)|\($0.colorArgb)|\($0.emoji)|\($0.deleted)" == "\($1.name)|\($1.colorArgb)|\($1.emoji)|\($1.deleted)" }, kind: "space")
        var settings = local.settings
        for (k, r) in remote.settings {
            guard let l = settings[k] else { settings[k] = r; continue }
            if l.value != r.value {
                let takeRemote = r.updated > l.updated || (r.updated == l.updated && remote.deviceId > local.deviceId)
                conflicts.append(Conflict(kind: "setting", id: k, winner: takeRemote ? "remote" : "local", reason: r.updated == l.updated ? "same time, resolved by device order" : "newer change won"))
                if takeRemote { settings[k] = r }
            }
        }
        // duplicate prevention: the same address in the same folder is one bookmark (newest kept)
        var removed = 0; var seen: [String: SBookmark] = [:]; var tombstones: [SBookmark] = []
        for b in b1.sorted(by: { $0.updated > $1.updated }) {
            if b.deleted { tombstones.append(b); continue }
            let key = ImportTools.normalUrl(b.url) + "|" + b.folder.lowercased()
            if seen[key] != nil { removed += 1 } else { seen[key] = b }
        }
        let merged = (Array(seen.values) + tombstones).sorted { $0.title.lowercased() < $1.title.lowercased() }
        return MergeResult(doc: Doc(deviceId: local.deviceId, platform: local.platform, generatedAt: max(local.generatedAt, remote.generatedAt), bookmarks: merged, spaces: s1, settings: settings), conflicts: conflicts, duplicatesRemoved: removed)
    }

    /// Writes a merged document into local state. Deleted items are removed; nothing else on the device is touched.
    static func apply(_ s: inout BrowserState, _ d: Doc, _ f: FeatureSettings) {
        if f.syncBookmarks {
            var haveKey = Set(s.bookmarks.map { ImportTools.normalUrl($0.url) + "|" + $0.folder.lowercased() })
            for b in d.bookmarks {
                if b.deleted { s.bookmarks.removeAll { $0.id == b.id }; continue }
                if let i = s.bookmarks.firstIndex(where: { $0.id == b.id }) { s.bookmarks[i].url = b.url; s.bookmarks[i].title = b.title; s.bookmarks[i].folder = b.folder; continue }
                let key = ImportTools.normalUrl(b.url) + "|" + b.folder.lowercased()
                if haveKey.insert(key).inserted { s.bookmarks.append(Bookmark(id: b.id, profileId: "default", url: b.url, title: b.title, folder: b.folder)) }
            }
        }
        if f.syncSpaces {
            for r in d.spaces where PrivacyRules.spaceIsSyncable(f, r.id) {
                if r.deleted { if s.spaces.count > 1 { s.spaces.removeAll { $0.id == r.id } }; continue }
                if let i = s.spaces.firstIndex(where: { $0.id == r.id }) { s.spaces[i].name = r.name; s.spaces[i].colorArgb = r.colorArgb; s.spaces[i].emoji = r.emoji }
                else { s.spaces.append(Space(id: r.id, name: r.name, colorArgb: r.colorArgb, emoji: r.emoji, profileId: "default")) }
            }
        }
        if f.syncSettings {
            for (k, v) in d.settings {
                switch k {
                case "searchEngine": s.settings.searchEngine = v.value
                case "defaultZoom": if let z = Int(v.value), (50...300).contains(z) { s.settings.defaultZoom = z }
                case "trackingProtection": if let b = Bool(v.value) { s.settings.trackingProtection = b }
                case "searchSuggestions": if let b = Bool(v.value) { s.settings.searchSuggestions = b }
                case "searchBarPosition": if ["top", "bottom"].contains(v.value) { s.settings.searchBarPosition = v.value }
                default: break   // settings from newer platforms are ignored, never guessed
                }
            }
        }
    }
}
