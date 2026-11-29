import Foundation
import WebKit

/// Safari/Chrome-style web extensions through WebKit's own WKWebExtension runtime (iOS 18.4 / macOS 15.4 and later).
///
/// What this does: loads an UNPACKED extension folder (manifest.json + files), shows what it asks for, and
/// grants access only to the sites and powerful permissions the user approves. WebKit runs the extension's content
/// scripts, background code and storage. Not every Chrome API exists in WebKit, tab/window APIs need an app adapter
/// that this build does not provide, and Chrome Web Store installs and Safari App Store extension bundles are not
/// supported. Extensions never attach to private tabs.
enum ExtensionSecurity {
    static let powerful: Set<String> = ["cookies", "webRequest", "webRequestBlocking", "history", "bookmarks", "management", "nativeMessaging", "debugger", "proxy", "privacy", "downloads", "clipboardRead", "declarativeNetRequest", "tabs", "scripting"]

    static func isBroad(_ pattern: String) -> Bool {
        pattern == "<all_urls>" || pattern.hasSuffix("://*/*") || pattern.contains("://*.*/")
    }

    /// Heuristic static checks, NOT a malware scan.
    static func scan(folder: URL, permissions: [String], patterns: [String]) -> [String] {
        var out: [String] = []
        permissions.filter { powerful.contains($0) }.forEach { out.append("Requests powerful permission “\($0)”") }
        if patterns.contains(where: isBroad) { out.append("Asks to read and change EVERY website") }
        let checks: [(String, String)] = [
            (#"\beval\s*\("#, "uses eval() (runs text as code)"), (#"new\s+Function\s*\("#, "builds code at runtime"),
            (#"document\.write\s*\("#, "uses document.write"), (#"createElement\(['"]script['"]\)"#, "can inject script elements"),
            (#"['"]https?://[^'"]+\.js['"]"#, "references remote JavaScript"), (#"atob\s*\(\s*['"][A-Za-z0-9+/=]{200,}"#, "contains a long encoded blob (possible obfuscation)"),
            (#"\b(XMLHttpRequest|fetch\s*\()"#, "makes network requests"),
        ]
        if let en = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) {
            for case let f as URL in en where f.pathExtension == "js" {
                guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
                for (re, msg) in checks where text.range(of: re, options: .regularExpression) != nil { out.append("\(f.lastPathComponent) \(msg)") }
            }
        }
        return Array(Set(out)).sorted()
    }
}

@available(iOS 18.4, macOS 15.4, visionOS 2.4, *)
@MainActor
final class ExtensionHost {
    let controller = WKWebExtensionController()
    private var contexts: [String: WKWebExtensionContext] = [:]
    private let root: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("TheBrowser/extensions", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    func folder(_ id: String) -> URL { root.appendingPathComponent(id, isDirectory: true) }

    /// Copies the chosen folder into the app, reads what it requests, and returns it DISABLED. Nothing runs until the user approves.
    func install(from source: URL) async throws -> InstalledExtension {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let id = UUID().uuidString, dest = folder(id)
        try FileManager.default.copyItem(at: source, to: dest)
        do {
            let ext = try await WKWebExtension(resourceBaseURL: dest)
            let perms = ext.requestedPermissions.map { $0.rawValue }.sorted()
            let patterns = ext.requestedPermissionMatchPatterns.map { $0.string }.sorted()
            var publisher = "", home = ""
            if let d = try? Data(contentsOf: dest.appendingPathComponent("manifest.json")), let m = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                publisher = (m["author"] as? String) ?? ((m["developer"] as? [String: Any])?["name"] as? String) ?? ""
                home = (m["homepage_url"] as? String) ?? ""
            }
            return InstalledExtension(id: id, name: ext.displayName ?? "Extension", version: ext.displayVersion ?? "", permissions: perms, hostPatterns: patterns,
                                      findings: ExtensionSecurity.scan(folder: dest, permissions: perms, patterns: patterns), publisher: publisher, homepage: home)
        } catch {
            try? FileManager.default.removeItem(at: dest)
            throw error
        }
    }

    /// Loads the extension with ONLY the approved sites. Powerful permissions are denied; unapproved sites are denied.
    func enable(_ e: InstalledExtension) async throws {
        disable(e.id)
        let wext = try await WKWebExtension(resourceBaseURL: folder(e.id))
        let ctx = WKWebExtensionContext(for: wext)
        for p in wext.requestedPermissions {
            ctx.setPermissionStatus(ExtensionSecurity.powerful.contains(p.rawValue) ? .deniedExplicitly : .grantedExplicitly, for: p)
        }
        for m in wext.requestedPermissionMatchPatterns {
            ctx.setPermissionStatus(e.allowedPatterns.contains(m.string) ? .grantedExplicitly : .deniedExplicitly, for: m)
        }
        ctx.hasAccessToPrivateData = false // never in private tabs
        try controller.load(ctx)
        contexts[e.id] = ctx
    }

    func disable(_ id: String) {
        if let c = contexts[id] { try? controller.unload(c); contexts[id] = nil }
    }

    func remove(_ id: String) { disable(id); try? FileManager.default.removeItem(at: folder(id)) }

    func reload(_ list: [InstalledExtension]) async {
        for e in list where e.enabled && e.granted { try? await enable(e) }
    }
}