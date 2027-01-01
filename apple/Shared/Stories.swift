import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 2 January 2027. Some items are year-end reviews."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Soldiers martyred in Noshki and KP; 45 terrorists killed",
        summary: "ISPR reports 18 soldiers martyred in the Noshki attack and five in KP operations.", source: "Dawn", url: "https://www.dawn.com/news/2055122/navigating-2027"),
    Story(group: "TOP STORIES", section: "ECONOMY", headline: "Saudi cabinet clears Pakistan–GCC trade pact for signing",
        summary: "The prime minister thanked Crown Prince Mohammed bin Salman.", source: "Dawn", url: "https://www.dawn.com/news/2055122/navigating-2027"),
    Story(group: "TOP STORIES", section: "IRAN", headline: "Qatar leads push to head off conflict with Iran",
        summary: "It comes as Washington weighs renewed strikes and Tehran warns of retaliation.", source: "Al Jazeera", url: "https://www.modernghana.com/videonews/aljazeera/1/780789"),
    Story(group: "TOP STORIES", section: "GAZA", headline: "New Year attacks kill seven relatives of a reporter",
        summary: "The relatives belonged to the family of an Al Jazeera reporter.", source: "Al Jazeera", url: "https://www.modernghana.com/videonews/aljazeera/1/780789"),
    Story(group: "TOP STORIES", section: "CUBA", headline: "Cuba starts 2027 on edge after US strike",
        summary: "Residents fear another attack on Havana.", source: "Al Jazeera", url: "https://www.modernghana.com/videonews/aljazeera/1/780741"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Attack code is public for a flaw fixed in iOS 27.3",
        summary: "Working exploit kits followed within hours. Update your iPhone.", source: "9to5Mac", url: "https://9to5mac.com/2027/01/01/security-bite-apple-threat-landscape-review-december"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Apple breaks a 19-year iPhone tradition",
        summary: "No new standard iPhone arrived in 2026. The iPhone 17 is still the latest.", source: "MacRumors", url: "https://www.macrumors.com/2027/01/01/apple-just-broke-a-tradition-of-19-years/"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Apple’s first 2027 products: what is expected",
        summary: "Reports point to iPhone 18 and 18e, a new iPad and updated MacBooks. Unannounced.", source: "MacRumors", url: "https://www.macrumors.com/2027/01/01/apple-first-2027-products/"),
    Story(group: "TECHNOLOGY", section: "APPLE TV", headline: "Neuromancer leads Apple TV’s January",
        summary: "It is one of three big series premieres.", source: "9to5Mac", url: "https://9to5mac.com/2027/01/01/heres-everything-new-apple-tv-has-coming-in-january-2/"),
    Story(group: "SCIENCE", section: "PHYSICS", headline: "CERN may have glimpsed the structure of empty space",
        summary: "LHC data show a surplus that may match an effect predicted nearly 50 years ago.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
    Story(group: "SCIENCE", section: "HEALTH", headline: "Three midlife risks tied to earlier dementia",
        summary: "People free of high blood pressure, diabetes and smoking had nearly 13 more dementia-free years.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
    Story(group: "SCIENCE", section: "CLIMATE", headline: "Warming could make coffee less flavourful",
        summary: "Some Ethiopian varieties appear surprisingly resilient.", source: "ScienceDaily", url: "https://sciencedaily.com/releases/2026/12/261215075917.htm"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "First palm cockatoo chick fledges from a man-made hollow",
        summary: "The artificial nest is part of a habitat project in Australia.", source: "Mongabay", url: "https://news.mongabay.com/2027/01/mongabays-most-read-australia-stories-of-2026/"),
    Story(group: "NATURE", section: "PLANTS", headline: "Half of assessed Central Asian wild tulips are threatened",
        summary: "27 of 53 species face extinction risk.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2027/01/from-tulips-to-giant-water-lilies-four-stories-of-threatened-plants-from-2026"),
    Story(group: "SPORT", section: "NBA", headline: "Lakers edge Pelicans 116-111",
        summary: "Los Angeles closed the year with a win in New Orleans.", source: "ESPN", url: "https://www.espn.co.uk/nba/schedule"),
    Story(group: "SPORT", section: "NBA", headline: "Thunder hold off Heat 114-109",
        summary: "Oklahoma City won at home.", source: "ESPN", url: "https://www.espn.co.uk/nba/schedule"),
    Story(group: "SPORT", section: "NCAAF", headline: "Ole Miss beat USC 35-24",
        summary: "The Rebels took the Las Vegas Bowl.", source: "ESPN", url: "https://www.espn.com/college-football/scoreboard"),
    Story(group: "SPORT", section: "NCAAF", headline: "UCLA shut out SMU 30-0",
        summary: "The Bruins won the Sun Bowl.", source: "ESPN", url: "https://www.espn.com/college-football/scoreboard"),
]
