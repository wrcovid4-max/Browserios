import AppIntents
import SwiftUI

// MARK: - App Intents: Siri, Shortcuts, Spotlight and Action button integration.
// Plain (non-schema) intents on purpose: Apple's browser assistant schemas enforce exact property sets at compile time
// and Xcode will tell you which to add if you want to adopt them (AssistantSchemas.BrowserIntent).

struct SpaceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Space"
    static var defaultQuery = SpaceQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct SpaceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [SpaceEntity] {
        await MainActor.run { BrowserStore.shared.state.spaces.filter { identifiers.contains($0.id) }.map { SpaceEntity(id: $0.id, name: "\($0.emoji) \($0.name)") } }
    }
    func suggestedEntities() async throws -> [SpaceEntity] {
        await MainActor.run { BrowserStore.shared.state.spaces.map { SpaceEntity(id: $0.id, name: "\($0.emoji) \($0.name)") } }
    }
}

struct BookmarkEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Bookmark"
    static var defaultQuery = BookmarkQuery()
    var id: String
    var title: String
    var url: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)", subtitle: "\(url)") }
}

struct BookmarkQuery: EntityStringQuery {
    private func all() async -> [BookmarkEntity] {
        await MainActor.run { let s = BrowserStore.shared; return s.state.bookmarks.filter { $0.profileId == s.activeSpace.profileId }.map { BookmarkEntity(id: $0.id, title: $0.title.isEmpty ? $0.url : $0.title, url: $0.url) } }
    }
    func entities(for identifiers: [String]) async throws -> [BookmarkEntity] { await all().filter { identifiers.contains($0.id) } }
    func entities(matching string: String) async throws -> [BookmarkEntity] { await all().filter { $0.title.localizedCaseInsensitiveContains(string) || $0.url.localizedCaseInsensitiveContains(string) } }
    func suggestedEntities() async throws -> [BookmarkEntity] { Array(await all().prefix(10)) }
}

struct NewTabIntent: AppIntent {
    static var title: LocalizedStringResource = "New Tab"
    static var description = IntentDescription("Open a new tab in Hydrogen.")
    static var openAppWhenRun = true
    @Parameter(title: "Private", default: false) var isPrivate: Bool
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.newTab(isPrivate: isPrivate) }; return .result() }
}

struct SearchIntent: AppIntent {
    static var title: LocalizedStringResource = "Search the Web"
    static var description = IntentDescription("Search with your chosen search engine in a new tab.")
    static var openAppWhenRun = true
    @Parameter(title: "Search for") var query: String
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.navigate(query, inNewTab: true) }; return .result() }
}

struct OpenInHydrogenIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Link in Hydrogen"
    static var openAppWhenRun = true
    @Parameter(title: "Link") var url: URL
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.openLink(url.absoluteString) }; return .result() } // Air Traffic Control rules apply
}

struct SwitchSpaceIntent: AppIntent {
    static var title: LocalizedStringResource = "Switch Space"
    static var openAppWhenRun = true
    @Parameter(title: "Space") var space: SpaceEntity
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.switchSpace(space.id) }; return .result() }
}

struct OpenBookmarkIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Bookmark"
    static var openAppWhenRun = true
    @Parameter(title: "Bookmark") var bookmark: BookmarkEntity
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.navigate(bookmark.url, inNewTab: true) }; return .result() }
}

struct AskGeminiIntent: AppIntent {
    static var title: LocalizedStringResource = "Ask Hydrogen"
    static var description = IntentDescription("Ask Gemini a question. No page content is attached.")
    static var openAppWhenRun = true
    @Parameter(title: "Question") var question: String
    func perform() async throws -> some IntentResult {
        await MainActor.run { let s = BrowserStore.shared; s.geminiOpen = true; s.requestSend(prompt: question, page: false, selection: false) }
        return .result()
    }
}

struct LockPrivateTabsIntent: AppIntent {
    static var title: LocalizedStringResource = "Lock Private Tabs"
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.lockPrivate() }; return .result() }
}

struct ClearPrivateSessionsIntent: AppIntent {
    static var title: LocalizedStringResource = "Clear Private Sessions"
    func perform() async throws -> some IntentResult { await MainActor.run { BrowserStore.shared.clearAllPrivate() }; return .result() }
}

struct HydrogenShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewTabIntent(), phrases: ["New tab in \(.applicationName)", "Open \(.applicationName)"], shortTitle: "New Tab", systemImageName: "plus.square")
        AppShortcut(intent: SearchIntent(), phrases: ["Search with \(.applicationName)", "Search the web in \(.applicationName)"], shortTitle: "Search", systemImageName: "magnifyingglass")
        AppShortcut(intent: SwitchSpaceIntent(), phrases: ["Switch Space in \(.applicationName)"], shortTitle: "Switch Space", systemImageName: "square.grid.2x2")
        AppShortcut(intent: AskGeminiIntent(), phrases: ["Ask Hydrogen in \(.applicationName)"], shortTitle: "Ask Hydrogen", systemImageName: "sparkles")
        AppShortcut(intent: LockPrivateTabsIntent(), phrases: ["Lock private tabs in \(.applicationName)"], shortTitle: "Lock Private Tabs", systemImageName: "lock")
        AppShortcut(intent: TodaysHeadlinesIntent(), phrases: ["Today's headlines in \(.applicationName)", "Read the news in \(.applicationName)"], shortTitle: "Headlines", systemImageName: "newspaper")
    }
}