import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 1 January 2027. Some items are year-end reviews."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Pakistan welcomes 2027 with music and fireworks",
        summary: "Crowds gathered at Port Grand in Karachi and Liberty Roundabout in Lahore.", source: "Arab News PK", url: "https://www.arabnews.pk/pakistan/pakistanis-welcome-2027-with-music-and-fireworks-across-karachi-lahore-3011637"),
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Two killed, 24 injured by aerial firing in Karachi",
        summary: "Police reported the casualties from New Year’s Eve celebrations.", source: "Dawn", url: "https://www.dawn.com/news/2055201/2-killed-24-injured-by-aerial-firing-during-new-years-eve-in-karachi"),
    Story(group: "TOP STORIES", section: "IRAN", headline: "Trump says no imminent action against Iran",
        summary: "Renewed strikes have been discussed. Iran plans to host six foreign ministers on regional security.", source: "Crisp", url: "https://crispng.com/global-morning-wrap-january-1-2027/"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "New Year truce largely holds amid accusations",
        summary: "Both sides say the other broke the 48-hour ceasefire.", source: "West Hawaii Today", url: "https://www.westhawaiitoday.com/2027/01/01/hawaii-news/world-welcomes-2027-with-fireworks-and-hopes-for-peace/"),
    Story(group: "TOP STORIES", section: "CUBA", headline: "Report: CIA found Cuban drones cannot reach the US",
        summary: "The assessment, reported by CNN, undercuts the case for the strikes.", source: "Plain News", url: "https://plain.news/"),
    Story(group: "TOP STORIES", section: "ECONOMY", headline: "Gold steady at Rs378,536 a tola",
        summary: "Silver rose by Rs84 to Rs4,688.", source: "Daily Pakistan", url: "https://en.dailypakistan.com.pk/01-Jan-2027/pakistan-gold-and-silver-rates-today-1-january-2027"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "26 ways Apple broke with the past in 2026",
        summary: "Among them: Google’s AI now underpins the new Siri.", source: "MacRumors", url: "https://macrumors.com/2026/12/31/26-ways-apple-broke-with-the-past-in-2026"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Rumoured for 2027: AI glasses and a home robot",
        summary: "Apple has not announced these products.", source: "Headlines Briefing", url: "https://headlinesbriefing.substack.com/p/technology-thursday-december-31-2026"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "2026 was the year AI agents went mainstream",
        summary: "Agents spread quickly, along with worries about the access they need.", source: "NPR", url: "https://www.npr.org/2026/12/31/nx-s1-6085750/2026-year-in-ai"),
    Story(group: "TECHNOLOGY", section: "PRIVACY", headline: "Claim: ChatGPT’s Mac app sent uncommitted code",
        summary: "Security firm Mooth says it happened even with training and analytics off.", source: "Techmeme", url: "https://www.techmeme.com/river"),
    Story(group: "SCIENCE", section: "RESEARCH", headline: "Pakistan reports advances in space and AI",
        summary: "A year-end account of scientific work in 2026.", source: "Shafaqna", url: "https://pakistan.shafaqna.com/EN/346075"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "Five sightings that gave researchers hope",
        summary: "Mongabay looks back at welcome wildlife finds of 2026.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2027/01/snapshots-of-hope-5-wildlife-sightings-that-researchers-celebrated-in-2026/"),
    Story(group: "NATURE", section: "WEATHER", headline: "Storms postpone California’s Rose Parade",
        summary: "Officials urged Los Angeles residents to stay home.", source: "West Hawaii Today", url: "https://www.westhawaiitoday.com/2027/01/01/hawaii-news/world-welcomes-2027-with-fireworks-and-hopes-for-peace/"),
    Story(group: "SPORT", section: "CRICKET", headline: "Pakistan among eight teams in LA28 qualifier",
        summary: "The Olympic cricket qualifier is due in 2028.", source: "Arab News PK", url: "https://www.arabnews.pk/pakistan/pakistanis-welcome-2027-with-music-and-fireworks-across-karachi-lahore-3011637"),
    Story(group: "SPORT", section: "FOOTBALL", headline: "Chelsea beat Ipswich 4-0",
        summary: "Moisés Caicedo scored twice.", source: "Headlines Briefing", url: "https://headlinesbriefing.substack.com/p/sports-thursday-december-31-2026"),
    Story(group: "SPORT", section: "NCAAF", headline: "Utah reach the playoff semi-finals",
        summary: "They beat Miami behind three second-half touchdowns from Devon Dampier.", source: "Headlines Briefing", url: "https://headlinesbriefing.substack.com/p/sports-thursday-december-31-2026"),
]
