import Foundation

/// Every setting you can look for, with words people might type. Picking a result opens the page it is on.
enum SettingsIndex {
    struct Entry { let title: String; let keywords: String; let section: String }

    static let all: [Entry] = [
        ("App Icon", "launcher icon logo preview gallery", "appearance"),
        ("Font", "typeface text style serif rounded monospace", "appearance"),
        ("Accent colour", "color highlight", "appearance"),
        ("Background", "wallpaper picture gradient colour", "appearance"),
        ("Tint with my Space's colour", "space colour", "appearance"),
        ("Translucent sidebar", "background show through side panel", "appearance"),
        ("Customise Home menu", "three dot menu reorder add remove", "layout"),
        ("Search bar position", "address bar top bottom move thumb", "layout"),
        ("Search bar style", "address bar compact slim page colour", "layout"),
        ("Toolbar buttons", "customise reorder hide compact bar home back forward tabs bookmark share", "layout"),
        ("Hide bars while scrolling", "full screen immersive toolbar status bar", "layout"),
        ("Show recent pages on Home", "recents history home page", "layout"),
        ("Preview links in a small window", "link preview long press hold", "browsing"),
        ("Expand long links automatically", "address bar url long paste edit", "layout"),
        ("Network speed in the toolbar", "wifi wi-fi internet mbps", "layout"),
        ("Show fun facts while loading", "did you know loading screen", "layout"),
        ("Loading indicator", "wavy bar circle fill logo liquid", "layout"),
        ("Loading bar colour", "progress bar color", "layout"),
        ("Website font and size", "font family text size websites", "website"),
        ("Dark mode for websites", "dark webpages night", "website"),
        ("Default page zoom", "text size bigger smaller", "website"),
        ("Site settings", "per site blocking appearance trackers ads", "site"),
        ("Search engine", "google duckduckgo bing default", "browsing"),
        ("Search suggestions", "autocomplete", "browsing"),
        ("Open well-known sites directly", "youtube gmail type site name", "browsing"),
        ("Block Google AI Overviews", "ai overview google summary", "browsing"),
        ("Site search shortcuts", "yt keyword custom search double space", "browsing"),
        ("Open links from other apps in a small window", "little window external", "browsing"),
        ("Open articles in Reader view", "auto reader article clean automatic", "browsing"),
        ("Reader font, justified text and theme", "reader mono serif justify night sepia", "browsing"),
        ("Mini Player", "video audio controls popup turn off", "browsing"),
        ("Playback speed", "video audio media", "browsing"),
        ("Tab switcher view", "grid list tabs sort", "features"),
        ("Preview a tab on hover", "thumbnail pointer trackpad mouse", "features"),
        ("Google Docs focus mode", "docs writing toolbar full screen", "browsing"),
        ("Telemetry", "crash usage performance privacy data", "privacy"),
        ("Bookmark folders and sharing", "shared folder send add", "bookmarks"),
        ("Daily Hydrogen story order", "topics reorder company link reading habits", "dailynews"),
        ("Spaces", "workspaces home work", "spaces"),
        ("Profiles", "accounts cookies separate logins", "profiles"),
        ("Air Traffic Control", "rules open links route", "routing"),
        ("Protection level", "standard aggressive custom shield trackers", "security"),
        ("Secure connections (HTTPS)", "https upgrade", "security"),
        ("Do not sell or share my data", "global privacy control gpc opt out", "security"),
        ("Hide my network address (WebRTC)", "webrtc ip leak", "security"),
        ("Security Check", "audit review", "security"),
        ("Lock private tabs", "face id touch id passcode incognito", "privacy"),
        ("Always Private Mode", "private incognito every tab", "privacy"),
        ("Disable History or Bookmarks", "do not record save", "privacy"),
        ("Private Spaces", "dedicated private space", "privacy"),
        ("Keep adult websites out of history", "nsfw", "privacy"),
        ("Secure DNS", "private dns doh", "privacy"),
        ("Permissions", "camera microphone location expiry", "permissions"),
        ("Passwords", "saved logins vault", "passwords"),
        ("Bookmarks", "saved pages collections", "bookmarks"),
        ("History", "visited pages clear", "history"),
        ("Downloads", "files open pdf", "downloads"),
        ("Research notes", "clips board", "notes"),
        ("Reading list", "saved articles offline", "reading"),
        ("Import from another browser", "switch migrate chrome safari arc dia firefox edge brave", "import"),
        ("Hydrogen Weekly and Annual", "recap statistics wrapped", "recap"),
        ("Achievements and recap notifications", "badges notify", "recap"),
        ("AI and translation", "gemini assistant chat translate language", "gemini"),
        ("Sync", "backup export import devices android shared file", "sync"),
        ("Daily Hydrogen reading style", "font size background colour paper news same font", "dailynews"),
        ("Daily Hydrogen pop-up and newspaper", "daily business news turn off", "dailynews"),
        ("Custom currency", "exchange rate currency code", "dailynews"),
        ("About", "version licences", "about"),
    ].map { Entry(title: $0.0, keywords: $0.1, section: $0.2) }

    @MainActor static func path(_ id: String) -> String {
        for group in SettingsView.groups { if let s = group.sections.first(where: { $0.id == id }) { return "\(group.name) › \(s.title)" } }
        return ""
    }

    /// Every word typed has to appear somewhere in the title, keywords or page name.
    @MainActor static func search(_ query: String) -> [Entry] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        return all.filter { e in
            let hay = "\(e.title) \(e.keywords) \(path(e.section))".lowercased()
            return words.allSatisfy { hay.contains($0) }
        }
    }
}
