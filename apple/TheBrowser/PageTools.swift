import SwiftUI
import UIKit
import WebKit

/// Android parity: find in page, desktop site and page screenshot.
struct PageToolsButtons: View {
    let session: WebSession?
    var body: some View {
        Button("Find in page", systemImage: "text.magnifyingglass") { session?.findInPage() }
        Button("Desktop / mobile site", systemImage: "desktopcomputer") { session?.toggleDesktopSite() }
        Button("Screenshot to Photos", systemImage: "camera.viewfinder") { session?.saveScreenshot() }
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

    @MainActor func saveScreenshot() {
        webView.takeSnapshot(with: nil) { image, _ in
            if let image { UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil) }
        }
    }
}
