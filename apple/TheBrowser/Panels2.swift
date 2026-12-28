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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Spaces")
    }
}

struct ProfilesSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var name = ""
    var body: some View {
        Form {
            Section { Text("Each Profile keeps its own bookmarks, history and notes. On iOS 16 all Profiles share one set of cookies and logins; separate website data per Profile needs iOS 17.").font(.footnote) }
            ForEach(store.state.profiles) { p in
                HStack {
                    VStack(alignment: .leading) { Text(p.name); Text("\(store.state.spaces.filter { $0.profileId == p.id }.count) Spaces").font(.caption).foregroundColor(.secondary) }
                    Spacer()
                    if p.id != "default" { Button("Delete", role: .destructive) { Task { await store.deleteProfile(p.id) } } }
                }
            }
            Section("New Profile") { TextField("Name", text: $name); Button("Create") { store.createProfile(name: name); name = "" } }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Profiles")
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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Air Traffic Control")
    }
}

struct BookmarksSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    @State private var q = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var addingShared = false
    @State private var movingId: String?
    @State private var folderName = ""
    var body: some View {
        let pid = store.activeSpace.profileId
        let list = store.state.bookmarks.filter { $0.profileId == pid && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)) }
        Form {
            Section { TextField("Search bookmarks", text: $q); HStack { Button("Import (HTML)") { importing = true }; Button("Export (HTML)") { exporting = true } } }
            Section {
                let all = store.state.bookmarks.filter { $0.profileId == pid }
                ForEach(Array(Set(all.map(\.folder).filter { !$0.isEmpty })).sorted(), id: \.self) { folder in
                    let inside = all.filter { $0.folder == folder }
                    HStack {
                        Text("📁 \(folder) (\(inside.count))")
                        Spacer()
                        ShareLink(item: SharedFolder.encode(folder, inside.map { ($0.title, $0.url) })) { Image(systemName: "square.and.arrow.up") }
                            .buttonStyle(.borderless).accessibilityLabel("Share folder \(folder)")
                    }
                }
                Button("Add a shared folder…") { addingShared = true }
            } header: { Text("Folders") } footer: { Text("Press and hold a bookmark to put it in a folder. A shared folder is plain text you can send through any app; it works with Hydrogen on Android too.") }
            ForEach(list) { b in
                VStack(alignment: .leading) {
                    Text(b.title.isEmpty ? b.url : b.title).lineLimit(1); Text(b.url).font(.caption).foregroundColor(.secondary).lineLimit(1)
                    if !b.folder.isEmpty { Text("📁 \(b.folder)").font(.caption2) }
                }.onTapGesture { store.settingsSection = nil; store.navigate(b.url, inNewTab: true) }
                .contextMenu { Button("Move to folder…", systemImage: "folder") { folderName = b.folder; movingId = b.id } }
            }.onDelete { idx in let ids = idx.map { list[$0].id }; store.state.bookmarks.removeAll { ids.contains($0.id) } }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Bookmarks")
        .sheet(isPresented: $addingShared) { AddSharedFolderView() }
        .alert("Move to folder", isPresented: Binding(get: { movingId != nil }, set: { if !$0 { movingId = nil } })) {
            TextField("Folder name (empty for none)", text: $folderName)
            Button("Move") { if let i = store.state.bookmarks.firstIndex(where: { $0.id == movingId }) { store.state.bookmarks[i].folder = folderName.trimmingCharacters(in: .whitespaces) }; movingId = nil }
            Button("Cancel", role: .cancel) { movingId = nil }
        }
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
    private static let dayFmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE, d MMM yyyy"; return f }()
    var body: some View {
        let pid = store.activeSpace.profileId
        let list = Array(store.state.history.filter { $0.profileId == pid && (q.isEmpty || $0.title.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)) }.prefix(300))
        let cal = Calendar.current
        let days = Dictionary(grouping: list) { cal.startOfDay(for: Date(timeIntervalSince1970: Double($0.time) / 1000)) }.keys.sorted(by: >)
        // List (not Form) builds rows only as they scroll into view, so long histories stay smooth.
        List {
            Section {
                TextField("Search history", text: $q)
                HStack { Button("Last hour") { store.clearHistory(since: nowMillis() - 3_600_000) }; Button("24 hours") { store.clearHistory(since: nowMillis() - 86_400_000) }; Button("7 days") { store.clearHistory(since: nowMillis() - 7 * 86_400_000) }; Button("All", role: .destructive) { store.clearHistory(since: nil) } }
                Text("Private tabs are never recorded.").font(.caption2)
            }
            ForEach(days, id: \.self) { day in
                let entries = list.filter { cal.isDate(Date(timeIntervalSince1970: Double($0.time) / 1000), inSameDayAs: day) }
                let title: String = cal.isDateInToday(day) ? "Today" : (cal.isDateInYesterday(day) ? "Yesterday" : Self.dayFmt.string(from: day))
                Section(title) {
                    ForEach(entries) { h in
                        VStack(alignment: .leading) { Text(h.title.isEmpty ? h.url : h.title).lineLimit(1); Text(h.url).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                            .contentShape(Rectangle())
                            .springAppear()
                            .onTapGesture { store.settingsSection = nil; store.navigate(h.url, inNewTab: true) }
                    }.onDelete { idx in let ids = idx.map { entries[$0].id }; store.state.history.removeAll { ids.contains($0.id) } }
                }
            }
        }.navigationTitle("History")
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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle())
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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Notes")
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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Reading list")
    }
}

