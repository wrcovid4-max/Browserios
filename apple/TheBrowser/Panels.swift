import SwiftUI
import UniformTypeIdentifiers
import Security
import WebKit

// MARK: - Plain-text document for import/export (CSV, HTML, JSON)

struct TextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText, .commaSeparatedText, .json, .html, .text] }
    var text: String
    init(_ text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws { text = String(data: configuration.file.regularFileContents ?? Data(), encoding: .utf8) ?? "" }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}

enum CSV {
    static func make(_ list: [Credential]) -> String {
        func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        return "name,url,username,password,note\n" + list.map { [$0.origin.replacingOccurrences(of: "https://", with: ""), $0.origin, $0.username, $0.password, $0.note].map(q).joined(separator: ",") }.joined(separator: "\n")
    }

    static func parse(_ text: String) -> [Credential] {
        var rows: [[String]] = [], row: [String] = [], field = "", inQ = false
        let chars = Array(text); var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQ && c == "\"" && i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1 }
            else if c == "\"" { inQ.toggle() }
            else if !inQ && c == "," { row.append(field); field = "" }
            else if !inQ && (c == "\n" || c == "\r") { if c == "\n" || !(i + 1 < chars.count && chars[i + 1] == "\n") { row.append(field); field = ""; if row.contains(where: { !$0.isEmpty }) { rows.append(row) }; row = [] } }
            else { field.append(c) }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        // Header names differ between Chrome, Safari, Firefox, Edge, Bitwarden and 1Password exports.
        guard let head = rows.first?.map({ $0.trimmingCharacters(in: CharacterSet(charactersIn: "\u{FEFF} ")).lowercased() }) else { return [] }
        func col(_ names: [String]) -> Int? { for n in names { if let i = head.firstIndex(of: n) { return i } }; return nil }
        guard let iu = col(["url", "login_uri", "website", "origin", "hostname"]), let ip = col(["password", "login_password"]) else { return [] }
        let iun = col(["username", "login_username", "user", "login"]), inote = col(["note", "notes"])
        return rows.dropFirst().compactMap { r in
            guard r.count > max(iu, ip) else { return nil }
            let raw = r[iu].trimmingCharacters(in: .whitespaces)
            guard let u = URL(string: raw.contains("://") ? raw : "https://" + raw), let host = u.host, ["http", "https"].contains(u.scheme) else { return nil }
            return Credential(id: UUID().uuidString, origin: "\(u.scheme!)://\(host)\(u.port.map { ":\($0)" } ?? "")", username: iun.flatMap { $0 < r.count ? r[$0] : nil } ?? "", password: r[ip], note: inote.flatMap { $0 < r.count ? r[$0] : nil } ?? "", created: nowMillis(), updated: nowMillis())
        }
    }
}

enum CheckStatus: String { case secure = "Secure", attention = "Attention required", unsupported = "Unsupported", notChecked = "Not checked"
    var color: Color { switch self { case .secure: return .green; case .attention: return .orange; case .unsupported: return .gray; case .notChecked: return .secondary } } }
struct CheckItem: Identifiable { let id = UUID(); let title: String; let status: CheckStatus; let detail: String }

// MARK: - Settings container

