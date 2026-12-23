import SwiftUI
@main struct HydrogenWatch: App { var body: some Scene { WindowGroup { Headlines() } } }
struct Headlines: View {
    var body: some View {
        NavigationStack {
            List { ForEach(stories.map(\.group).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }, id: \.self) { group in Section(group.capitalized) { ForEach(stories.filter { $0.group == group }) { s in
                NavigationLink {
                    ScrollView { VStack(alignment: .leading, spacing: 8) {
                        Text(s.headline).font(.headline)
                        Text(s.summary)
                        Text(s.source).font(.caption2).foregroundStyle(.secondary)
                    } }
                } label: {
                    VStack(alignment: .leading) { Text(s.section).font(.caption2).foregroundStyle(.secondary); Text(s.headline) }
                }
            } } } }
            .navigationTitle("Daily Paper")
        }
    }
}
