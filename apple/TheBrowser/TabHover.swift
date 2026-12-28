import SwiftUI

/// Resting the pointer on a tab shows a small card with a picture of the page (iPad with a trackpad or mouse).
struct TabHover: ViewModifier {
    let id: String
    @EnvironmentObject var store: BrowserStore
    @State private var waiting: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                waiting?.cancel()
                if inside && store.state.settings.tabHoverPreview {
                    waiting = Task { try? await Task.sleep(for: .milliseconds(450)); if !Task.isCancelled { store.showHover(id) } }
                } else if store.hoverTabId == id { store.hoverTabId = nil }
            }
            .onDisappear { waiting?.cancel(); if store.hoverTabId == id { store.hoverTabId = nil } }
    }
}

/// Drawn over the page, not in the tab list, so it can't be clipped and never takes the pointer.
struct TabHoverCard: View {
    @EnvironmentObject var store: BrowserStore
    var body: some View {
        if let id = store.hoverTabId, store.state.settings.tabHoverPreview, let tab = store.state.tabs.first(where: { $0.id == id }), !(tab.isPrivate && store.privateLocked) {
            VStack(alignment: .leading, spacing: 6) {
                if let image = store.thumbs[id] {
                    #if canImport(UIKit)
                    Image(uiImage: image).resizable().scaledToFill().frame(width: 230, height: 144, alignment: .top).clipShape(RoundedRectangle(cornerRadius: 8))
                    #else
                    Image(nsImage: image).resizable().scaledToFill().frame(width: 230, height: 144, alignment: .top).clipShape(RoundedRectangle(cornerRadius: 8))
                    #endif
                } else {
                    Text("No preview yet").font(.caption).foregroundStyle(.secondary).frame(width: 230, height: 144).background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                }
                Text(tab.displayTitle).font(.footnote).lineLimit(2)
                Text(AirTrafficControl.host(of: tab.url) ?? tab.url).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                Text(store.isLoaded(id) ? "Loaded" : "Sleeping: not loaded").font(.caption2).foregroundStyle(.secondary)
            }
            .frame(width: 230)
            .padding(10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .shadow(radius: 8)
            .padding(8)
            .allowsHitTesting(false)
        }
    }
}