struct SettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var infoSection: String?
    @State private var query = ""
    // Kept apart from store.settingsSection, which also decides whether the sheet is open: going back to the list must not close it.
    @State private var selected: String?
    static let groups: [(name: String, sections: [(id: String, title: String, icon: String)])] = [
        ("Look & feel", [("appearance", "Appearance", "paintpalette"), ("layout", "Toolbar & Home", "rectangle.topthird.inset.filled"), ("website", "Website appearance", "textformat.size"), ("site", "Site settings", "globe")]),
        ("Browsing", [("browsing", "Browsing", "safari"), ("features", "Tabs & input", "square.on.square"), ("spaces", "Spaces", "square.grid.2x2"), ("profiles", "Profiles", "person.2"), ("routing", "Air Traffic Control", "arrow.triangle.branch")]),
        ("Privacy & security", [("security", "Security", "shield.lefthalf.filled"), ("privacy", "Privacy", "eyeglasses"), ("permissions", "Permissions", "hand.raised"), ("passwords", "Passwords", "key")]),
        ("Your content", [("bookmarks", "Bookmarks", "star"), ("history", "History", "clock"), ("downloads", "Downloads", "arrow.down.circle"), ("notes", "Notes", "note.text"), ("reading", "Reading list", "book"), ("import", "Import from another browser", "square.and.arrow.down"), ("recap", "Recaps & achievements", "medal")]),
        ("AI", [("gemini", "Hydrogen AI", "sparkles")]),
        ("Devices & app", [("sync", "Sync", "arrow.triangle.2.circlepath"), ("dailynews", "Daily Hydrogen", "newspaper"), ("about", "About", "info.circle")]),
    ]
    static let sections = groups.flatMap { $0.sections }
    var body: some View {
        NavigationSplitView {
            List(selection: $selected) {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    ForEach(Self.groups, id: \.name) { group in
                        Section(group.name) {
                            ForEach(group.sections, id: \.id) { s in
                                HStack(spacing: 8) {
                                    Label(s.title, systemImage: s.icon)
                                    Spacer(minLength: 4)
                                    Button { infoSection = s.id } label: {
                                        Image(systemName: "info.circle").foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("About " + s.title)
                                }
                                .tag(s.id)
                            }
                        }
                    }
                } else {
                    let hits = SettingsIndex.search(query)
                    if hits.isEmpty { Text("No settings match \"\(query)\".").foregroundStyle(.secondary) }
                    ForEach(hits, id: \.title) { hit in
                        Button { selected = hit.section; query = "" } label: {
                            VStack(alignment: .leading) {
                                Text(hit.title).foregroundStyle(.primary)
                                Text(SettingsIndex.path(hit.section)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search settings")
            .navigationTitle("Settings")
        } detail: {
            Group {
                switch selected ?? "appearance" {
                case "appearance": AppearanceSettingsView()
                case "layout": LayoutSettingsView()
                case "website": WebsiteAppearanceSettingsView()
                case "browsing": BrowsingSettingsView()
                case "security": SecurityCentreView()
                case "spaces": SpacesSettingsView()
                case "profiles": ProfilesSettingsView()
                case "routing": RoutingSettingsView()
                case "permissions": PermissionsCentreView()
                case "passwords": PasswordsView()
                case "bookmarks": BookmarksSettingsView()
                case "history": HistorySettingsView()
                case "import": ImportSettingsView()
                case "downloads": DownloadsSettingsView()
                case "notes": NotesSettingsView()
                case "reading": ReadingSettingsView()
                case "privacy": PrivacySettingsView()
                case "recap": RecapSettingsView()
                case "features": FeaturesSettingsView()
                case "site": SiteSettingsView()
                case "gemini": GeminiSettingsView()
                case "dailynews": DailyHydrogenSettingsView()
                case "sync": SyncSettingsView()
                default: AboutView()
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .frame(minWidth: 640, minHeight: 560)
        .onAppear { selected = store.settingsSection }
        .onChange(of: store.settingsSection) { _, new in if let new { selected = new } }
        .alert("About " + (Self.sections.first(where: { $0.id == infoSection })?.title ?? "Settings"),
               isPresented: Binding(get: { infoSection != nil }, set: { if !$0 { infoSection = nil } }),
               presenting: infoSection) { _ in
            Button("Got it", role: .cancel) {}
        } message: { id in
            Text(sectionInfo(id))
        }
    }

    private func sectionInfo(_ id: String) -> String {
        switch id {
        case "appearance": return "Customise Hydrogen's font, background, colours, sidebar and app icon. These settings change the app interface, not websites."
        case "layout": return "Arrange the search bar and Home menu, and choose what you see while a page loads."
        case "website": return "Change the font, text size, zoom and dark mode of the websites you visit."
        case "site": return "Change protection and appearance for the website you have open."
        case "browsing": return "Search engine and shortcuts, links, Reader view and media playback."
        case "features": return "Choose how the tab switcher looks and sorts."
        case "recap": return "Weekly and yearly recaps of your browsing, counted only on this device, and your achievements."
        case "security": return "Review protection levels, HTTPS behaviour, connection checks, permissions and security events. Unsupported WebKit capabilities are identified rather than represented as active protection."
        case "spaces": return "Organise tabs into separate Spaces. Each Space can use its own Profile and visual identity."
        case "profiles": return "Profiles keep browsing identities and website data separate. Switching Profiles does not silently transfer a site's login session."
        case "routing": return "Air Traffic Control routes matching domains to the Space and Profile you choose. Profile changes require confirmation."
        case "permissions": return "Review website requests and manage permissions granted to sites. Private-session permissions are temporary."
        case "passwords": return "Manage saved credentials in the protected vault. Unlocking requires device authentication when available."
        case "bookmarks": return "Manage saved pages and bookmark collections."
        case "history": return "Review and clear browsing history."
        case "import": return "Bring bookmarks, history and saved passwords from Chrome, Safari, Arc, Dia, Firefox, Edge and other browsers."
        case "downloads": return "Review downloaded files and their status."
        case "notes": return "Keep research notes and clips associated with pages."
        case "reading": return "Save pages for offline reading and manage your reading list."
        case "privacy": return "Configure privacy protections, tracking controls and site-specific exceptions."
        case "gemini": return "Configure Gemini and review how page content is handled before anything is sent to the service."
        case "dailynews": return "Control the Daily Business News pop-up and newspaper, and add your own currencies to the exchange-rate list."
        case "sync": return "Configure encrypted browser-data synchronisation between supported Hydrogen clients."
        default: return "Hydrogen version, platform capabilities and project information."
        }
    }
}

// MARK: - Security & Privacy Centre

struct SecurityCentreView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var checks: [CheckItem]?

    private func protectionToggle(_ title: String, _ keyPath: WritableKeyPath<ShieldToggles, Bool>, current: ShieldToggles) -> some View {
        Toggle(title, isOn: Binding(
            get: { current[keyPath: keyPath] },
            set: { value in store.updateShield { $0.custom[keyPath: keyPath] = value } }
        ))
    }

    var body: some View {
        let sh = store.state.settings.shield
        List {
                AppleAccountSection()
            Section {
                Toggle(sh.enabled ? "Protection is ON" : "Protection is OFF", isOn: Binding(get: { sh.enabled }, set: { v in store.updateShield { $0.enabled = v } })).font(.headline)
                Picker("Level", selection: Binding(get: { sh.level }, set: { v in store.updateShield { $0.level = v } })) {
                    Text("Standard").tag("standard"); Text("Aggressive").tag("aggressive"); Text("Custom").tag("custom")
                }.pickerStyle(.segmented)
                Text(sh.level == "aggressive" ? "Blocks more ads and trackers, hides cookie banners and ad slots, same-origin referrers, and adds font and browser-API fingerprint protection. May break some sites."
                     : sh.level == "custom" ? "You choose each protection below."
                     : "Strong everyday protection: third-party trackers, ads and social widgets, third-party cookies, tracking parameters, canvas/WebGL/audio fingerprinting, minimal referrers.").font(.footnote)
            }
            Section("Protection statistics (real events only)") {
                let kinds: [ShieldEvent] = [.paramStripped, .bounceUnwrapped, .httpsUpgrade, .certError, .lookalike, .suspiciousRedirect, .fpCanvas, .fpWebgl, .fpAudio, .fpFonts, .fpApi, .webrtc, .consentHidden, .adsHidden, .dangerousDownload]
                ForEach(kinds, id: \.self) { k in HStack { Text(k.label); Spacer(); Text("today \(store.stats.today(k))").font(.caption).foregroundColor(.secondary); Text("\(store.stats.total[k.rawValue] ?? 0)").frame(minWidth: 40, alignment: .trailing) } }
                Text("WebKit doesn't tell apps which requests its content rules blocked, so trackers, ads and cookies blocked cannot be counted here and no number is shown or invented. Counted since \(Date(timeIntervalSince1970: Double(store.stats.since) / 1000).formatted(date: .abbreviated, time: .omitted)).").font(.caption2).foregroundColor(.secondary)
                Button("Reset statistics") { store.resetStats() }
            }
            Section("HTTPS and connection") {
                Picker("HTTPS", selection: Binding(get: { sh.httpsMode }, set: { v in store.updateShield { $0.httpsMode = v } })) { Text("Off").tag("off"); Text("HTTPS-First").tag("first"); Text("Strict").tag("strict") }.pickerStyle(.segmented)
                Text("HTTPS-First upgrades http:// links and warns if a site can't do HTTPS. Strict never opens HTTP. Invalid certificates are always stopped with a warning and can't be bypassed on Apple platforms. Mixed content, HSTS and certificate checks are enforced by WebKit.").font(.caption2)
                Toggle("Do not sell or share my data (Global Privacy Control)", isOn: Binding(get: { sh.gpc }, set: { v in store.updateShield { $0.gpc = v } }))
                Text("Tells every website you visit that you opt out of the sale or sharing of your personal data. Some privacy laws, such as California's, require websites to respect it; elsewhere sites don't have to, and Hydrogen can't force them. Works even if tracker blocking is off, and skips sites you turned protection off for. Applies to pages you open next.").font(.caption2)
                Button("Open the Global Privacy Control site to check") { store.settingsSection = nil; store.navigate("https://globalprivacycontrol.org/", inNewTab: true) }
                Toggle("Send Do Not Track", isOn: Binding(get: { sh.dnt }, set: { v in store.updateShield { $0.dnt = v } }))
                Picker("WebRTC", selection: Binding(get: { sh.webRtc }, set: { v in store.updateShield { $0.webRtc = v } })) { Text("Default").tag("default"); Text("Relay only").tag("relay"); Text("Disabled").tag("off") }
            }
            if sh.level == "custom" {
                Section("Custom protections") {
                    let c = sh.custom
                    protectionToggle("Third-party trackers", \.trackers, current: c)
                    protectionToggle("Third-party ads", \.ads, current: c)
                    protectionToggle("Social media trackers", \.social, current: c)
                    protectionToggle("Third-party cookies", \.thirdPartyCookies, current: c)
                    protectionToggle("Canvas fingerprinting", \.fpCanvas, current: c)
                    protectionToggle("WebGL fingerprinting", \.fpWebgl, current: c)
                    protectionToggle("Audio fingerprinting", \.fpAudio, current: c)
                    protectionToggle("Font fingerprinting", \.fpFonts, current: c)
                    protectionToggle("Browser-API fingerprinting", \.fpApis, current: c)
                    protectionToggle("Remove tracking parameters", \.stripParams, current: c)
                    protectionToggle("Skip tracking redirects", \.bounce, current: c)
                    protectionToggle("Hide cookie-consent banners", \.consent, current: c)
                    protectionToggle("Hide ad slots", \.cosmeticAds, current: c)
                    Picker("Referrer", selection: Binding(get: { c.referrer }, set: { v in store.updateShield { $0.custom.referrer = v } })) {
                        Text("Site default").tag("default"); Text("Minimal").tag("strict-origin-when-cross-origin"); Text("Same-origin only").tag("same-origin"); Text("None").tag("no-referrer")
                    }
                }
            }
            Section("Not available on Apple platforms") {
                Text("CNAME-cloaking detection and downloadable filter lists need per-request hooks that WKWebView doesn't offer (WebKit only accepts compiled content rules). Bounce unwrapping, URL cleaning, fingerprinting hooks, HTTPS-First and the built-in tracker, ad and social rules are active.").font(.footnote)
            }
            Section("Sites with protection turned off") {
                if sh.siteOff.isEmpty { Text("None. Use the lock icon next to the address.").font(.footnote) }
                ForEach(sh.siteOff, id: \.self) { h in HStack { Text(h); Spacer(); Button("Turn on") { store.toggleSiteShield(h) } } }
            }
            Section("Security Check") {
                Button(checks == nil ? "Run Security Check" : "Run again") { checks = runCheck() }
                Text("Each row comes from a real signal. A switch being on is never counted as proof; what can't be verified is shown as Unsupported or Not checked.").font(.caption2)
                ForEach(checks ?? []) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack { Circle().fill(c.status.color).frame(width: 10, height: 10); Text("\(c.title) — \(c.status.rawValue)").font(.subheadline) }
                        Text(c.detail).font(.caption).foregroundColor(.secondary)
                    }
                }
            }
            Section("How your data is handled") {
                Text("• No third-party analytics and no accounts. Telemetry is off unless you turn it on in Settings → Privacy, counts stay on this device, and nothing is sent. History stays on this device and is never sent for analytics or to a security provider.\n• Safe Browsing is Apple's Fraudulent Website Warning in WebKit (Google Safe Browsing, or Tencent in mainland China). It checks a local list and may send partial URL hashes for matches. That is the only security provider.\n• Optional, off unless you use them: search suggestions (your typing goes to the search engine), Gemini (only what you confirm), the breach check (first 5 characters of a password hash).\n• Private browsing doesn't make you anonymous: websites, your network and your internet provider can still see your activity.").font(.footnote)
            }
        }.listStyle(.insetGrouped).navigationTitle("Security & Privacy")
    }

    private func runCheck() -> [CheckItem] {
        let s = store.state, sh = s.settings.shield
        var out: [CheckItem] = []
        let cfg = WKWebViewConfiguration()
        out.append(CheckItem(title: "Browser engine", status: .notChecked, detail: "Apple WebKit is part of the operating system (\(ProcessInfo.processInfo.operatingSystemVersionString)). Update iOS/iPadOS/macOS to get WebKit security fixes; the app can't see whether a newer version exists."))
        out.append(CheckItem(title: "Safe Browsing (fraudulent website warning)", status: cfg.preferences.isFraudulentWebsiteWarningEnabled ? .secure : .attention, detail: "Read from the WebKit configuration. Warnings are shown by WebKit itself, so the app cannot count them."))
        out.append(CheckItem(title: "HTTPS protection", status: sh.httpsMode == "off" ? .attention : .secure, detail: sh.httpsMode == "strict" ? "Strict: HTTP sites are blocked." : sh.httpsMode == "first" ? "HTTPS-First with a warning when a site can't do HTTPS." : "Off."))
        out.append(CheckItem(title: "Tracker & ad rules", status: sh.enabled ? .secure : .attention, detail: sh.enabled ? "Compiled WebKit content rules are active (level: \(sh.level)). Blocks can't be counted. Only listed hosts are covered." : "Shields are off."))
        out.append(CheckItem(title: "Fingerprinting protection", status: sh.enabled ? .secure : .attention, detail: "JavaScript hooks at page start. Determined trackers can bypass hooks (for example inside workers), so this reduces rather than eliminates fingerprinting."))
        out.append(CheckItem(title: "Storage & cache partitioning", status: .unsupported, detail: "WebKit partitions third-party storage itself and exposes no setting. Separate Profiles use separate data stores."))
        out.append(CheckItem(title: "Site Isolation / process sandbox", status: .unsupported, detail: "Engine-managed; cannot be verified from the app."))
        out.append(CheckItem(title: "Secure DNS", status: .notChecked, detail: "Encrypted DNS is a system setting (a DNS profile or your network settings). The app can't read or change it."))
        let risky = s.permissions.filter { $0.mode == "allow" && $0.expiresAt == 0 && ["camera", "microphone"].contains($0.kind) }
        out.append(CheckItem(title: "Website permissions", status: risky.isEmpty ? .secure : .attention, detail: risky.isEmpty ? "No site has permanent camera or microphone access." : "\(risky.count) permanent grant(s)."))
        let creds = store.credentials
        let weak = creds?.filter { Vault.strength($0.password) <= 1 }.count
        let reused = creds.map { Dictionary(grouping: $0, by: { $0.password }).values.filter { $0.count > 1 }.flatMap { $0 }.count }
        out.append(CheckItem(title: "Password manager", status: weak == nil ? .notChecked : ((weak ?? 0) + (reused ?? 0) > 0 ? .attention : .secure), detail: weak == nil ? "Unlock Passwords to check for weak and reused passwords." : "\(weak ?? 0) weak, \(reused ?? 0) reused."))
        out.append(CheckItem(title: "Compromised passwords", status: store.breachResult == nil ? .notChecked : (store.breachResult!.hasPrefix("0") ? .secure : .attention), detail: store.breachResult ?? "Not run. Use “Check for breaches” in Passwords."))
        out.append(CheckItem(title: "Private browsing lock", status: !Vault.isAvailable ? .unsupported : (s.settings.privateAutoLock ? .secure : .attention), detail: !Vault.isAvailable ? "No passcode is set on this device." : "Private tabs lock when you leave the app and need Face ID, Touch ID or your passcode."))
        out.append(CheckItem(title: "Passkeys / WebAuthn", status: .notChecked, detail: "Needs Apple's browser entitlements for third-party browsers; test on your device."))
        out.append(CheckItem(title: "Telemetry", status: .secure, detail: TelemetryStore.shared.data.enabled.isEmpty ? "Telemetry is off. No third-party analytics." : "Counted on this device only; nothing is sent. No third-party analytics."))
        return out
    }
}

// MARK: - Permission Centre

struct PermissionsCentreView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var tab = 0
    var body: some View {
        let pid = store.activeSpace.profileId
        VStack {
            Picker("", selection: $tab) { Text("Defaults").tag(0); Text("Sites").tag(1); Text("History").tag(2) }.pickerStyle(.segmented).padding()
            Form {
                if tab == 0 {
                    Section { Text("What a site gets when you haven't decided yet. Camera and microphone are never granted silently.").font(.footnote) }
                    ForEach(PermissionKinds.all) { k in
                        VStack(alignment: .leading) {
                            HStack { Text(k.label); Spacer(); if k.support == "unsupported" { Text("Not supported").font(.caption).foregroundColor(.secondary) } else if k.support == "system" { Text("System-managed").font(.caption).foregroundColor(.secondary) } }
                            if k.support == "prompted" || k.support == "policy" {
                                Picker("", selection: Binding(get: { store.defaultMode(k.id) }, set: { store.state.settings.permissionDefaults[k.id] = $0 })) {
                                    if k.support == "prompted" { Text("Ask").tag("ask") } else { Text("Allow").tag("allow") }
                                    Text("Block").tag("block")
                                }.pickerStyle(.segmented)
                            }
                            if !k.note.isEmpty { Text(k.note).font(.caption2).foregroundColor(.secondary) }
                        }
                    }
                    Section("Expiry") {
                        Text("Temporary grants last \(store.state.settings.permissionExpiryHours) hours. Camera and microphone grants unused for \(store.state.settings.inactivityRevokeDays) days are revoked automatically.").font(.footnote)
                        Button("Reset all site permissions", role: .destructive) { store.resetAllPermissions() }
                    }
                } else if tab == 1 {
                    let groups = Dictionary(grouping: store.state.permissions.filter { $0.profileId == pid }, by: { $0.origin })
                    if groups.isEmpty { Text("No saved site permissions in this Profile.").font(.footnote) }
                    ForEach(groups.keys.sorted(), id: \.self) { origin in
                        Section(origin.replacingOccurrences(of: "https://", with: "")) {
                            ForEach(groups[origin] ?? [], id: \.kind) { r in
                                HStack {
                                    Text((PermissionKinds.of(r.kind)?.label ?? r.kind) + (r.expiresAt > 0 ? " (temporary)" : ""))
                                    Spacer()
                                    Picker("", selection: Binding(get: { r.mode }, set: { store.setSitePermission(pid, origin, r.kind, $0) })) { Text("Allow").tag("allow"); Text("Ask").tag("ask"); Text("Block").tag("block") }.pickerStyle(.menu)
                                }
                            }
                            Button("Reset this site", role: .destructive) { store.resetSite(pid, origin) }
                        }
                    }
                } else {
                    Section { Text("Decisions made for sites (private tabs are never logged).").font(.footnote); Button("Clear log") { store.state.permissionLog.removeAll() } }
                    ForEach(store.state.permissionLog.filter { $0.profileId == pid }) { e in
                        Text("\(Date(timeIntervalSince1970: Double(e.time) / 1000).formatted(date: .abbreviated, time: .shortened)) · \(e.origin.replacingOccurrences(of: "https://", with: "")) · \(PermissionKinds.of(e.kind)?.label ?? e.kind) · \(e.decision) (\(e.source))").font(.caption)
                    }
                }
            }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle())
        }.navigationTitle("Permissions")
    }
}

// MARK: - Passwords

struct PasswordsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var editing: Credential?
    @State private var show = Set<String>()
    @State private var pass = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var exportText = ""

    var body: some View {
        Form {
            Section {
                Toggle("Offer to save passwords", isOn: Binding(get: { store.state.settings.passwordManager }, set: { store.state.settings.passwordManager = $0; store.refreshShield() }))
                Text("Logins are stored in the device Keychain (this device only, never synced) and need Face ID, Touch ID or your passcode to reveal or fill. They are never logged and never sent to Gemini. Unlike Android's hardware-bound key, the unlock gate here is enforced by the app.").font(.caption2)
            }
            if let list = store.credentials {
                let weak = Set(list.filter { Vault.strength($0.password) <= 1 }.map { $0.id })
                let reusedIds = Set(Dictionary(grouping: list, by: { $0.password }).values.filter { $0.count > 1 }.flatMap { $0 }.map { $0.id })
                Section {
                    Text("\(weak.count) weak · \(reusedIds.count) reused" + (store.breachResult.map { " · \($0)" } ?? "")).font(.footnote).foregroundColor(weak.isEmpty && reusedIds.isEmpty ? .green : .orange)
                    HStack { Button("Add") { editing = Credential(id: "", origin: "https://", username: "", password: Vault.generate()) }; Button("Check for breaches") { store.checkBreaches() }; Button("Lock") { store.lockVault() } }
                }
                ForEach(list) { c in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(c.origin.replacingOccurrences(of: "https://", with: ""))
                            Text(c.username.isEmpty ? "(no username)" : c.username).font(.caption).foregroundColor(.secondary)
                            if weak.contains(c.id) { Text("weak").font(.caption2).foregroundColor(.orange) }
                            if reusedIds.contains(c.id) { Text("reused").font(.caption2).foregroundColor(.orange) }
                            if show.contains(c.id) { Text(c.password).font(.caption.monospaced()) }
                        }
                        Spacer()
                        Button { if show.contains(c.id) { show.remove(c.id) } else { show.insert(c.id) } } label: { Image(systemName: show.contains(c.id) ? "eye.slash" : "eye") }.buttonStyle(.borderless)
                        Button { editing = c } label: { Image(systemName: "pencil") }.buttonStyle(.borderless)
                        Button(role: .destructive) { store.deleteCredential(c.id) } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                    }
                }
                Section("Import / export (Chrome & Firefox CSV)") {
                    SecureField("Passphrase (encrypts exports)", text: $pass)
                    HStack {
                        Button("Import") { importing = true }
                        Button("Export") { exportText = pass.isEmpty ? CSV.make(list) : ((try? Sync.encrypt(CSV.make(list), pass)) ?? ""); exporting = true }
                    }
                    Text("Without a passphrase an export is plain text. Passkeys can't be exported by an app.").font(.caption2)
                }
            } else {
                Section {
                    Button(Vault.hasAny ? "Unlock passwords" : "Set up password manager") { Task { await store.unlockVault() } }
                    if Vault.hasAny { Button("Delete all saved passwords", role: .destructive) { store.wipeVault() } }
                    if !Vault.isAvailable { Text("Set a device passcode to use the password manager.").font(.footnote).foregroundColor(.orange) }
                }
            }
        }
        .formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Passwords")
        .fileExporter(isPresented: $exporting, document: TextDocument(exportText), contentType: .commaSeparatedText, defaultFilename: "thebrowser-passwords") { _ in store.banner = pass.isEmpty ? "Exported as PLAIN TEXT: delete the file after use." : "Exported (encrypted)." }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText]) { r in
            guard case .success(let u) = r, u.startAccessingSecurityScopedResource() else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            let text = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
            let csv = (try? (Sync.isEncrypted(text) ? Sync.decrypt(text, pass) : text)) ?? ""
            let incoming = CSV.parse(csv)
            if incoming.isEmpty { store.banner = "No passwords found (wrong passphrase?)." } else { incoming.forEach { store.saveCredential($0) }; store.banner = "Imported \(incoming.count) login(s)." }
        }
        .sheet(item: $editing) { CredentialEditor(cred: $0) }
    }
}

