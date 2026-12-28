import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 28 December 2026. Some science and nature items are from the past few days."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "CUBA", headline: "Cuba cuts ties with the US after strikes on Havana port",
        summary: "Washington says it destroyed a military site and shipyard. Cuba calls the attack unjustified and vows to respond.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/2026/12/28/cuba-warns-it-will-respond-forcefully-to-any-further-us-attacks"),
    Story(group: "TOP STORIES", section: "SERBIA", headline: "Student-backed candidate wins Serbia’s presidency",
        summary: "Preliminary results give Radomir Saičić nearly 85% of the vote, on a turnout of about a third.", source: "Euronews", url: "https://www.euronews.com/2026/12/28/student-movement-backed-radomir-saicic-wins-serbian-presidency-vows-to-be-president-for-al"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russian missiles target Kyiv after Christmas truce ends",
        summary: "The strikes followed the end of the holiday pause.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/28/latest-news-bulletin-december-28th-2026-morning"),
    Story(group: "TOP STORIES", section: "RUSSIA", headline: "Lavrov rules out a permanent ceasefire",
        summary: "Russia’s foreign minister says Kyiv would use it to regroup.", source: "Reuters via Yahoo", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-28th-060033546.html"),
    Story(group: "TOP STORIES", section: "BANGLADESH", headline: "Sheikh Hasina turned back at the Bangladesh border",
        summary: "The ousted leader, under a death sentence, says she still wants to return.", source: "The Tribune", url: "https://www.tribuneindia.com/news/world/sheikh-hasina-sent-back-from-bangladesh-immigration-check-post-dhaka-threatens-to-execute-death-warrant-if-she-attempts-crossover"),
    Story(group: "TOP STORIES", section: "ENERGY", headline: "Oil eases on hopes of US-Iran talks",
        summary: "Those hopes were weighed against renewed tanker attacks.", source: "Reuters via Yahoo", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-28th-060033081.html"),
    Story(group: "TECHNOLOGY", section: "CHIPS", headline: "Trump will let China AI chip bill become law unsigned",
        summary: "The bill puts tight limits on exports of advanced AI chips.", source: "Yahoo News", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-28th-060033081.html"),
    Story(group: "TECHNOLOGY", section: "CHIPS", headline: "Singapore charges firm in Nvidia chip diversion case",
        summary: "Prosecutors filed financial crime charges against Megaspeed International.", source: "Yahoo News", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-28th-060033081.html"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "Four US states seek a pause on new AI models",
        summary: "The states have sued AI developers.", source: "NEWS.am Tech", url: "https://tech.news.am/en/news/8431"),
    Story(group: "TECHNOLOGY", section: "INDIA", headline: "Indian firms unveil ten home-designed chips",
        summary: "They cover uses including edge AI, radar and electric vehicle batteries.", source: "Dataquest", url: "https://www.dqindia.com/pages/httpswwwdqindiacomnewslettersdq-signalissue-02-12954146"),
    Story(group: "SCIENCE", section: "SPACE", headline: "Webb telescope confirms the most distant quasar yet",
        summary: "It shone just 630 million years after the Big Bang.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261214215237.htm"),
    Story(group: "SCIENCE", section: "SPACE STATION", headline: "Astronauts plan a second spacewalk for cooling pump",
        summary: "The work continues the replacement of a failed pump.", source: "Phys.org", url: "https://phys.org/space-news/"),
    Story(group: "SCIENCE", section: "BIOLOGY", headline: "The womb may not be completely dark",
        summary: "Computer simulations suggest some light can reach it.", source: "Phys.org", url: "https://phys.org/"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "Dung beetles help chimpanzees regrow rainforest",
        summary: "In Ivory Coast’s Taï National Park, seeds the beetles bury shallowly are far more likely to sprout.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2026/12/giant-dung-beetles-help-chimpanzees-regenerate-rainforests/"),
    Story(group: "NATURE", section: "ARCTIC", headline: "Arctic sea ice hides a busy world of tiny animals",
        summary: "They survive months of darkness and near-starvation.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
    Story(group: "NATURE", section: "CONSERVATION", headline: "Columbia River wetlands keep a wildlife corridor alive",
        summary: "Climate change is adding pressure as some wetlands dry out.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/columbia-river-headwaters-offer-connected-lands-for-wildlife-even-as-climate-warms/"),
    Story(group: "SPORT", section: "FOOTBALL", headline: "Crystal Palace hold leaders Arsenal to a 1-1 draw",
        summary: "Disasi’s late header cancels out Havertz’s goal and leaves Arsenal four points ahead of Manchester City.", source: "ESPN", url: "https://www.espn.com.au/football/report/_/gameId/401878735"),
    Story(group: "SPORT", section: "CRICKET", headline: "New Zealand push for a first-innings lead at the MCG",
        summary: "Australia went into day three of the Boxing Day Test needing early wickets.", source: "ABC News", url: "https://www.abc.net.au/news/2026-12-28/australia-vs-new-zealand-boxing-day-test-live-updates-day-three/107534726"),
    Story(group: "SPORT", section: "NFL", headline: "Jaguars clinch the AFC South",
        summary: "Trevor Lawrence threw two touchdowns on his return as Jacksonville beat Dallas 30-24.", source: "KORN News Radio", url: "https://kornradio.com/sports/monday-sports-december-28-2026/"),
    Story(group: "SPORT", section: "NBA", headline: "Warriors edge the Timberwolves by one point",
        summary: "Golden State won 105-104, but Stephen Curry hurt his right knee and needs a scan.", source: "KORN News Radio", url: "https://kornradio.com/sports/monday-sports-december-28-2026/"),
]
