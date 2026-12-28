import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 28 December 2026. Some science and nature items are from the past few days."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "SERBIA", headline: "Student-backed candidate declares victory in Serbia",
        summary: "Radomir Saičić leads on preliminary counts in the presidential election.", source: "7newz", url: "https://7newz.com/latest-news/weekly-news-roundup-december-2026"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russian missiles target Kyiv after Christmas truce ends",
        summary: "The strikes followed the end of the holiday pause.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/28/latest-news-bulletin-december-28th-2026-morning"),
    Story(group: "TOP STORIES", section: "RUSSIA", headline: "Lavrov rules out a permanent ceasefire",
        summary: "Russia’s foreign minister says Kyiv would use it to regroup.", source: "Reuters via Yahoo", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-28th-060033546.html"),
    Story(group: "TOP STORIES", section: "BANGLADESH", headline: "Sheikh Hasina appears at the border before planned return",
        summary: "Violence left at least one person dead and 20 injured.", source: "Reuters via Yahoo", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-28th-060033081.html"),
    Story(group: "TOP STORIES", section: "CUBA", headline: "Caribbean nations offer to mediate between the US and Cuba",
        summary: "Tensions rose amid fears of US military action.", source: "Yahoo News", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-28th-060033546.html"),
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
        summary: "It shone just 630 million years after the Big Bang.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/matter_energy/physics/"),
    Story(group: "SCIENCE", section: "SPACE STATION", headline: "Astronauts plan a second spacewalk for cooling pump",
        summary: "The work continues the replacement of a failed pump.", source: "Phys.org", url: "https://phys.org/space-news/"),
    Story(group: "SCIENCE", section: "BIOLOGY", headline: "The womb may not be completely dark",
        summary: "Computer simulations suggest some light can reach it.", source: "Phys.org", url: "https://phys.org/"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "Ranger knowledge maps what Sri Lanka’s elephants eat",
        summary: "It could offer clues to easing conflict between people and elephants.", source: "The Island", url: "https://island.lk/mano-sri-lanka-india-bridge-will-become-a-reality"),
    Story(group: "NATURE", section: "ARCTIC", headline: "Arctic sea ice hides a busy world of tiny animals",
        summary: "They survive months of darkness and near-starvation.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
    Story(group: "NATURE", section: "CONSERVATION", headline: "Columbia River wetlands keep a wildlife corridor alive",
        summary: "Climate change is adding pressure as some wetlands dry out.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/columbia-river-headwaters-offer-connected-lands-for-wildlife-even-as-climate-warms/"),
]
