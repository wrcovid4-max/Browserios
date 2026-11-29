import SwiftUI
import UniformTypeIdentifiers

struct SpacesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var rename: Space?
    @State private var name = ""
    var body: some View {
        Form {
            ForEach($store.state.spaces) { $sp in
                Section("\(sp.emoji) \(sp.name)") {
                    TextField("Name", text: $sp.name)
                    HStack { ForEach(spaceColors, id: \.self) { c in Circle().fill(Color(argb: c)).frame(width: 24, height: 24).overlay(sp.colorArgb == c ? Image(systemName: "checkmark").font(.caption).foregroundColor(.white) : nil).onTapGesture { sp.colorArgb = c } } }
                    HStack { ForEach(spaceEmojis, id: \.self) { e in Text(e).padding(4).background(sp.emoji == e ? Color.accentColor.opacity(0.3) : .clear, in: Circle()).onTapGesture { sp.emoji = e } } }
                    Picker("Profile", selection: $sp.profileId) { ForEach(store.state.profiles) { Text($0.name).tag($0.id) } }
                    Text("\(store.state.tabs.filter { $0.spaceId == sp.id }.count) tabs. Changing the Profile signs its tabs out of their sites.").font(.caption2)
                    Button("Delete Space", role: .destructive) { store.deleteSpace(sp.id) }
                }
            }
        }.formStyle(.grouped).navigationTitle("Spaces")
    }
}

struct ProfilesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var name = ""
    var body: some View {
        Form {
            Section { Text("Each Profile has its own persistent WebKit data store: cookies, storage, caches and logins never mix.").font(.footnote) }
            ForEach(store.state.profiles) { p in
                HStack {
                    VStack(alignment: .leading) { Text(p.name); Text("\(store.state.spaces.filter { $0.profileId == p.id }.count) Spaces").font(.caption).foregroundColor(.secondary) }
                    Spacer()
                    if p.id != "default" { Button("Delete", role: .destructive) { Task { await store.deleteProfile(p.id) } } }
                }
            }
            Section("New Profile") { TextField("Name", text: $name); Button("Create") { store.createProfile(name: name); name = "" } }
        }.formStyle(.grouped).navigationTitle("Profiles")
    }
}

struct RoutingSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var pattern = ""
    @State private var target = ""
    @State private var exception = false
    var body: some View {
        Form {
            Section { Text("Links from other apps, pop-ups and new tabs are routed by these rules. A rule that would change Profile always asks first. Patterns: example.com (also www.), *.example.com (subdomains only). Exceptions win.").font(.footnote) }
            Section("Add rule") {
                TextField("Domain pattern", text: $pattern)
                Picker("Space", selection: $target) { ForEach(store.state.spaces) { Text("\($0.emoji) \($0.name)").tag($0.id) } }
                Toggle("Exception (never route)", isOn: $exception)
                Button("Add rule") { store.addRule(pattern: pattern, spaceId: target.isEmpty ? store.activeSpace.id : target, exception: exception); pattern = "" }
            }
            Section("Rules") {
                ForEach($store.state.rules) { $r in
                    HStack { Toggle("", isOn: $r.enabled).labelsHidden(); VStack(alignment: .leading) { Text(r.pattern); Text(r.exception ? "Exception: never routed" : "→ \(store.state.spaces.first { $0.id == r.spaceId }?.name ?? "?")").font(.caption).foregroundColor(.secondary) } }
                }.onDelete { store.state.rules.remove(atOffsets: $0) }
            }
        }.formStyle(.grouped).navigationTitle("Air Traffic Control")
    }
}

struct BookmarksSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var q = ""
    @State private var exporting = false
    @State private var importing = false
    var body: some View {
        let pid = store.activeSpace.profileId
        let list = store.state.bookmarks.filter { $0.profileId == pid && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)) }
        Form {
            Section { TextField("Search bookmarks", text: $q); HStack { Button("Import (HTML)") { importing = true }; Button("Export (HTML)") { exporting = true } } }
            ForEach(list) { b in
                VStack(alignment: .leading) {
                    Text(b.title.isEmpty ? b.url : b.title).lineLimit(1); Text(b.url).font(.caption).foregroundColor(.secondary).lineLimit(1)
                    if !b.folder.isEmpty { Text("📁 \(b.folder)").font(.caption2) }
                }.onTapGesture { store.settingsSection = nil; store.navigate(b.url, inNewTab: true) }
            }.onDelete { idx in let ids = idx.map { list[$0].id }; store.state.bookmarks.removeAll { ids.contains($0.id) } }
        }.formStyle(.grouped).navigationTitle("Bookmarks")
        .fileExporter(isPresented: $exporting, document: TextDocument(BookmarksIO.export(store.state.bookmarks.filter { $0.profileId == pid })), contentType: .html, defaultFilename: "thebrowser-bookmarks") { _ in }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.html, .plainText]) { r in
            guard case .success(let u) = r, u.startAccessingSecurityScopedResource() else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            let incoming = BookmarksIO.import((try? String(contentsOf: u, encoding: .utf8)) ?? "", profileId: pid).filter { n in !store.state.bookmarks.contains { $0.profileId == pid && $0.url == n.url } }
            store.state.bookmarks += incoming; store.banner = "Imported \(incoming.count) new bookmarks."
        }
    }
}

struct HistorySettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var q = ""
    var body: some View {
        let pid = store.activeSpace.profileId
        let list = store.state.history.filter { $0.profileId == pid && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)) }.prefix(300)
        Form {
            Section {
                TextField("Search history", text: $q)
                HStack { Button("Last hour") { store.clearHistory(since: nowMillis() - 3_600_000) }; Button("24 hours") { store.clearHistory(since: nowMillis() - 86_400_000) }; Button("7 days") { store.clearHistory(since: nowMillis() - 7 * 86_400_000) }; Button("All", role: .destructive) { store.clearHistory(since: nil) } }
                Text("Private tabs are never recorded.").font(.caption2)
            }
            ForEach(Array(list)) { h in
                VStack(alignment: .leading) { Text(h.title.isEmpty ? h.url : h.title).lineLimit(1); Text(h.url).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                    .onTapGesture { store.settingsSection = nil; store.navigate(h.url, inNewTab: true) }
            }.onDelete { idx in let ids = idx.map { Array(list)[$0].id }; store.state.history.removeAll { ids.contains($0.id) } }
        }.formStyle(.grouped).navigationTitle("History")
    }
}

struct DownloadsSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        DownloadsList(center: store.downloads).navigationTitle("Downloads")
    }
}

struct DownloadsList: View {
    @ObservedObject var center: DownloadCenter
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section { Toggle("Open PDFs in Hydrogen's viewer (view, mark up, fill forms, sign, save a copy)", isOn: $store.state.settings.openPdfInViewer) }
            Section { Text("Saved to the Downloads folder (Mac) or this app's Downloads folder, visible in the Files app (iPhone/iPad). Pause and resume use WebKit resume data. Risky file types ask before downloading; private downloads are removed from this list when private sessions are cleared.").font(.caption2) }
            if center.items.isEmpty { Text("No downloads yet.") }
            ForEach(center.items) { d in
                VStack(alignment: .leading, spacing: 4) {
                    Text(d.fileName).lineLimit(1)
                    if d.status == "running" || d.status == "paused" { ProgressView(value: d.fraction) }
                    Text("\(d.status)\(d.error.map { " — \($0)" } ?? "")").font(.caption).foregroundColor(.secondary)
                    HStack {
                        if d.status == "running" { Button("Pause") { center.pause(d.id) } }
                        if d.status == "paused" || d.status == "failed" { Button("Resume") { center.resume(d.id, using: store.activeSession) } }
                        if d.status == "done", let u = d.fileURL { ShareLink(item: u) }
                        if d.status == "running" || d.status == "paused" { Button("Cancel") { center.cancel(d.id) } }
                        Button("Remove", role: .destructive) { center.remove(d.id) }
                    }.buttonStyle(.borderless)
                }
            }
        }.formStyle(.grouped)
    }
}

