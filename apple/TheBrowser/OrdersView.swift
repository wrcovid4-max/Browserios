import SwiftUI
import UIKit

/// Android parity: saved orders, and product pages watched for price and stock.
struct SavedPage: Codable, Identifiable {
    var id = UUID()
    var title: String
    var url: String
    var price: String
    var isOrder: Bool

    static func load() -> [SavedPage] {
        guard let data = UserDefaults.standard.data(forKey: "savedPages") else { return [] }
        return (try? JSONDecoder().decode([SavedPage].self, from: data)) ?? []
    }

    static func save(_ pages: [SavedPage]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(pages), forKey: "savedPages")
    }

    /// Reads the price a shop publishes in its page data, if it does.
    static func price(in html: String) -> String? {
        let patterns = ["\"price\"\\s*:\\s*\"?[0-9][0-9.,]*", "product:price:amount\"\\s+content=\"[0-9][0-9.,]*"]
        for pattern in patterns {
            if let range = html.range(of: pattern, options: .regularExpression) {
                let digits = String(html[range].reversed().prefix { $0.isNumber || $0 == "." || $0 == "," }.reversed())
                return digits.trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
            }
        }
        return nil
    }
}

struct OrdersView: View {
    let open: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pages = SavedPage.load()
    @State private var name = ""
    @State private var link = ""
    @State private var checking = false

    var body: some View {
        NavigationStack {
            List {
                Section("Orders") {
                    ForEach(pages.filter { $0.isOrder }) { row($0) }
                    TextField("Order name", text: $name)
                    TextField("Tracking link", text: $link).textInputAutocapitalization(.never).keyboardType(.URL)
                    Button("Add order", systemImage: "plus") {
                        pages.append(SavedPage(title: name, url: link, price: "", isOrder: true))
                        name = ""
                        link = ""
                        SavedPage.save(pages)
                    }
                    .disabled(name.isEmpty || link.isEmpty)
                }
                Section("Price and stock watch") {
                    ForEach(pages.filter { !$0.isOrder }) { row($0) }
                    Button("Check prices now", systemImage: "arrow.clockwise") { check() }.disabled(checking)
                }
            }
            .navigationTitle("Track your order")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } }
            }
        }
    }

    private func row(_ page: SavedPage) -> some View {
        Button {
            open(page.url)
            dismiss()
        } label: {
            VStack(alignment: .leading) {
                Text(page.title).lineLimit(2)
                if !page.price.isEmpty { Text(page.price).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .swipeActions {
            Button("Delete", role: .destructive) {
                pages.removeAll { $0.id == page.id }
                SavedPage.save(pages)
            }
        }
    }

    private func check() {
        checking = true
        Task { @MainActor in
            for page in pages where !page.isOrder {
                guard let url = URL(string: page.url), let (data, _) = try? await URLSession.shared.data(from: url),
                      let html = String(data: data, encoding: .utf8) else { continue }
                var result = SavedPage.price(in: html) ?? "Price not found"
                if html.contains("OutOfStock") { result += " · may be out of stock" }
                if let index = pages.firstIndex(where: { $0.id == page.id }) {
                    let old = pages[index].price.components(separatedBy: " ·").first ?? ""
                    if !old.isEmpty && !result.hasPrefix(old) { result += " · was " + old }
                    pages[index].price = result
                }
            }
            SavedPage.save(pages)
            checking = false
        }
    }

    @MainActor static func show(open: @escaping (String) -> Void) {
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        top?.present(UIHostingController(rootView: OrdersView(open: open)), animated: true)
    }
}

extension WebSession {
    @MainActor func watchPrice() {
        guard let url = webView.url?.absoluteString else { return }
        let title = webView.title ?? url
        Task { @MainActor in
            let price = await evaluateString("""
            (function(){var m=document.querySelector('meta[property="product:price:amount"],meta[itemprop="price"],[itemprop="price"]');
            return m?(m.getAttribute('content')||m.textContent||'').trim():''})()
            """)
            var pages = SavedPage.load()
            pages.removeAll { !$0.isOrder && $0.url == url }
            pages.append(SavedPage(title: title, url: url, price: price, isOrder: false))
            SavedPage.save(pages)
        }
    }
}