struct PrivacySettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section("Private browsing") {
                Toggle("Lock private tabs when I leave the app (Face ID / Touch ID / passcode)", isOn: $store.state.settings.privateAutoLock)
                HStack { Button("Lock now") { store.lockPrivate() }; Button("Clear all private sessions", role: .destructive) { store.clearAllPrivate() } }
                Text("Private tabs use a non-persistent WebKit store that is deleted when the last one closes: no history, no saved cookies or site data, no saved permissions, no extensions, no sync, no password saving, and nothing from them goes to Gemini. It does NOT make you anonymous: websites, your network and your internet provider can still see your activity.").font(.caption2)
            }
            Section {
                Toggle("Always Private Mode", isOn: $store.state.settings.features.alwaysPrivate)
                Toggle("Disable History", isOn: $store.state.settings.features.disableHistory)
                Toggle("Disable Bookmarks", isOn: $store.state.settings.features.disableBookmarks)
                Toggle("Keep adult websites out of history", isOn: $store.state.settings.features.excludeAdultFromHistory)
                ForEach(store.state.spaces) { sp in
                    Toggle("\(sp.emoji) \(sp.name) is a Private Space", isOn: Binding(get: { store.state.settings.features.privateSpaceIds.contains(sp.id) }, set: { on in
                        var l = store.state.settings.features.privateSpaceIds; l.removeAll { $0 == sp.id }; if on { l.append(sp.id) }; store.state.settings.features.privateSpaceIds = l }))
                }
            } header: { Text("History and private mode") } footer: { Text("Private browsing data never reaches history, bookmarks, recaps or sync. Private Spaces are never synced.") }
            TelemetrySection()
            Section("Secure DNS") {
                Text("Encrypted DNS is a system setting on Apple platforms (a DNS settings profile or your router). WKWebView can't set it per app.").font(.footnote)
            }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Privacy")
    }
}

/// Toolbar network speed (Settings → Toolbar & Home).
struct NetworkSpeedSection: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
            Section("Network speed in the toolbar") {
                Picker("Mode", selection: Binding(get: { store.state.settings.netSpeed.mode }, set: { store.state.settings.netSpeed.mode = $0; store.netSpeed.apply(store.state.settings.netSpeed) })) { Text("Off").tag("off"); Text("Measured speed").tag("measured") }.pickerStyle(.segmented)
                Text("Measured speed downloads about 2 MB from the test server every \(store.state.settings.netSpeed.intervalSeconds) s; that server sees your IP and it uses data. Apple platforms give apps no Wi-Fi link-rate API, so only measured mode exists here.").font(.caption2)
                Toggle("Only on Wi-Fi", isOn: Binding(get: { store.state.settings.netSpeed.wifiOnly }, set: { store.state.settings.netSpeed.wifiOnly = $0; store.netSpeed.apply(store.state.settings.netSpeed) }))
                TextField("HTTPS test file URL", text: $store.state.settings.netSpeed.testUrl).onSubmit { store.netSpeed.apply(store.state.settings.netSpeed) }
                if !store.netSpeed.detail.isEmpty && store.state.settings.netSpeed.mode != "off" { Text(store.netSpeed.detail).font(.caption2) }
            }
    }
}

struct GeminiSettingsView: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        Form {
            Section { Text(GeminiClient.credit).font(.footnote); Text("Hydrogen's Gemini AI is already set up. There is nothing to configure.").font(.footnote) }
            Section("Translate") { TextField("Translate to", text: $store.state.settings.translateTarget) }
            Section { Text("Page content from private tabs, passwords and form fields are never sent to Gemini. Anything else is sent only after you confirm a dialog listing exactly what will be shared.").font(.footnote) }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Hydrogen AI")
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
    @State private var exportingShared = false
    @State private var importingShared = false
    @State private var syncFile = SyncFile(data: Data())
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
            Section {
                Toggle("Bookmarks", isOn: $store.state.settings.features.syncBookmarks); Toggle("Spaces (never Private Spaces)", isOn: $store.state.settings.features.syncSpaces); Toggle("Compatible settings", isOn: $store.state.settings.features.syncSettings)
                Button("Export sync file…") { syncFile = SyncFile(data: store.sharedSyncExport()); exportingShared = true }
                Button("Merge from sync file…") { importingShared = true }
            } header: { Text("Shared sync format") } footer: { Text("A versioned file Hydrogen on Android and iOS can share. Keep it in a folder you already sync (Files, iCloud Drive). Nothing is sent to a server.") }
            // Each file dialog needs its own view; two on the same view cancel each other out.
            .fileExporter(isPresented: $exportingShared, document: syncFile, contentType: .json, defaultFilename: "hydrogen-sync") { _ in }
            .fileImporter(isPresented: $importingShared, allowedContentTypes: [.json]) { r in
                if case .success(let url) = r {
                    let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                    store.banner = (try? Data(contentsOf: url)).map { store.sharedSyncMerge($0) } ?? "Couldn't read that file."
                }
            }
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("Sync")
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
        }.formStyle(.grouped).buttonStyle(SpringRowButtonStyle()).navigationTitle("About")
    }
}