struct NotesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var editing: String?
    var body: some View {
        let pid = store.activeSpace.profileId
        Form {
            if let id = editing, let i = store.state.notes.firstIndex(where: { $0.id == id }) {
                Section {
                    Button("‹ Notes") { editing = nil }
                    TextField("Title", text: $store.state.notes[i].title)
                    TextEditor(text: $store.state.notes[i].body).frame(minHeight: 120)
                    HStack { Button("Clip current page") { store.clipToNote(id) }; Button("Delete", role: .destructive) { store.state.notes.removeAll { $0.id == id }; editing = nil } }
                }
                Section("Research board — \(store.state.notes[i].clips.count) clip(s)") {
                    ForEach(Array(store.state.notes[i].clips.enumerated()), id: \.offset) { _, c in
                        VStack(alignment: .leading) { Text(c.title.isEmpty ? c.url : c.title).lineLimit(1); if !c.text.isEmpty { Text("“\(c.text.prefix(160))”").font(.caption) }; Text(c.url).font(.caption2).foregroundColor(.secondary).lineLimit(1) }
                            .onTapGesture { store.settingsSection = nil; store.navigate(c.url, inNewTab: true) }
                    }
                }
            } else {
                Section { Button("New note") { editing = store.addNote("Untitled") } }
                ForEach(store.state.notes.filter { $0.profileId == pid }) { n in
                    VStack(alignment: .leading) { Text(n.title); Text("\(n.clips.count) clips · \(n.body.prefix(60))").font(.caption).foregroundColor(.secondary).lineLimit(1) }.onTapGesture { editing = n.id }
                }
            }
        }.formStyle(.grouped).navigationTitle("Notes")
    }
}

struct ReadingSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        let pid = store.activeSpace.profileId
        Form {
            Section { Text("Articles saved with “Save for offline reading”. Text opens offline; images need a connection.").font(.footnote) }
            ForEach(store.state.articles.filter { $0.profileId == pid }) { a in
                HStack { VStack(alignment: .leading) { Text(a.title).lineLimit(1); Text("\(a.wordCount) words · \(AirTrafficControl.host(of: a.url) ?? "")").font(.caption).foregroundColor(.secondary) }; Spacer(); Button(role: .destructive) { store.deleteSaved(a.id) } label: { Image(systemName: "trash") }.buttonStyle(.borderless) }
                    .onTapGesture { store.settingsSection = nil; store.openSaved(a.id) }
            }
        }.formStyle(.grouped).navigationTitle("Reading list")
    }
}

struct ExtensionsSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var picking = false
    var body: some View {
        Form {
            Section {
                Text("Web extensions run on WebKit's own extension runtime (iOS 18.4 / macOS 15.4 or later). Add an UNPACKED extension folder (manifest.json plus files). Nothing installs silently, it only runs on the sites you switch on, powerful permissions are denied, and it never runs in private tabs. Not every Chrome API exists in WebKit, tab/window APIs aren't provided by this build, and Chrome Web Store / Safari App Store installs aren't supported.").font(.footnote)
                if !store.extensionsSupported { Text("This device's OS is too old for web extensions.").foregroundColor(.red).font(.footnote) }
                Button("Add extension (folder)") { picking = true }.disabled(!store.extensionsSupported)
            }
            ForEach(store.state.extensions) { e in
                Section("\(e.name) \(e.version)") {
                    Toggle("Enabled", isOn: Binding(get: { e.enabled }, set: { _ in store.toggleExtension(e.id) })).disabled(!e.granted)
                    Text("Publisher: \(e.publisher.isEmpty ? "not stated (self-declared, unverified)" : e.publisher)").font(.caption2)
                    if !e.permissions.isEmpty { Text("Permissions: \(e.permissions.joined(separator: ", "))").font(.caption2) }
                    if !e.findings.isEmpty { Text("Security checks (heuristic):").font(.caption2).foregroundColor(.red); ForEach(e.findings.prefix(8), id: \.self) { Text("• \($0)").font(.caption2) } }
                    ForEach(e.hostPatterns, id: \.self) { p in
                        let broad = ExtensionSecurity.isBroad(p)
                        Toggle(p + (broad ? "  ⚠ every website" : ""), isOn: Binding(get: { e.allowedPatterns.contains(p) }, set: { on in
                            if let i = store.state.extensions.firstIndex(where: { $0.id == e.id }) {
                                if on { store.state.extensions[i].allowedPatterns.append(p) } else { store.state.extensions[i].allowedPatterns.removeAll { $0 == p } }
                                store.approveExtension(e.id, patterns: store.state.extensions[i].allowedPatterns)
                            } })).disabled(!e.granted).foregroundColor(broad ? .red : .primary)
                    }
                    HStack { if !e.granted { Button("Review & enable") { store.extensionToApprove = e } }; Button("Remove", role: .destructive) { store.removeExtension(e.id) } }
                }
            }
        }.formStyle(.grouped).navigationTitle("Extensions")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { r in if case .success(let u) = r { store.installExtension(folder: u) } }
    }
}

