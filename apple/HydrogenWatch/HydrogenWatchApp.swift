import SwiftUI
@main struct HydrogenWatch: App { var body: some Scene { WindowGroup { Headlines() } } }
struct Headlines: View {
    var body: some View {
        NavigationStack {
            List(stories) { s in
                NavigationLink {
                    ScrollView { VStack(alignment: .leading, spacing: 8) {
                        Text(s.headline).font(.headline)
                        Text(s.summary)
                        Text(s.source).font(.caption2).foregroundStyle(.secondary)
                    } }
                } label: {
                    VStack(alignment: .leading) { Text(s.section).font(.caption2).foregroundStyle(.secondary); Text(s.headline) }
                }
            }
            .navigationTitle("Daily Paper")
        }
    }
}
