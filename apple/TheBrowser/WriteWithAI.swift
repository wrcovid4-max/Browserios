import SwiftUI
import UIKit
import WebKit

/// Android parity: draft text with Gemini, then copy it into the page.
struct WriteWithAIView: View {
    var pageText: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var prompt = ""
    @State private var draft = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                if pageText == nil {
                    TextField("What should it say?", text: $prompt, axis: .vertical).lineLimit(3...6)
                    Button("Write", systemImage: "sparkles") { write() }.disabled(prompt.isEmpty || busy)
                }
                if busy && draft.isEmpty { ProgressView() }
                if !draft.isEmpty {
                    Text(draft).textSelection(.enabled)
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = draft }
                }
            }
            .navigationTitle(pageText == nil ? "Write with AI" : "Page summary")
            .task { if pageText != nil && draft.isEmpty { write() } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
            }
        }
    }

    private func write() {
        busy = true
        draft = ""
        let request = ChatMessage(role: "user", text: pageText.map { GeminiClient.summarise + "\n\n" + $0 } ?? prompt)
        Task { @MainActor in
            do {
                let stream = GeminiClient().stream(model: GeminiClient.builtInModel,
                                                   system: pageText == nil ? "Write only the requested text, ready to paste." : GeminiClient.systemPrompt,
                                                   messages: [request])
                for try await piece in stream { draft += piece }
            } catch {
                draft = error.localizedDescription
            }
            busy = false
        }
    }

    @MainActor static func show(pageText: String? = nil) {
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        top?.present(UIHostingController(rootView: WriteWithAIView(pageText: pageText)), animated: true)
    }
}

/// Android parity: two-finger double-tap on a page to summarise it. Private tabs are never sent.
@MainActor final class SummaryTap: NSObject {
    static let shared = SummaryTap()

    func install(on webView: WKWebView) {
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.numberOfTouchesRequired = 2
        tap.numberOfTapsRequired = 2
        webView.addGestureRecognizer(tap)
    }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        guard let webView = gesture.view as? WKWebView, webView.configuration.websiteDataStore.isPersistent else { return }
        webView.evaluateJavaScript("document.body.innerText") { result, _ in
            let text = String((result as? String ?? "").prefix(12000))
            if !text.isEmpty { WriteWithAIView.show(pageText: text) }
        }
    }
}