struct PrivacySettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section("Search") {
                Picker("Search engine", selection: $store.state.settings.searchEngine) { ForEach(SearchEngines.all, id: \.id) { Text($0.name).tag($0.id) } }
                Toggle("Search suggestions (sends typing to your search engine)", isOn: $store.state.settings.searchSuggestions)
            }
            Section("Private browsing") {
                Toggle("Lock private tabs when I leave the app (Face ID / Touch ID / passcode)", isOn: $store.state.settings.privateAutoLock)
                HStack { Button("Lock now") { store.lockPrivate() }; Button("Clear all private sessions", role: .destructive) { store.clearAllPrivate() } }
                Text("Private tabs use a non-persistent WebKit store that is deleted when the last one closes: no history, no saved cookies or site data, no saved permissions, no extensions, no sync, no password saving, and nothing from them goes to Gemini. It does NOT make you anonymous: websites, your network and your internet provider can still see your activity.").font(.caption2)
            }
            Section("Network speed in the toolbar") {
                Picker("Mode", selection: Binding(get: { store.state.settings.netSpeed.mode }, set: { store.state.settings.netSpeed.mode = $0; store.netSpeed.apply(store.state.settings.netSpeed) })) { Text("Off").tag("off"); Text("Measured speed").tag("measured") }.pickerStyle(.segmented)
                Text("Measured speed downloads about 2 MB from the test server every \(store.state.settings.netSpeed.intervalSeconds) s; that server sees your IP and it uses data. Apple platforms give apps no Wi-Fi link-rate API, so only measured mode exists here.").font(.caption2)
                Toggle("Only on Wi-Fi", isOn: Binding(get: { store.state.settings.netSpeed.wifiOnly }, set: { store.state.settings.netSpeed.wifiOnly = $0; store.netSpeed.apply(store.state.settings.netSpeed) }))
                TextField("HTTPS test file URL", text: $store.state.settings.netSpeed.testUrl).onSubmit { store.netSpeed.apply(store.state.settings.netSpeed) }
                if !store.netSpeed.detail.isEmpty && store.state.settings.netSpeed.mode != "off" { Text(store.netSpeed.detail).font(.caption2) }
            }
            Section("Secure DNS") {
                Text("Encrypted DNS is a system setting on Apple platforms (a DNS settings profile or your router). WKWebView can't set it per app.").font(.footnote)
            }
            Section("Little windows") { Toggle("Open links from other apps in a Little window", isOn: $store.state.settings.littleWindowForExternal) }
        }.formStyle(.grouped).navigationTitle("Privacy")
    }
}

