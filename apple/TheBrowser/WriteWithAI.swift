import SwiftUI
import UIKit

/// Android parity: draft text with Gemini, then copy it into the page.
struct WriteWithAIView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var prompt = ""
    @State private var draft = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("What should it say?", text: $prompt, axis: .vertical).lineLimit(3...6)
                Button("Write", systemImage: "sparkles") { write() }.disabled(prompt.isEmpty || busy)
                if busy && draft.isEmpty { ProgressView() }
                if !draft.isEmpty {
                    Text(draft).textSelection(.enabled)
                    Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = draft }
                }
            }
            .navigationTitle("Write with AI")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
            }
        }
    }

    private func write() {
        busy = true
        draft = ""
        let request = ChatMessage(role: "user", text: prompt)
        Task { @MainActor in
            do {
                let stream = GeminiClient().stream(model: GeminiClient.builtInModel,
                                                   system: "Write only the requested text, ready to paste.",
                                                   messages: [request])
                for try await piece in stream { draft += piece }
            } catch {
                draft = error.localizedDescription
            }
            busy = false
        }
    }

    @MainActor static func show() {
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        top?.present(UIHostingController(rootView: WriteWithAIView()), animated: true)
    }
}
