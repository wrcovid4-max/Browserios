import SwiftUI

struct GeminiPanel: View {
    @EnvironmentObject var store: BrowserStore
    @State private var input = ""
    @State private var includePage = false
    @State private var includeSelection = false

    var body: some View {
        let privateTab = store.activeTab?.isPrivate == true
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("✦ Gemini").font(.headline).foregroundColor(.accentColor)
                Spacer()
                Button { store.newConversation() } label: { Image(systemName: "plus") }
                Button { store.messages = []; store.geminiError = nil } label: { Image(systemName: "trash") }.disabled(store.messages.isEmpty)
                Button { store.geminiOpen = false } label: { Image(systemName: "xmark") }
            }
            Text(store.state.settings.preferOnDeviceAI && OnDeviceAI.isAvailable ? "On-device model (nothing leaves this device)" : "Model: \(store.state.settings.geminiModel)").font(.caption2).foregroundColor(.secondary)
            if privateTab { Text("Private tab: page content is never sent to Gemini.").font(.caption2).foregroundColor(.orange) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    chipButton("Summarise page") { go(GeminiClient.summarise, page: true, sel: false) }
                    chipButton("Explain selection") { go(GeminiClient.explain, page: false, sel: true) }
                    chipButton("Translate page") { go(GeminiClient.translate(to: store.state.settings.translateTarget), page: true, sel: false) }
                    chipButton("Translate selection") { go(GeminiClient.translate(to: store.state.settings.translateTarget), page: false, sel: true) }
                }
            }.disabled(privateTab)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if store.messages.isEmpty && !store.generating {
                            Text("Ask about the current page, summarise it, explain selected text or translate. Page text is only sent after you confirm, and follow-ups don't re-send it.").font(.footnote).foregroundColor(.secondary)
                        }
                        ForEach(store.messages) { bubble($0) }
                        if store.generating { if store.streaming.isEmpty { HStack { ProgressView(); Text("Thinking…") } } else { bubble(ChatMessage(role: "model", text: store.streaming)) } }
                        if let e = store.geminiError { Text(e).font(.footnote).padding(8).background(RoundedRectangle(cornerRadius: 10).fill(Color.red.opacity(0.18))) }
                        Color.clear.frame(height: 1).id("end")
                    }
                }
                .onChange(of: store.streaming) { _, _ in proxy.scrollTo("end") }
                .onChange(of: store.messages.count) { _, _ in proxy.scrollTo("end") }
            }
            HStack {
                Toggle("Include page", isOn: $includePage).toggleStyle(.button).disabled(privateTab)
                Toggle("Include selection", isOn: $includeSelection).toggleStyle(.button).disabled(privateTab)
            }.font(.caption)
            HStack {
                TextField("Ask Gemini…", text: $input, axis: .vertical).lineLimit(1...4).textFieldStyle(.roundedBorder)
                if store.generating { Button { store.stopGeneration() } label: { Image(systemName: "stop.circle.fill") } }
                else { Button { go(input, page: includePage, sel: includeSelection); input = ""; includePage = false; includeSelection = false } label: { Image(systemName: "paperplane.fill") }.disabled(input.trimmingCharacters(in: .whitespaces).isEmpty) }
            }.padding(8).glassRounded(18)
        }.padding(10)
    }

    private func go(_ prompt: String, page: Bool, sel: Bool) { store.requestSend(prompt: prompt, page: page, selection: sel) }

    private func chipButton(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(t, action: a).font(.caption).padding(.horizontal, 10).padding(.vertical, 6).glassCapsule().buttonStyle(.plain)
    }

    private func bubble(_ m: ChatMessage) -> some View {
        VStack(alignment: m.role == "user" ? .trailing : .leading, spacing: 2) {
            VStack(alignment: .leading, spacing: 2) {
                if let a = m.attachmentLabel { Text("📎 \(a)").font(.caption2).foregroundColor(.secondary) }
                Text(m.text).textSelection(.enabled)
            }
            .padding(10).background(RoundedRectangle(cornerRadius: 14).fill(m.role == "user" ? Color.accentColor.opacity(0.15) : Color.gray.opacity(0.15)))
            if m.role == "model" {
                Button("Copy") {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = m.text
                    #else
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(m.text, forType: .string)
                    #endif
                }.font(.caption)
            }
        }.frame(maxWidth: .infinity, alignment: m.role == "user" ? .trailing : .leading)
    }
}