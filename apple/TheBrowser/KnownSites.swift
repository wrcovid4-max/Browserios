import Foundation

/// Search-to-page: a single well-known site name goes straight to that site instead of a search.
/// Only an exact name from this fixed list is used; anything else is searched as usual. (Same list as Hydrogen on Android.)
enum KnownSites {
    private static let sites: [String: String] = [
        "youtube": "https://www.youtube.com", "gmail": "https://mail.google.com", "google maps": "https://maps.google.com",
        "maps": "https://maps.google.com", "facebook": "https://www.facebook.com", "instagram": "https://www.instagram.com",
        "twitter": "https://x.com", "x": "https://x.com", "whatsapp web": "https://web.whatsapp.com", "linkedin": "https://www.linkedin.com",
        "reddit": "https://www.reddit.com", "amazon": "https://www.amazon.com", "netflix": "https://www.netflix.com",
        "github": "https://github.com", "wikipedia": "https://www.wikipedia.org", "stackoverflow": "https://stackoverflow.com",
        "chatgpt": "https://chatgpt.com", "claude": "https://claude.ai", "gemini": "https://gemini.google.com",
        "spotify": "https://open.spotify.com", "twitch": "https://www.twitch.tv", "pinterest": "https://www.pinterest.com",
        "ebay": "https://www.ebay.com", "daraz": "https://www.daraz.pk", "dawn": "https://www.dawn.com", "hbl": "https://www.hbl.com",
        "apple": "https://www.apple.com", "microsoft": "https://www.microsoft.com", "bbc": "https://www.bbc.com",
        "cnn": "https://www.cnn.com", "yahoo": "https://www.yahoo.com", "bing": "https://www.bing.com", "tiktok": "https://www.tiktok.com",
        "drive": "https://drive.google.com", "google drive": "https://drive.google.com", "google docs": "https://docs.google.com",
        "translate": "https://translate.google.com", "google translate": "https://translate.google.com", "foodpanda": "https://www.foodpanda.pk",
        "kfc": "https://www.kfc.com.pk", "macrumors": "https://www.macrumors.com", "9to5mac": "https://9to5mac.com",
    ]

    static func destination(_ input: String) -> String? {
        let key = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().split(whereSeparator: { $0 == " " }).joined(separator: " ")
        return sites[key]
    }
}
