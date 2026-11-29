import SwiftUI

struct HydrogenSettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.dismiss) private var dismiss
    @State private var newRulePattern = ""
    @State private var selectedRuleProfile = ""
    @State private var ruleOpenInNewTab = false
    @State private var showingInfo = false
    @State private var infoTitle = ""
    @State private var infoMessage = ""

    private func sectionHeader(_ title: String, icon: String, info: String) -> some View {
        HStack(spacing: 8) {
            Label(title, systemImage: icon)
            Spacer(minLength: 8)
            Button {
                infoTitle = title
                infoMessage = info
                showingInfo = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("About " + title)
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Appearance", selection: $browser.themeMode) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .onChange(of: browser.themeMode) { browser.persist() }
            } header: {
                sectionHeader("Appearance", icon: "paintpalette", info: "Choose whether Hydrogen follows the device appearance or stays light or dark. This changes Hydrogen's interface, not the colours of websites.")
            }
            Section {
                Toggle("Strict HTTPS", isOn: $browser.strictHTTPS).onChange(of: browser.strictHTTPS) { browser.persist() }
                NavigationLink("Certificate and connection information") { HydrogenSecurityView().environmentObject(browser) }
            } header: {
                sectionHeader("Security", icon: "lock.shield", info: "Hydrogen uses Apple WebKit and the iOS trust store. Invalid server certificates are not bypassed.")
            }
            Section {
                Toggle("Enable Air Traffic Control", isOn: $browser.atcEnabled).onChange(of: browser.atcEnabled) { browser.persist() }
                TextField("Domain pattern (example.com)", text: $newRulePattern)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Picker("Destination Profile", selection: $selectedRuleProfile) {
                    ForEach(browser.profiles) { profile in Text(profile.name).tag(profile.id) }
                }
                Toggle("Open matching links in a new tab", isOn: $ruleOpenInNewTab)
                Button("Add routing rule", systemImage: "plus") {
                    let target = selectedRuleProfile.isEmpty ? (browser.profiles.first?.id ?? browser.activeProfileID) : selectedRuleProfile
                    let pattern = newRulePattern.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !pattern.isEmpty {
                        browser.routingRules.append(RoutingRule(pattern: pattern, profileID: target, openInNewTab: ruleOpenInNewTab))
                        newRulePattern = ""
                        browser.persist()
                    }
                }
                .disabled(newRulePattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ForEach($browser.routingRules) { $rule in
                    Toggle(rule.pattern, isOn: $rule.enabled)
                }
            } header: {
                sectionHeader("Air Traffic Control", icon: "arrow.triangle.branch", info: "Route matching domains to a selected Profile. Switching browsing identities requires an explicit action.")
            }
            Section {
                Label("Music", systemImage: "music.note")
                Label("Navigation", systemImage: "map")
                Label("Documents & writing", systemImage: "doc.text")
                Label("Password manager", systemImage: "key")
            } header: {
                sectionHeader("Default apps", icon: "app", info: "iOS does not let third-party apps enumerate every installed app or silently assign arbitrary defaults. Links are handed to the system; Password AutoFill is managed in iOS Settings.")
            }
            Section {
                ForEach(browser.profiles) { profile in
                    HStack {
                        Text(profile.name)
                        Spacer()
                        if profile.id == browser.activeProfileID { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                    .contentShape(Rectangle()).onTapGesture { browser.switchProfile(profile.id) }
                }
                Button("Add Profile", systemImage: "plus") { browser.addProfile(name: "Profile \(browser.profiles.count + 1)") }
            } header: { Label("Profiles", systemImage: "person.crop.circle") }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemGroupedBackground))
        .onAppear { if selectedRuleProfile.isEmpty { selectedRuleProfile = browser.activeProfileID } }
        .onChange(of: browser.routingRules) { browser.persist() }
        .alert(infoTitle, isPresented: $showingInfo) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text(infoMessage)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
    }
}

struct HydrogenSecurityView: View {
    @EnvironmentObject private var browser: BrowserStore
    var body: some View {
        List {
            Section("Connection security") {
                LabeledContent("Website", value: browser.activeTab.flatMap { URL(string: $0.url)?.host } ?? "No page")
                LabeledContent("Connection", value: browser.activeTab?.url.hasPrefix("https://") == true ? "HTTPS" : "Not HTTPS")
                Text(browser.activeTab?.url.hasPrefix("https://") == true ? "WebKit validates the TLS connection using the system trust store." : "This page is not using an HTTPS connection.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Certificate chain") {
                Text(browser.certificateSummary).textSelection(.enabled).font(.system(.footnote, design: .monospaced))
            }
        }
        .navigationTitle("Security")
    }
}
