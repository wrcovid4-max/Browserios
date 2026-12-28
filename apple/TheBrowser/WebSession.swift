import SwiftUI
import WebKit

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#else
import AppKit
typealias PlatformImage = NSImage
#endif

struct PermissionPromptInfo: Identifiable {
    let id = UUID()
    let origin: String
    let kinds: [String]
    let decide: (_ allow: Bool) -> Void
}

/// Everything a session needs from the store, passed at creation so WebKit configuration is final before the view exists.
struct SessionContext {
    var dataStore: WKWebsiteDataStore
    var ruleList: WKContentRuleList?
    var shield: ShieldSettings
    var isPrivate: Bool
    var seed: String
    var captureCredentials: Bool
    var jsBlockedHosts: Set<String> = []
    var blockAiOverviews = false
    var textZoom = 100
}

private final class ScriptBridge: NSObject, WKScriptMessageHandler {
    weak var session: WebSession?
    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String else { return }
        session?.handlePageMessage(body, origin: "\(message.frameInfo.securityOrigin.protocol)://\(message.frameInfo.securityOrigin.host)", isMainFrame: message.frameInfo.isMainFrame)
    }
}

/// One WKWebView (Apple WebKit) per tab.
final class WebSession: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    let webView: WKWebView
    private(set) var context: SessionContext
    private let bridge = ScriptBridge()
    private var upgradedHosts = Set<String>()
    private var httpAllowed = Set<String>()
    private var lookalikeAllowed = Set<String>()
    private var hops = 0
    @Published var url = ""
    @Published var title = ""
    @Published var progress = 1.0
    /// The colour the page reports (theme-color or its background). Only read when the search bar is set to take the page's colour.
    @Published var pageColor: Color?
    @Published var pageIsLight = true
    @Published var canGoBack = false
    @Published var canGoForward = false

    var onOpenInNewTab: ((String) -> Void)?
    var onFinished: ((String, String) -> Void)?
    var onPermission: ((PermissionPromptInfo) -> Void)?
    var onDownload: ((WKDownload) -> Void)?
    var onShieldEvent: ((ShieldEvent, String) -> Void)?
    var onSecurityBlock: ((SecurityBlock) -> Void)?
    var onCredential: ((String, String, String) -> Void)?
    var onPageCommitted: ((String) -> Void)?
    var onPDF: ((URL) -> Void)?
    var onScrollBars: ((Bool) -> Void)?
    var onDocsTyping: ((Bool) -> Void)?
    var onPreviewLink: ((String) -> Void)?
    var onCopyLink: ((String) -> Void)?
    var canPreviewLinks: () -> Bool = { false }
    private var lastScrollY: CGFloat = 0
    private var scrollTravel: CGFloat = 0
    var interceptPDF: () -> Bool = { false }
    private var observers: [NSKeyValueObservation] = []

    init(context: SessionContext) {
        self.context = context
        let config = WKWebViewConfiguration()
        config.websiteDataStore = context.dataStore            // per-Profile (or non-persistent for private tabs)
        config.preferences.isFraudulentWebsiteWarningEnabled = true // Safe Browsing equivalent
        config.preferences.javaScriptCanOpenWindowsAutomatically = false // pop-up protection
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        if let list = context.ruleList, context.shield.enabled { config.userContentController.add(list) }
        // Page-start scripts (fingerprinting, GPC/DNT, referrer, consent banners) + the native event channel.
        let toggles = context.shield.effective()
        config.userContentController.add(bridge, name: "tbShield")
        if context.shield.enabled {
            config.userContentController.addUserScript(WKUserScript(source: ShieldScripts.pageScript(toggles, s: context.shield, seed: context.seed), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        else if context.shield.gpc {
            // "Do not sell or share my data" works even when tracker blocking is off.
            config.userContentController.addUserScript(WKUserScript(source: ShieldScripts.gpcScript(context.shield), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        if context.textZoom != 100 { config.userContentController.addUserScript(WKUserScript(source: ShieldScripts.zoomScript(context.textZoom), injectionTime: .atDocumentStart, forMainFrameOnly: false)) }
        if context.captureCredentials && !context.isPrivate {
            config.userContentController.addUserScript(WKUserScript(source: ShieldScripts.credentialScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        #if canImport(UIKit)
        config.allowsInlineMediaPlayback = true
        #endif
        #if os(iOS)
        config.allowsPictureInPictureMediaPlayback = true
        #endif
        webView = WKWebView(frame: .zero, configuration: config)
        SummaryTap.shared.install(on: webView)
        super.init()
        bridge.session = self
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        observers = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] w, _ in DispatchQueue.main.async { self?.progress = w.estimatedProgress } },
            webView.observe(\.url, options: [.new]) { [weak self] w, _ in DispatchQueue.main.async { self?.url = w.url?.absoluteString ?? "" } },
            webView.observe(\.title, options: [.new]) { [weak self] w, _ in DispatchQueue.main.async { self?.title = w.title ?? "" } },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] w, _ in DispatchQueue.main.async { self?.canGoBack = w.canGoBack } },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] w, _ in DispatchQueue.main.async { self?.canGoForward = w.canGoForward } },
        ]
        #if canImport(UIKit)
        observers.append(webView.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] view, _ in DispatchQueue.main.async { self?.scrolled(view) } })
        #endif
    }

    #if canImport(UIKit)
    /// Says when a finger scroll has gone far enough down (hide the bars) or back up (show them).
    private func scrolled(_ view: UIScrollView) {
        let y = view.contentOffset.y + view.adjustedContentInset.top
        let dy = y - lastScrollY
        lastScrollY = y
        guard view.isDragging || view.isDecelerating else { return }
        if y <= 8 { scrollTravel = 0; onScrollBars?(false); return }
        let room = view.contentSize.height - view.bounds.height
        guard room > 200, y < room else { return } // short pages and the bounce at the bottom
        if (dy > 0) != (scrollTravel > 0) { scrollTravel = 0 }
        scrollTravel += dy
        if scrollTravel > 24 { onScrollBars?(true) } else if scrollTravel < -24 { onScrollBars?(false) }
    }
    #endif

    #if os(iOS)
    /// Press and hold a link: preview it here, open it in a new tab, or copy it.
    @objc(webView:contextMenuConfigurationForElement:completionHandler:)
    func webView(_ webView: WKWebView, contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo, completionHandler: @escaping (UIContextMenuConfiguration?) -> Void) {
        guard canPreviewLinks(), let link = elementInfo.linkURL, ["http", "https"].contains(link.scheme?.lowercased() ?? "") else { completionHandler(nil); return }
        let url = link.absoluteString
        completionHandler(UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            UIMenu(title: url, children: [
                UIAction(title: "Preview here", image: UIImage(systemName: "eye")) { _ in self?.onPreviewLink?(url) },
                UIAction(title: "Open in new tab", image: UIImage(systemName: "plus.square.on.square")) { _ in self?.onOpenInNewTab?(url) },
                UIAction(title: "Copy link", image: UIImage(systemName: "doc.on.doc")) { _ in self?.onCopyLink?(url) },
            ])
        })
    }
    #endif

    func load(_ s: String) { loadChecked(s) }
    func goHome() {
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
    }

    /// Re-applies protection settings to a live page. Request rules change at once; page-start scripts run on the next load.
    func updateContext(_ ctx: SessionContext) {
        context = ctx
        let ucc = webView.configuration.userContentController
        ucc.removeAllContentRuleLists()
        if let list = ctx.ruleList, ctx.shield.enabled { ucc.add(list) }
        ucc.removeAllUserScripts()
        if ctx.shield.enabled {
            ucc.addUserScript(WKUserScript(source: ShieldScripts.pageScript(ctx.shield.effective(), s: ctx.shield, seed: ctx.seed), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        } else if ctx.shield.gpc {
            ucc.addUserScript(WKUserScript(source: ShieldScripts.gpcScript(ctx.shield), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        // Default zoom: for pages loaded from now on, and straight away for the page on screen.
        ucc.addUserScript(WKUserScript(source: ShieldScripts.zoomScript(ctx.textZoom), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        webView.evaluateJavaScript(ShieldScripts.zoomScript(ctx.textZoom), completionHandler: nil)
        if ctx.captureCredentials && !ctx.isPrivate {
            ucc.addUserScript(WKUserScript(source: ShieldScripts.credentialScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
    }
    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }
    func reload() { webView.reload() }
    func stop() { webView.stopLoading() }

    func evaluateString(_ js: String) async -> String {
        await withCheckedContinuation { cont in
            webView.evaluateJavaScript(js) { result, _ in cont.resume(returning: (result as? String) ?? "") }
        }
    }

    func find(_ text: String, forward: Bool = true) {
        let cfg = WKFindConfiguration()
        cfg.backwards = !forward
        cfg.wraps = true
        webView.find(text, configuration: cfg) { _ in }
    }

    func snapshot() async -> PlatformImage? {
        await withCheckedContinuation { cont in
            let cfg = WKSnapshotConfiguration(); cfg.snapshotWidth = 360
            webView.takeSnapshot(with: cfg) { image, _ in cont.resume(returning: image) }
        }
    }

    func printPage() {
        #if os(macOS)
        webView.printOperation(with: NSPrintInfo.shared).run()
        #elseif os(iOS)
        let c = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil); info.jobName = title.isEmpty ? "Page" : title; info.outputType = .general
        c.printInfo = info
        c.printFormatter = webView.viewPrintFormatter()
        c.present(animated: true)
        #endif
    }

    // MARK: Security-aware navigation
    func handlePageMessage(_ body: String, origin: String, isMainFrame: Bool) {
        guard let sep = body.firstIndex(of: "|") else { return }
        let type = String(body[..<sep]), rest = String(body[body.index(after: sep)...])
        if type == "docs" { if isMainFrame && origin == "https://docs.google.com" { onDocsTyping?(rest == "typing") }; return }
        if type == "ev", let e = ShieldEvent(rawValue: rest) {
            guard context.shield.enabled, !context.shield.siteOff.contains(webView.url?.host?.lowercased() ?? "") else { return }
            onShieldEvent?(e, webView.url?.host ?? "")
        } else if type == "cred", isMainFrame, !context.isPrivate, context.captureCredentials,
                  let d = rest.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  (o["origin"] as? String) == origin {
            onCredential?(origin, o["user"] as? String ?? "", o["pass"] as? String ?? "") // never log these
        }
    }

    private enum Decision { case allow, rewrite(URL), stop(SecurityBlock?) }

    private func decide(_ url: URL, depth: Int = 0) -> Decision {
        guard let scheme = url.scheme?.lowercased() else { return .stop(nil) }
        if ["about", "data", "blob"].contains(scheme) { return .allow }
        guard ["http", "https"].contains(scheme), let host = url.host?.lowercased() else { return .stop(nil) }
        let sh = context.shield, t = sh.effective()
        let privacyOn = sh.enabled && !sh.siteOff.contains(host)
        var out = url

        // 1. IDN / lookalike (security: stays on even when shields are off for the site)
        if !lookalikeAllowed.contains(host) {
            let findings = UrlSafety.analyse(host: host)
            if !findings.isEmpty {
                onShieldEvent?(.lookalike, host)
                return .stop(SecurityBlock(kind: "lookalike", url: url.absoluteString, host: host, title: "This address may be imitating another site",
                    explanation: "The address uses characters or spelling that resemble a well-known site. Phishing pages often do this.", details: findings,
                    proceed: { [weak self] in self?.lookalikeAllowed.insert(host); self?.webView.load(URLRequest(url: url)) }))
            }
        }
        // 2. Link-wrapper bounce pages
        if privacyOn, t.bounce, depth < 2, let dest = UrlCleaner.unwrap(url) {
            onShieldEvent?(.bounceUnwrapped, host)
            if case .allow = decide(dest, depth: depth + 1) { return .rewrite(dest) }
            return decide(dest, depth: depth + 1)
        }
        // 3. Tracking parameters
        if privacyOn, t.stripParams, let cleaned = UrlCleaner.clean(out) { out = cleaned; onShieldEvent?(.paramStripped, host) }
        // 4. HTTPS-First / Strict
        if out.scheme == "http", sh.httpsMode != "off", !httpAllowed.contains(host), !(host == "localhost" || host.hasSuffix(".local")),
           var c = URLComponents(url: out, resolvingAgainstBaseURL: false) {
            c.scheme = "https"
            if let https = c.url { out = https; upgradedHosts.insert(host); onShieldEvent?(.httpsUpgrade, host) }
        }
        return out == url ? .allow : .rewrite(out)
    }

    /// Our own loads go through the same checks as links the user taps.
    func loadChecked(_ s: String) {
        guard let u = URL(string: s) else { return }
        switch decide(u) {
        case .allow: webView.load(signalledRequest(u))
        case .rewrite(let n): webView.load(signalledRequest(n))
        case .stop(let b): if let b { onSecurityBlock?(b) }
        }
    }

    /// Adds the "do not sell or share my data" (Sec-GPC) and Do Not Track headers to a page load. Each one is its own setting.
    private func signalledRequest(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url)
        if context.shield.gpc { r.setValue("1", forHTTPHeaderField: "Sec-GPC") }
        if context.shield.dnt { r.setValue("1", forHTTPHeaderField: "DNT") }
        return r
    }

    /// Google's "Web" view (udm=14) leaves out AI Overviews. A Google search with no view chosen is sent there;
    /// Images, News and the other tabs set their own view and are left alone. nil = nothing to change.
    static func googleWithoutAiOverview(_ url: URL) -> URL? {
        guard let host = url.host?.lowercased(), url.path == "/search",
              host.range(of: #"^(www\.)?google\.[a-z.]{2,}$"#, options: .regularExpression) != nil,
              var c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let items = c.queryItems ?? []
        if items.contains(where: { $0.name == "udm" || $0.name == "tbm" }) { return nil }
        guard let q = items.first(where: { $0.name == "q" })?.value, !q.isEmpty else { return nil }
        c.queryItems = items + [URLQueryItem(name: "udm", value: "14")]
        return c.url
    }

    // MARK: WKNavigationDelegate
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        if action.shouldPerformDownload { decisionHandler(.download, preferences); return }
        guard let url = action.request.url else { decisionHandler(.cancel, preferences); return }
        if action.targetFrame?.isMainFrame ?? true {
            let host = url.host?.lowercased() ?? ""
            preferences.allowsContentJavaScript = !context.jsBlockedHosts.contains(host) // per-site JavaScript policy
            if context.blockAiOverviews, let plain = Self.googleWithoutAiOverview(url) {
                decisionHandler(.cancel, preferences); DispatchQueue.main.async { self.webView.load(URLRequest(url: plain)) }; return
            }
            switch decide(url) {
            case .allow: decisionHandler(.allow, preferences)
            case .rewrite(let n): decisionHandler(.cancel, preferences); DispatchQueue.main.async { self.webView.load(URLRequest(url: n)) }
            case .stop(let b): decisionHandler(.cancel, preferences); if let b { DispatchQueue.main.async { self.onSecurityBlock?(b) } }
            }
        } else {
            decisionHandler(["http", "https", "about", "data", "blob"].contains(url.scheme?.lowercased() ?? "") ? .allow : .cancel, preferences)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        onPageCommitted?(webView.url?.absoluteString ?? "")
    }

    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        hops += 1
        if hops >= 4, let u = webView.url {
            hops = 0
            webView.stopLoading()
            onShieldEvent?(.suspiciousRedirect, u.host ?? "")
            onSecurityBlock?(SecurityBlock(kind: "redirect", url: u.absoluteString, host: u.host ?? "", title: "This page keeps redirecting you",
                explanation: "Several automatic redirects happened in a row. Some phishing and tracking chains work this way.", details: ["Next stop: \(u.host ?? "")"],
                proceed: { [weak self] in self?.webView.load(URLRequest(url: u)) }))
        }
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { hops = 0 }

    /// Certificate validation is never bypassed: WebKit rejects invalid certificates and we show why. There is no "proceed".
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let ns = error as NSError
        guard ns.domain == NSURLErrorDomain, let failing = ns.userInfo[NSURLErrorFailingURLErrorKey] as? URL, let host = failing.host?.lowercased() else { return }
        let certCodes = [NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateHasBadDate, NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot, NSURLErrorServerCertificateNotYetValid]
        if certCodes.contains(ns.code) {
            onShieldEvent?(.certError, host)
            let reason: String
            switch ns.code {
            case NSURLErrorServerCertificateHasBadDate: reason = "The certificate has expired or its dates are invalid."
            case NSURLErrorServerCertificateNotYetValid: reason = "The certificate is not valid yet (check your device's date and time)."
            case NSURLErrorServerCertificateHasUnknownRoot: reason = "The certificate was issued by an authority your device does not know."
            case NSURLErrorServerCertificateUntrusted: reason = "The certificate was not issued by an authority your device trusts."
            default: reason = "A secure connection could not be established."
            }
            onSecurityBlock?(SecurityBlock(kind: "cert", url: failing.absoluteString, host: host, title: "Your connection is not private",
                explanation: "Attackers might be trying to steal your information from \(host) (for example passwords, messages or cards). TheBrowser stopped the page because its certificate can't be trusted.",
                details: [reason, "Error \(ns.code): \(ns.localizedDescription)"], proceed: nil))
        } else if upgradedHosts.contains(host), [NSURLErrorCannotConnectToHost, NSURLErrorTimedOut, NSURLErrorNetworkConnectionLost].contains(ns.code) {
            let strict = context.shield.httpsMode == "strict"
            var c = URLComponents(url: failing, resolvingAgainstBaseURL: false); c?.scheme = "http"
            let http = c?.url ?? failing
            onSecurityBlock?(SecurityBlock(kind: "https_only", url: http.absoluteString, host: host, title: "This site doesn't support a secure connection",
                explanation: strict ? "Strict HTTPS mode is on, so TheBrowser will not open this site over an unencrypted connection."
                    : "HTTPS-First tried a secure connection and it failed. Opening the site over HTTP would let others on the network read or change what you send and receive.",
                details: ["Tried: \(failing.absoluteString)", "Error \(ns.code)"],
                proceed: strict ? nil : { [weak self] in self?.httpAllowed.insert(host); self?.webView.load(URLRequest(url: http)) }))
        }
    }

    func fillCredential(user: String, pass: String) async -> Bool {
        await evaluateString(ShieldScripts.fill(user: user, pass: pass)) == "ok"
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.response.mimeType == "application/pdf", response.isForMainFrame, interceptPDF(), let u = response.response.url { decisionHandler(.cancel); onPDF?(u); return }
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")?.lowercased() ?? ""
        decisionHandler(!response.canShowMIMEType || disposition.hasPrefix("attachment") ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { adopt(download) }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { adopt(download) }
    private func adopt(_ d: WKDownload) { d.delegate = self; onDownload?(d) }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let u = webView.url?.absoluteString { onFinished?(u, webView.title ?? "") }
        refreshPageColor()
    }

    /// Reads the colour at the edge of the page the search bar sits against, from the pixels actually on screen (works for gradients and
    /// pages with no theme-color). Falls back to the page's own colour. Never leaves the device; does nothing unless the style needs it.
    func refreshPageColor() {
        let settings = BrowserStore.shared.state.settings
        guard settings.searchBarStyle == "compact_color" else { if pageColor != nil { pageColor = nil }; return }
        let bottom = settings.searchBarPosition == "bottom"
        let cfg = WKSnapshotConfiguration(); cfg.snapshotWidth = 48
        webView.takeSnapshot(with: cfg) { [weak self] image, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if let image, let c = WebSession.edgeColor(image, bottom: bottom) {
                    self.pageColor = Color(red: c.r, green: c.g, blue: c.b); self.pageIsLight = CSSColor.isLight(c)
                } else { self.refreshPageColorFromCSS() }
            }
        }
    }

    private func refreshPageColorFromCSS() {
        webView.evaluateJavaScript(ShieldScripts.pageColorScript) { [weak self] result, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if let css = result as? String, let c = CSSColor.parse(css) { self.pageColor = Color(red: c.r, green: c.g, blue: c.b); self.pageIsLight = CSSColor.isLight(c) }
                else { self.pageColor = nil }
            }
        }
    }

    /// Average colour of the thin band along the top or bottom edge of a snapshot.
    static func edgeColor(_ image: PlatformImage, bottom: Bool) -> (r: Double, g: Double, b: Double)? {
        #if canImport(UIKit)
        guard let cg = image.cgImage else { return nil }
        #else
        var rect = CGRect(origin: .zero, size: image.size)
        guard let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return nil }
        #endif
        let w = cg.width, h = cg.height
        guard w > 0, h > 1 else { return nil }
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }
        let band = max(2, Int(Double(h) * 0.04))
        let rows = bottom ? Array((h - band)..<h) : Array(0..<band)   // the first row of the bitmap is the top of the picture
        var r = 0.0, g = 0.0, b = 0.0, n = 0.0
        for y in rows { for x in 0..<w {
            let i = (y * w + x) * 4
            r += Double(px[i]); g += Double(px[i + 1]); b += Double(px[i + 2]); n += 1
        } }
        guard n > 0 else { return nil }
        return (r / n / 255, g / n / 255, b / n / 255)
    }


    // MARK: WKDownloadDelegate (destination + completion are handled by DownloadCenter via the delegate hooks below)
    var downloadDestination: ((WKDownload, String, @escaping (URL?) -> Void) -> Void)?
    var downloadFinished: ((WKDownload, Error?, Data?) -> Void)?

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        if let d = downloadDestination { d(download, suggestedFilename, completionHandler) } else { completionHandler(nil) }
    }
    func downloadDidFinish(_ download: WKDownload) { downloadFinished?(download, nil, nil) }
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) { downloadFinished?(download, error, resumeData) }

    // MARK: WKUIDelegate
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // Only user-activated links open a new tab; scripted pop-ups are dropped.
        if action.navigationType == .linkActivated, let u = action.request.url?.absoluteString { onOpenInNewTab?(u) }
        return nil
    }

    // Camera / microphone: asked per site, remembered only if the user says so.
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let kinds: [String]
        switch type {
        case .camera: kinds = ["camera"]
        case .microphone: kinds = ["microphone"]
        default: kinds = ["camera", "microphone"]
        }
        let originString = "\(origin.protocol)://\(origin.host)"
        guard let prompt = onPermission else { decisionHandler(.deny); return }
        prompt(PermissionPromptInfo(origin: originString, kinds: kinds) { allow in decisionHandler(allow ? .grant : .deny) })
    }
}

#if canImport(UIKit)
struct WebViewHost: UIViewRepresentable {
    let session: WebSession
    func makeUIView(context: Context) -> WKWebView { session.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#else
struct WebViewHost: NSViewRepresentable {
    let session: WebSession
    func makeNSView(context: Context) -> WKWebView { session.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif