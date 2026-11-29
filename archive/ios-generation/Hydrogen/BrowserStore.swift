import SwiftUI
import WebKit
import Security
import CryptoKit

struct BrowserProfile: Identifiable, Codable, Hashable {
    var id: String
    var name: String
}
struct BrowserTab: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var url: String = ""
    var title: String = "New tab"
    var profileID: String
    var isPrivate: Bool = false
    var isHidden: Bool = false
}
struct BrowserFavourite: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var profileID: String
    var url: String
    var title: String
}
struct RoutingRule: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var pattern: String
    var profileID: String
    var openInNewTab: Bool = false
    var enabled: Bool = true
}

@MainActor
final class BrowserStore: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var profiles: [BrowserProfile] = [BrowserProfile(id: UUID().uuidString, name: "Personal")]
    @Published var activeProfileID = ""
    @Published var tabs: [BrowserTab] = []
    @Published var activeTabID: UUID?
    @Published var favourites: [BrowserFavourite] = []
    @Published var routingRules: [RoutingRule] = []
    @Published var addressDraft = ""
    @Published var showSettings = false
    @Published var showSecurity = false
    @Published var showFavourites = false
    @Published var themeMode = "system"
    @Published var strictHTTPS = false
    @Published var atcEnabled = true
    @Published var showRouteConfirmation = false
    private var pendingRouteURL: String?
    private var pendingRouteProfileID: String?
    @Published var certificateSummary = "No certificate has been inspected yet."

    private var webViews: [UUID: WKWebView] = [:]
    private let storageKey = "hydrogen.ios.browser-state.v1"

    var activeTab: BrowserTab? { tabs.first(where: { $0.id == activeTabID }) }
    var activeFavourites: [BrowserFavourite] { favourites.filter { $0.profileID == activeProfileID } }
    var visibleTabs: [BrowserTab] { tabs.filter { $0.profileID == activeProfileID && !$0.isHidden } }
    var hiddenTabs: [BrowserTab] { tabs.filter { $0.profileID == activeProfileID && $0.isHidden } }
    var activeWebView: WKWebView? { activeTabID.flatMap { webViews[$0] } }

    override init() {
        super.init()
        restore()
        if activeProfileID.isEmpty { activeProfileID = profiles.first?.id ?? UUID().uuidString }
        if tabs.isEmpty { createTab() }
        if activeTabID == nil { activeTabID = tabs.first?.id }
        addressDraft = activeTab?.url ?? ""
    }

    func webView(for tab: BrowserTab) -> WKWebView {
        if let existing = webViews[tab.id] { return existing }
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        if tab.isPrivate {
            configuration.websiteDataStore = .nonPersistent()
        } else if let profileUUID = UUID(uuidString: tab.profileID) {
            configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: profileUUID)
        }
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        view.allowsBackForwardNavigationGestures = true
        webViews[tab.id] = view
        if let url = URL(string: tab.url), !tab.url.isEmpty, tab.url != "about:blank" {
            view.load(URLRequest(url: url))
        }
        return view
    }

    func createTab(private isPrivate: Bool = false, url: String = "") {
        let tab = BrowserTab(url: url, title: url.isEmpty ? "New tab" : url, profileID: activeProfileID, isPrivate: isPrivate)
        tabs.append(tab)
        activeTabID = tab.id
        addressDraft = url
        persist()
    }
    func selectTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        if tab.isHidden { updateTab(id) { $0.isHidden = false } }
        activeTabID = id
        activeProfileID = tab.profileID
        addressDraft = tab.url
    }
    func closeTab(_ id: UUID) {
        webViews.removeValue(forKey: id)?.stopLoading()
        tabs.removeAll { $0.id == id }
        if activeTabID == id {
            activeTabID = tabs.first(where: { $0.profileID == activeProfileID })?.id
            if activeTabID == nil { createTab() }
        }
        persist()
    }
    func home() {
        guard let tab = activeTab else { createTab(); return }
        webViews[tab.id]?.stopLoading()
        webViews[tab.id]?.load(URLRequest(url: URL(string: "about:blank")!))
        updateTab(tab.id) { $0.url = ""; $0.title = "New tab"; $0.isHidden = false }
        addressDraft = ""
    }
    func navigate(_ input: String) {
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let destination: URL?
        if raw.contains(" ") || (!raw.contains(".") && !raw.contains("://")) {
            var components = URLComponents(string: "https://duckduckgo.com/")
            components?.queryItems = [URLQueryItem(name: "q", value: raw)]
            destination = components?.url
        } else {
            destination = URL(string: raw.contains("://") ? raw : "https://" + raw)
        }
        guard let url = destination else { return }
        if atcEnabled, let host = url.host?.lowercased(),
           let rule = routingRules.first(where: { $0.enabled && matches(host: host, pattern: $0.pattern) }) {
            if rule.profileID != activeProfileID {
                pendingRouteURL = url.absoluteString
                pendingRouteProfileID = rule.profileID
                showRouteConfirmation = true
                return
            }
            if rule.openInNewTab { createTab(url: url.absoluteString); return }
        }
        if activeTab == nil { createTab() }
        guard let id = activeTabID else { return }
        updateTab(id) { $0.url = url.absoluteString; $0.title = url.host ?? url.absoluteString; $0.isHidden = false }
        webViews[id]?.load(URLRequest(url: url))
        addressDraft = url.absoluteString
    }
    func updateTab(_ id: UUID, change: (inout BrowserTab) -> Void) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        change(&tabs[index])
        persist()
    }
    func toggleHidden(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }), !tab.isPrivate else { return }
        let hide = !tab.isHidden
        if hide && activeTabID == id, let next = visibleTabs.first(where: { $0.id != id }) { activeTabID = next.id }
        updateTab(id) { $0.isHidden = hide }
    }
    func addFavourite() {
        guard let tab = activeTab, URL(string: tab.url)?.scheme != nil else { return }
        if let existing = favourites.first(where: { $0.profileID == activeProfileID && $0.url == tab.url }) {
            favourites.removeAll { $0.id == existing.id }
        } else {
            favourites.append(BrowserFavourite(profileID: activeProfileID, url: tab.url, title: tab.title))
        }
        persist()
    }
    func openFavourite(_ item: BrowserFavourite) {
        if activeTab == nil { createTab() }
        navigate(item.url)
        showFavourites = false
    }
    func addProfile(name: String) {
        let profile = BrowserProfile(id: UUID().uuidString, name: name)
        profiles.append(profile)
        activeProfileID = profile.id
        createTab()
        persist()
    }
    func switchProfile(_ id: String) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        activeProfileID = id
        if let tab = tabs.first(where: { $0.profileID == id && !$0.isHidden }) { activeTabID = tab.id }
        else { createTab() }
        addressDraft = activeTab?.url ?? ""
    }
    func openGemini() { createTab(url: "https://gemini.google.com/app") }
    private func matches(host: String, pattern: String) -> Bool {
        let p = pattern.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if p.hasPrefix("*.") { let suffix = String(p.dropFirst(2)); return host == suffix || host.hasSuffix("." + suffix) }
        if p.hasPrefix("*") { let suffix = String(p.dropFirst()); return host == suffix || host.hasSuffix(suffix) }
        return host == p || host.hasSuffix("." + p)
    }
    func confirmRoute() {
        guard let url = pendingRouteURL, let profile = pendingRouteProfileID else { return }
        activeProfileID = profile
        pendingRouteURL = nil
        pendingRouteProfileID = nil
        showRouteConfirmation = false
        createTab(url: url)
    }

    func persist() {
        let payload = PersistedBrowserState(profiles: profiles, activeProfileID: activeProfileID, tabs: tabs.filter { !$0.isPrivate }, activeTabID: activeTabID, favourites: favourites, routingRules: routingRules, themeMode: themeMode, strictHTTPS: strictHTTPS, atcEnabled: atcEnabled)
        if let data = try? JSONEncoder().encode(payload) { UserDefaults.standard.set(data, forKey: storageKey) }
    }
    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let payload = try? JSONDecoder().decode(PersistedBrowserState.self, from: data) else { return }
        profiles = payload.profiles
        activeProfileID = payload.activeProfileID
        tabs = payload.tabs
        activeTabID = payload.activeTabID
        favourites = payload.favourites
        routingRules = payload.routingRules
        themeMode = payload.themeMode
        strictHTTPS = payload.strictHTTPS
        atcEnabled = payload.atcEnabled
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let id = webViews.first(where: { $0.value === webView })?.key else { return }
        updateTab(id) { $0.url = webView.url?.absoluteString ?? $0.url; $0.title = webView.title ?? webView.url?.host ?? $0.title }
        if activeTabID == id { addressDraft = webView.url?.absoluteString ?? "" }
    }
    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        var trustError: CFError?
        if SecTrustEvaluateWithError(trust, &trustError) {
            let chain = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
            certificateSummary = chain.enumerated().map { index, certificate in
                let subject = SecCertificateCopySubjectSummary(certificate) as String? ?? "Certificate"
                let digest = SHA256.hash(data: SecCertificateCopyData(certificate) as Data).map { String(format: "%02X", $0) }.joined(separator: ":")
                return "\(index == 0 ? "Leaf" : "CA") · \(subject)\nSHA-256: \(digest)"
            }.joined(separator: "\n\n")
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            certificateSummary = "The TLS certificate could not be validated: \(trustError?.localizedDescription ?? "unknown trust error")."
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}

private struct PersistedBrowserState: Codable {
    var profiles: [BrowserProfile]
    var activeProfileID: String
    var tabs: [BrowserTab]
    var activeTabID: UUID?
    var favourites: [BrowserFavourite]
    var routingRules: [RoutingRule]
    var themeMode: String
    var strictHTTPS: Bool
    var atcEnabled: Bool
}
