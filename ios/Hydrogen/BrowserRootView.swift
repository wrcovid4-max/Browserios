import SwiftUI
import WebKit

struct BrowserRootView: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var showMenu = false
    @State private var showTabs = false

    var body: some View {
        GeometryReader { geometry in
            let duoExpanded = geometry.size.width >= 440
            HStack(spacing: 0) {
                if duoExpanded {
                    tabRail.frame(width: 68)
                    Rectangle().fill(Color(uiColor: .separator).opacity(0.35)).frame(width: 0.5)
                }
                VStack(spacing: 0) {
                    toolbar(duoExpanded: duoExpanded)
                    Divider()
                    if !duoExpanded && !browser.hiddenTabs.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(browser.hiddenTabs) { tab in
                                    Button { browser.selectTab(tab.id) } label: { Image(systemName: "eye.slash").frame(width: 34, height: 30) }
                                        .accessibilityLabel("Restore hidden tab: " + tab.title)
                                }
                            }.padding(.horizontal, 8).padding(.vertical, 4)
                        }.background(Color(uiColor: .secondarySystemBackground))
                    }
                    if let tab = browser.activeTab {
                        HydrogenWebView(browser: browser, tab: tab).id(tab.id)
                    } else {
                        ContentUnavailableView("No open tabs", systemImage: "safari", description: Text("Create a tab to start browsing."))
                    }
                    bottomBar(duoExpanded: duoExpanded)
                }
            }
            .background(Color(uiColor: .systemBackground))
        }
        .sheet(isPresented: $browser.showSettings) { NavigationStack { HydrogenSettingsView().environmentObject(browser) } }
        .sheet(isPresented: $browser.showSecurity) { NavigationStack { HydrogenSecurityView().environmentObject(browser) } }
        .sheet(isPresented: $browser.showFavourites) { NavigationStack { FavouritesView().environmentObject(browser) } }
        .sheet(isPresented: $showTabs) { NavigationStack { TabListView().environmentObject(browser) } }
        .alert("Open in another Profile?", isPresented: $browser.showRouteConfirmation) { Button("Open") { browser.confirmRoute() }; Button("Cancel", role: .cancel) {} } message: { Text("Air Traffic Control matched this address to a different Profile. Open it in a separate tab there?") }
        .confirmationDialog("Hydrogen", isPresented: $showMenu, titleVisibility: .visible) {
            Button("New tab") { browser.createTab() }
            Button("New private tab") { browser.createTab(private: true) }
            Button("Favourites") { browser.showFavourites = true }
            Button("Gemini") { browser.openGemini() }
            Button("Settings") { browser.showSettings = true }
            Button("Website security") { browser.showSecurity = true }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func toolbar(duoExpanded: Bool) -> some View {
        HStack(spacing: 5) {
            Menu {
                Button("New tab", systemImage: "plus") { browser.createTab() }
                Button("Favourites", systemImage: "star") { browser.showFavourites = true }
                Button("Gemini", systemImage: "sparkles") { browser.openGemini() }
                Button("Settings", systemImage: "gear") { browser.showSettings = true }
            } label: { Image(systemName: "line.3.horizontal").frame(width: 32, height: 42) }
            Button { browser.home() } label: { Image(systemName: "house").frame(width: 30, height: 42) }
            if duoExpanded {
                Button { browser.activeWebView?.goBack() } label: { Image(systemName: "chevron.left").frame(width: 26, height: 42) }.disabled(!(browser.activeWebView?.canGoBack ?? false))
                Button { browser.activeWebView?.goForward() } label: { Image(systemName: "chevron.right").frame(width: 26, height: 42) }.disabled(!(browser.activeWebView?.canGoForward ?? false))
            }
            HStack(spacing: 6) {
                TextField("Search or enter address", text: $browser.addressDraft)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL).submitLabel(.go)
                    .onSubmit { browser.navigate(browser.addressDraft) }
                Button { browser.showSecurity = true } label: {
                    Image(systemName: browser.activeTab?.url.hasPrefix("https://") == true ? "lock.fill" : "exclamationmark.triangle")
                        .foregroundColor(browser.activeTab?.url.hasPrefix("https://") == true ? Color(uiColor: .secondaryLabel) : Color.orange)
                }
                .accessibilityLabel("Website security details")
            }
            .padding(.horizontal, 11).frame(minHeight: 40)
            .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Color(uiColor: .separator).opacity(0.28), lineWidth: 0.7)
            }
            Button { browser.activeWebView?.reload() } label: { Image(systemName: "arrow.clockwise").frame(width: 28, height: 42) }
        }
        .buttonStyle(.plain).padding(.horizontal, 9).padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(uiColor: .separator).opacity(0.35)).frame(height: 0.5)
        }
    }

    private var tabRail: some View {
        VStack(spacing: 8) {
            Button { browser.createTab() } label: { Image(systemName: "plus").frame(width: 42, height: 42) }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(browser.tabs.filter { $0.profileID == browser.activeProfileID }) { tab in
                        Button { browser.selectTab(tab.id) } label: {
                            Image(systemName: tab.isHidden ? "eye.slash" : (tab.id == browser.activeTabID ? "globe.americas.fill" : "globe"))
                                .frame(width: 42, height: 42)
                                .background(tab.id == browser.activeTabID ? Color.accentColor.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 11))
                        }
                        .contextMenu {
                            Button(tab.isHidden ? "Show tab" : "Hide tab", systemImage: tab.isHidden ? "eye" : "eye.slash") { browser.toggleHidden(tab.id) }
                            Button("Close tab", systemImage: "xmark", role: .destructive) { browser.closeTab(tab.id) }
                        }
                        .accessibilityLabel(tab.title)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { browser.showFavourites = true } label: { Image(systemName: "star").frame(width: 42, height: 42) }
            Button { browser.showSettings = true } label: { Image(systemName: "gear").frame(width: 42, height: 42) }
        }
        .buttonStyle(.plain).padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color(uiColor: .separator).opacity(0.35)).frame(width: 0.5)
        }
    }

    private func bottomBar(duoExpanded: Bool) -> some View {
        HStack {
            Button { browser.activeWebView?.goBack() } label: { Label("Back", systemImage: "chevron.left") }
            Spacer()
            Button { browser.activeWebView?.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
            Spacer()
            Button { browser.addFavourite() } label: { Label("Favourite", systemImage: "star") }
            Spacer()
            Button { showTabs = true } label: { Label("Tabs", systemImage: "square.on.square") }
            Spacer()
            Button { showMenu = true } label: { Label("More", systemImage: "ellipsis") }
        }
        .font(.system(size: duoExpanded ? 12 : 11, weight: .medium))
        .buttonStyle(.plain).padding(.horizontal, 12).padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(Color(uiColor: .separator).opacity(0.35)).frame(height: 0.5)
        }
    }
}

private struct FavouritesView: View {
    @EnvironmentObject private var browser: BrowserStore
    var body: some View {
        List {
            if browser.activeFavourites.isEmpty {
                ContentUnavailableView("No favourites", systemImage: "star", description: Text("Save a page with the Favourite control. Favourites are kept separately for each Profile."))
            }
            ForEach(browser.activeFavourites) { item in
                Button {
                    browser.openFavourite(item)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).foregroundStyle(.primary)
                        Text(item.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .swipeActions {
                    Button("Remove", systemImage: "star.slash", role: .destructive) {
                        browser.favourites.removeAll { $0.id == item.id }
                        browser.persist()
                    }
                }
            }
        }
        .navigationTitle("Favourites")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { browser.showFavourites = false } } }
    }
}

private struct TabListView: View {
    @EnvironmentObject private var browser: BrowserStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            Section("Open tabs") {
                ForEach(browser.tabs.filter { $0.profileID == browser.activeProfileID }) { tab in
                    HStack {
                        Button { browser.selectTab(tab.id); dismiss() } label: {
                            HStack {
                                Image(systemName: tab.isHidden ? "eye.slash" : "globe")
                                VStack(alignment: .leading) {
                                    Text(tab.title).foregroundStyle(.primary).lineLimit(1)
                                    Text(tab.url.isEmpty ? "New tab" : tab.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                        Spacer()
                        Button(role: .destructive) { browser.closeTab(tab.id) } label: { Image(systemName: "xmark.circle") }
                    }
                    .swipeActions {
                        Button(tab.isHidden ? "Show" : "Hide", systemImage: tab.isHidden ? "eye" : "eye.slash") { browser.toggleHidden(tab.id) }
                    }
                }
            }
        }
        .navigationTitle("Tabs")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("New tab", systemImage: "plus") { browser.createTab(); dismiss() } }
            ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
        }
    }
}
