import SwiftUI
import WebKit

struct HydrogenWebView: UIViewRepresentable {
    @ObservedObject var browser: BrowserStore
    var tab: BrowserTab
    func makeUIView(context: Context) -> WKWebView { browser.webView(for: tab) }
    func updateUIView(_ webView: WKWebView, context: Context) {
        if let target = URL(string: tab.url), !tab.url.isEmpty, webView.url?.absoluteString != target.absoluteString {
            webView.load(URLRequest(url: target))
        }
    }
}
