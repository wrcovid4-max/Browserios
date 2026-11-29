import SwiftUI

@main
struct HydrogenApp: App {
    @StateObject private var browser = BrowserStore()
    var body: some Scene {
        WindowGroup {
            BrowserRootView()
                .environmentObject(browser)
                .preferredColorScheme(browser.themeMode == "system" ? nil : browser.themeMode == "dark" ? .dark : .light)
        }
    }
}
