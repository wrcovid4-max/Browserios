import SwiftUI
import UIKit
import WebKit
#if os(iOS)
import QuickLook
#endif

/// Android parity: find in page, desktop site and page screenshot.
struct PageToolsButtons: View {
    let session: WebSession?
    @EnvironmentObject private var store: BrowserStore
    var body: some View {
        if let url = session?.webView.url {
            ShareLink(item: url) { Label("Send to another device", systemImage: "square.and.arrow.up") }
        }
        Button("Find in colour", systemImage: "highlighter") { store.countUse("Find in colour"); session?.findInColour() }
        // Placeholders: both need Apple capabilities this build doesn't have.
        Button("Private DNS (needs Apple approval)", systemImage: "network.badge.shield.half.filled") {}
        Button("Sync between devices (needs Apple approval)", systemImage: "arrow.triangle.2.circlepath.icloud") {}
        Button("Watch price and stock", systemImage: "tag") { store.countUse("Watch price and stock"); session?.watchPrice() }
        Button("Track your order", systemImage: "shippingbox") {
            store.countUse("Track your order")
            OrdersView.show { url in _ = store.newTab(url: url, openCommandBar: false) }
        }
        Button("Write with AI", systemImage: "square.and.pencil") { store.countUse("Write with AI"); WriteWithAIView.show() }
        Button("Connection speed test", systemImage: "speedometer") { store.countUse("Connection speed test"); SpeedTest.run() }
        Button("Reopen closed tab", systemImage: "arrow.uturn.backward") { store.countUse("Reopen closed tab"); store.reopenClosedTab() }
            .keyboardShortcut("t", modifiers: [.command, .shift])
            .disabled(store.recentlyClosed.isEmpty)
        Button("Hide distracting items (on / off)", systemImage: "eye.slash") { store.countUse("Hide distracting items (on / off)"); session?.toggleHideItems() }
        Button("Find in page", systemImage: "text.magnifyingglass") { store.countUse("Find in page"); session?.findInPage() }
        Button("Desktop / mobile site", systemImage: "desktopcomputer") { store.countUse("Desktop / mobile site"); session?.toggleDesktopSite() }
#if os(iOS)
        Button("Mark up with Pencil", systemImage: "pencil.tip.crop.circle") { store.countUse("Mark up with Pencil"); session?.markUp() }
#endif
#if os(iOS)
        Button("Screenshot to Photos", systemImage: "camera.viewfinder") { store.countUse("Screenshot to Photos"); session?.saveScreenshot() }
#endif
    }
}

extension WebSession {
    @MainActor func findInPage() {
        webView.isFindInteractionEnabled = true
        webView.findInteraction?.presentFindNavigator(showingReplace: false)
    }

    @MainActor func toggleDesktopSite() {
        let desktop = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.0 Safari/605.1.15"
        webView.customUserAgent = webView.customUserAgent == desktop ? nil : desktop
        webView.reload()
    }

#if os(iOS)
    @MainActor func saveScreenshot() {
        webView.takeSnapshot(with: nil) { image, _ in
            if let image { UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil) }
        }
    }
#endif
}

#if os(iOS)
extension WebSession {
    @MainActor func markUp() {
        webView.takeSnapshot(with: nil) { image, _ in
            if let image { MarkupPreview.show(image) }
        }
    }
}

/// iPad: opens a picture of the page in the system markup editor.
@MainActor final class MarkupPreview: NSObject, @preconcurrency QLPreviewControllerDataSource, @preconcurrency QLPreviewControllerDelegate {
    private static var current: MarkupPreview?
    private let url: URL
    private init(url: URL) { self.url = url }

    static func show(_ image: UIImage) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Page.png")
        guard let data = image.pngData(), (try? data.write(to: url)) != nil else { return }
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        let source = MarkupPreview(url: url)
        current = source
        let preview = QLPreviewController()
        preview.dataSource = source
        preview.delegate = source
        top?.present(preview, animated: true)
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { url as NSURL }
    func previewController(_ controller: QLPreviewController, editingModeFor previewItem: QLPreviewItem) -> QLPreviewItemEditingMode { .createCopy }
    func previewController(_ controller: QLPreviewController, didSaveEditedCopyOf previewItem: QLPreviewItem, at modifiedContentsURL: URL) {
        if let image = UIImage(contentsOfFile: modifiedContentsURL.path) { UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil) }
    }
}
#endif

struct OnscreenPage: ViewModifier {
    @EnvironmentObject private var store: BrowserStore
    private var url: URL? {
        guard let tab = store.activeTab, !tab.isPrivate, let url = URL(string: tab.url), url.scheme == "https" else { return nil }
        return url
    }
    func body(content: Content) -> some View {
        content.userActivity(NSUserActivityTypeBrowsingWeb, isActive: url != nil) { activity in
            activity.webpageURL = url
            activity.title = store.activeTab?.title
        }
    }
}

extension WebSession {
    /// Android parity: while on, tapping part of a page hides it. Reload brings it back.
    @MainActor func toggleHideItems() {
        webView.evaluateJavaScript("""
        (function () {
          if (window.__hydrogenHide) {
            document.removeEventListener('click', window.__hydrogenHide, true);
            window.__hydrogenHide = null;
            return;
          }
          window.__hydrogenHide = function (e) {
            e.preventDefault();
            e.stopPropagation();
            e.target.style.setProperty('display', 'none', 'important');
          };
          document.addEventListener('click', window.__hydrogenHide, true);
        })();
        """, completionHandler: nil)
    }
}

/// Android parity: a rough download speed check (fetches 10 MB from Cloudflare).
@MainActor enum SpeedTest {
    static func run() {
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        let alert = UIAlertController(title: "Connection speed", message: "Testing…", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Close", style: .cancel))
        top?.present(alert, animated: true)
        Task { @MainActor in
            guard let url = URL(string: "https://speed.cloudflare.com/__down?bytes=10000000") else { return }
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
            let start = Date()
            if let (data, _) = try? await URLSession.shared.data(for: request) {
                let seconds = max(Date().timeIntervalSince(start), 0.001)
                alert.message = String(format: "About %.1f Mbps download", Double(data.count) * 8 / 1_000_000 / seconds)
            } else {
                alert.message = "Couldn't test the connection."
            }
        }
    }
}
