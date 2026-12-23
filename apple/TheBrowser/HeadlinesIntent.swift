import AppIntents
struct TodaysHeadlinesIntent: AppIntent {
    static var title: LocalizedStringResource = "Read today's headlines"
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text = stories.filter { $0.group == "TOP STORIES" }.prefix(3).map(\.headline).joined(separator: ". ")
        return .result(dialog: "\(text)")
    }
}
