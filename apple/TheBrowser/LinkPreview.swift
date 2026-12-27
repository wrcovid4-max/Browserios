import SwiftUI

struct LinkPreviewItem: Identifiable { let id = UUID(); let url: String }

/// A small window over the current page that shows a link, so you can look without leaving. Nothing here goes into history.
struct LinkPreviewView: View {
    @EnvironmentObject var store: BrowserStore
    @Environment(\.dismiss) private var dismiss
    let item: LinkPreviewItem
    @StateObject private var session: WebSession
    @State private var block: SecurityBlock?

    init(item: LinkPreviewItem, context: SessionContext) {
        self.item = item
        _session = StateObject(wrappedValue: WebSession(context: context))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let b = block {
                    VStack(spacing: 12) {
                        Text("⚠️").font(.largeTitle)
                        Text(b.title).font(.headline)
                        Text(b.explanation).font(.footnote).multilineTextAlignment(.center)
                        Button("Back to safety") { dismiss() }.appButton(prominent: true)
                        if let proceed = b.proceed { Button("Continue (unsafe)", role: .destructive) { block = nil; proceed() } }
                    }.padding()
                } else {
                    ProgressWrapper(session: session, tint: Color.fromSetting(store.state.settings.progressBarColor)) { WebViewHost(session: session) }
                }
            }
            .navigationTitle(AirTrafficControl.host(of: current) ?? current)
            #if canImport(UIKit)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Open as tab") { let url = current; dismiss(); store.navigate(url, inNewTab: true) } }
            }
        }
        .presentationDetents([.fraction(0.72), .large])
        .onAppear {
            session.onSecurityBlock = { b in Task { @MainActor in block = b } }
            session.onOpenInNewTab = { url in Task { @MainActor in session.load(url) } }
            if session.url.isEmpty { session.load(item.url) }
        }
    }

    private var current: String { session.url.isEmpty ? item.url : session.url }
}