struct GeminiSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var key = ""
    @State private var hasKey = Keychain.get("gemini_api_key") != nil
    @State private var models: [String] = []
    var body: some View {
        Form {
            Section { Text("Your key is stored in the Keychain on this device. It is never part of the app or its source.").font(.footnote)
                SecureField(hasKey ? "API key saved: paste to replace" : "Gemini API key", text: $key)
                HStack { Button("Save key") { Keychain.set(key.trimmingCharacters(in: .whitespaces), for: "gemini_api_key"); key = ""; hasKey = true }.disabled(key.isEmpty); Button("Remove key", role: .destructive) { Keychain.remove("gemini_api_key"); hasKey = false }.disabled(!hasKey) } }
            Section("Model") {
                TextField("Model", text: $store.state.settings.geminiModel)
                Text("Default: gemini-3.8-flash (latest Flash per Google's docs).").font(.caption2)
                Button("Refresh models") { Task { models = (try? await GeminiClient().listModels()) ?? [] } }
                ForEach(models, id: \.self) { m in Button(m) { store.state.settings.geminiModel = m } }
            }
            Section("Translate") { TextField("Translate to", text: $store.state.settings.translateTarget) }
            Section("On-device alternative") {
                Toggle("Use Apple Intelligence on-device model when available", isOn: $store.state.settings.preferOnDeviceAI).disabled(!OnDeviceAI.isAvailable)
                Text(OnDeviceAI.isAvailable ? "Nothing leaves the device. Long pages are truncated to fit the on-device model." : "Not available on this device (needs Apple Intelligence on iOS/macOS 26 or later).").font(.caption2)
            }
            Section { Text("Page content from private tabs, passwords and form fields are never sent to Gemini. Anything else is sent only after you confirm a dialog listing exactly what will be shared.").font(.footnote) }
        }.formStyle(.grouped).navigationTitle("Gemini")
    }
}

struct SyncSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var scope = SyncScope()
    @State private var pass = ""
    @State private var status: String?
    @State private var exporting = false
    @State private var importing = false
    @State private var exportText = ""
    var body: some View {
        Form {
            Section { Text("Local-first, no account. Save a sync file into a folder you already sync (iCloud Drive, Google Drive, Dropbox) and import it on another device, including Android: the format and encryption are shared. Merging adds missing items; existing items are kept.").font(.footnote) }
            Section("What to include") {
                Toggle("Bookmarks", isOn: $scope.bookmarks); Toggle("Spaces", isOn: $scope.spaces); Toggle("Tab groups", isOn: $scope.groups); Toggle("Air Traffic rules", isOn: $scope.rules)
                Toggle("Reading list (index only)", isOn: $scope.readingList); Toggle("Notes (sensitive)", isOn: $scope.notes); Toggle("Browsing history (sensitive)", isOn: $scope.history)
                Text("Passwords, cookies, logins and your Gemini key are never included.").font(.caption2)
            }
            Section {
                SecureField("Passphrase (optional, encrypts the file)", text: $pass)
                HStack { Button("Export sync file") { exportText = store.exportSync(scope, passphrase: pass) ?? ""; exporting = true }; Button("Import & merge") { importing = true } }
                if let status { Text(status).font(.footnote) }
            }
        }.formStyle(.grouped).navigationTitle("Sync")
        .fileExporter(isPresented: $exporting, document: TextDocument(exportText), contentType: .json, defaultFilename: "thebrowser-sync") { _ in status = "Exported." }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText]) { r in
            guard case .success(let u) = r, u.startAccessingSecurityScopedResource() else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            status = store.importSync((try? String(contentsOf: u, encoding: .utf8)) ?? "", passphrase: pass)
        }
    }
}

struct AboutView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) { Image("HydrogenMark").resizable().scaledToFit().frame(width: 64, height: 64); VStack(alignment: .leading) { Text("Hydrogen").font(.title2).bold(); Text("Version 0.3.0 · \(store.engineName)").font(.footnote) } }
            }
            Section("Limits on Apple platforms") {
                Text("No per-request blocking counts, CNAME-cloaking detection or downloadable filter lists (WebKit accepts only compiled content rules). Certificate errors cannot be bypassed. Passkeys and default-browser features need entitlements from Apple. Web extensions need iOS 18.4 / macOS 15.4+ and run on WebKit's runtime, not Chrome's. See ASSESSMENT.md.").font(.footnote)
            }
        }.formStyle(.grouped).navigationTitle("About")
    }
}