extension Vault { static var hasAny: Bool { SecItemCopyMatching([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.thebrowser.vault", kSecMatchLimit as String: kSecMatchLimitOne] as CFDictionary, nil) == errSecSuccess } }

struct CredentialEditor: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State var cred: Credential
    @State private var length = 20.0
    var body: some View {
        NavigationStack {
            Form {
                TextField("Website (https://…)", text: $cred.origin)
                TextField("Username", text: $cred.username)
                TextField("Password", text: $cred.password)
                Text("Strength: " + ["very weak", "weak", "fair", "good", "strong"][Vault.strength(cred.password)]).font(.footnote).foregroundColor(Vault.strength(cred.password) <= 1 ? .orange : .green)
                HStack { Slider(value: $length, in: 12...40, step: 1); Text("\(Int(length))") }
                Button("Generate secure password") { cred.password = Vault.generate(length: Int(length)) }
            }
            .navigationTitle(cred.id.isEmpty ? "Add login" : "Edit login")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { var c = cred; if c.id.isEmpty { c.id = UUID().uuidString }; c.origin = c.origin.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")); store.saveCredential(c); dismiss() }
                        .disabled(!cred.origin.hasPrefix("http") || cred.password.isEmpty)
                }
            }
        }.frame(minWidth: 380, minHeight: 360)
    }
}
/// Placeholders: both need a paid Apple Developer capability.
private struct AppleAccountSection: View {
    var body: some View {
        Section("Apple (not active yet)") {
            Button("Sign in with Apple and Hide My Email", systemImage: "apple.logo") {}
            Button("Apple Pay", systemImage: "creditcard") {}
        }
    }
}
