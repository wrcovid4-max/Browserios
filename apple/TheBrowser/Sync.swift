import Foundation
import CryptoKit
import CommonCrypto

/// What the user chose to sync. Sensitive categories default OFF. Passwords, cookies and the Gemini key are never included.
struct SyncScope: Hashable {
    var bookmarks = true, spaces = true, groups = true, rules = true, readingList = true
    var notes = false, history = false
}

/// Same JSON shape and encryption as the Android build, so one sync file works on both.
struct SyncPayload: Codable {
    var version = 1
    var profiles: [Profile] = []
    var bookmarks: [Bookmark] = []
    var spaces: [Space] = []
    var groups: [TabGroup] = []
    var rules: [AtcRule] = []
    var articles: [SavedArticle] = []
    var notes: [Note] = []
    var history: [HistoryEntry] = []

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        profiles = try c.decodeIfPresent([Profile].self, forKey: .profiles) ?? []
        bookmarks = try c.decodeIfPresent([Bookmark].self, forKey: .bookmarks) ?? []
        spaces = try c.decodeIfPresent([Space].self, forKey: .spaces) ?? []
        groups = try c.decodeIfPresent([TabGroup].self, forKey: .groups) ?? []
        rules = try c.decodeIfPresent([AtcRule].self, forKey: .rules) ?? []
        articles = try c.decodeIfPresent([SavedArticle].self, forKey: .articles) ?? []
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        history = try c.decodeIfPresent([HistoryEntry].self, forKey: .history) ?? []
    }
    enum K: String, CodingKey { case version, profiles, bookmarks, spaces, groups, rules, articles, notes, history }
}

enum Sync {
    static func export(_ s: BrowserState, _ scope: SyncScope) -> SyncPayload {
        var p = SyncPayload()
        p.profiles = s.profiles
        if scope.bookmarks { p.bookmarks = s.bookmarks }
        if scope.spaces { p.spaces = s.spaces }
        if scope.groups { p.groups = s.groups }
        if scope.rules { p.rules = s.rules }
        if scope.readingList { p.articles = s.articles }
        if scope.notes { p.notes = s.notes }
        if scope.history { p.history = s.history }
        return p
    }

    /// Union by id; existing local items win. No accounts, no server.
    static func merge(_ local: BrowserState, _ r: SyncPayload) -> BrowserState {
        func union<T>(_ a: [T], _ b: [T], _ id: (T) -> String) -> [T] { a + b.filter { x in !a.contains(where: { id($0) == id(x) }) } }
        var s = local
        s.profiles = union(local.profiles, r.profiles.map { var p = $0; p.dataStoreId = nil; return p }, { $0.id })
        let known = Set(s.profiles.map { $0.id })
        s.spaces = union(local.spaces, r.spaces.filter { known.contains($0.profileId) }, { $0.id })
        s.groups = union(local.groups, r.groups, { $0.id })
        s.rules = union(local.rules, r.rules, { $0.id })
        s.bookmarks = union(local.bookmarks, r.bookmarks.filter { known.contains($0.profileId) }, { $0.id })
        s.articles = union(local.articles, r.articles, { $0.id })
        s.notes = union(local.notes, r.notes, { $0.id })
        s.history = Array(union(local.history, r.history, { $0.id }).sorted { $0.time > $1.time }.prefix(2000))
        return s
    }

    static func toJSON(_ p: SyncPayload) throws -> String { String(data: try JSONEncoder().encode(p), encoding: .utf8) ?? "{}" }
    static func fromJSON(_ s: String) throws -> SyncPayload { try JSONDecoder().decode(SyncPayload.self, from: Data(s.utf8)) }

    // PBKDF2-HMAC-SHA256 (210k) + AES-256-GCM, layout salt(16) | iv(12) | ciphertext | tag(16), base64. Matches Android.
    private static func key(_ pass: String, _ salt: Data) -> SymmetricKey {
        var out = [UInt8](repeating: 0, count: 32)
        let passBytes = Array(pass.utf8)
        _ = salt.withUnsafeBytes { saltPtr in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), passBytes.map { Int8(bitPattern: $0) }, passBytes.count,
                                 saltPtr.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 210_000, &out, 32)
        }
        return SymmetricKey(data: out)
    }

    static func isEncrypted(_ s: String) -> Bool { s.hasPrefix("TBSYNC1:") }

    static func encrypt(_ text: String, _ pass: String) throws -> String {
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        let nonce = AES.GCM.Nonce()
        let sealed = try AES.GCM.seal(Data(text.utf8), using: key(pass, salt), nonce: nonce)
        let blob = salt + Data(nonce) + sealed.ciphertext + sealed.tag
        return "TBSYNC1:" + blob.base64EncodedString()
    }

    static func decrypt(_ text: String, _ pass: String) throws -> String {
        guard let blob = Data(base64Encoded: String(text.dropFirst("TBSYNC1:".count))), blob.count > 44 else { throw GeminiError(message: "Bad file") }
        let salt = blob.prefix(16), iv = blob.dropFirst(16).prefix(12), rest = blob.dropFirst(28)
        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: rest.dropLast(16), tag: rest.suffix(16))
        return String(data: try AES.GCM.open(box, using: key(pass, Data(salt))), encoding: .utf8) ?? ""
    }
}

// MARK: - Netscape bookmark HTML import / export

enum BookmarksIO {
    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    private static func unesc(_ s: String) -> String {
        s.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&amp;", with: "&")
    }

    static func export(_ list: [Bookmark]) -> String {
        var out = "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<META HTTP-EQUIV=\"Content-Type\" CONTENT=\"text/html; charset=UTF-8\">\n<TITLE>Bookmarks</TITLE><H1>Bookmarks</H1><DL><p>\n"
        for (folder, items) in Dictionary(grouping: list, by: { $0.folder }) {
            if !folder.isEmpty { out += "<DT><H3>\(esc(folder))</H3><DL><p>\n" }
            for b in items { out += "<DT><A HREF=\"\(esc(b.url))\">\(esc(b.title.isEmpty ? b.url : b.title))</A>\n" }
            if !folder.isEmpty { out += "</DL><p>\n" }
        }
        return out + "</DL><p>\n"
    }

    static func `import`(_ html: String, profileId: String) -> [Bookmark] {
        guard let re = try? NSRegularExpression(pattern: #"<H3[^>]*>(.*?)</H3>|<A\s[^>]*?HREF="([^"]*)"[^>]*>(.*?)</A>|</DL>"#, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        var out: [Bookmark] = []
        var folders: [String] = []
        let ns = html as NSString
        for m in re.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let whole = ns.substring(with: m.range).uppercased()
            func g(_ i: Int) -> String { m.range(at: i).location == NSNotFound ? "" : ns.substring(with: m.range(at: i)) }
            if whole.hasPrefix("<H3") { folders.append(unesc(g(1))) }
            else if whole.hasPrefix("<A") {
                let url = unesc(g(2))
                if url.hasPrefix("http") { out.append(Bookmark(id: UUID().uuidString, profileId: profileId, url: url, title: unesc(g(3)), folder: folders.last ?? "")) }
            } else if whole.hasPrefix("</DL"), !folders.isEmpty { folders.removeLast() }
        }
        return out
    }
}