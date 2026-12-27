import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 27 December 2026. Some science and nature items are from earlier in the week."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russian strikes on Kyiv kill at least six",
        summary: "About 27 people were reported wounded in overnight missile and drone attacks.", source: "Sydney Times", url: "https://www.sydneytimes.net.au/city-of-sydney-news/major-australian-national-and-global-headlines-as-of-sunday-december-27-2026/"),
    Story(group: "TOP STORIES", section: "LEBANON", headline: "Hezbollah says Israel killed its military commander",
        summary: "The strike took place south of Beirut, according to a Reuters report.", source: "Reuters via Yahoo", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-27th-060032565.html"),
    Story(group: "TOP STORIES", section: "SERBIA", headline: "Serbia votes for a new president",
        summary: "A student movement is expected to do well as deadly factory blasts are investigated.", source: "AP via Yahoo", url: "https://www.yahoo.com/news/world/articles/latest-news-bulletin-december-27th-060032565.html"),
    Story(group: "TOP STORIES", section: "FINLAND", headline: "Finland reports another suspected Russian plane violation",
        summary: "The suspected violation was reported on Sunday morning’s bulletin.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/27/latest-news-bulletin-december-27th-2026-morning"),
    Story(group: "TOP STORIES", section: "SYRIA", headline: "Damascus taxi explosion kills three",
        summary: "Seven others were reported injured.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/27/latest-news-bulletin-december-27th-2026-morning"),
    Story(group: "TOP STORIES", section: "AMERICAS", headline: "US military aircraft movements near Cuba draw speculation",
        summary: "Dozens of aircraft were reportedly moved. No operation is confirmed.", source: "KioskNews", url: "https://kiosknews.app/briefing/2026-12-27"),
    Story(group: "TECHNOLOGY", section: "CHIPS", headline: "SK hynix starts mass production of HBM4E memory",
        summary: "The company says the chips are over 20% more power-efficient than HBM4.", source: "explainx.ai", url: "https://explainx.ai/news"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Hackers claim to have stolen eToro data",
        summary: "The group is demanding $450,000. The theft is its claim.", source: "Neowin", url: "https://www.neowin.net/news/cybercriminals-claim-to-have-stolen-data-from-trading-platform-etoro-demand-450000/"),
    Story(group: "TECHNOLOGY", section: "CRYPTO", headline: "Turkish exchange Paribu reports $13.58M theft",
        summary: "Paribu says an AI-assisted attack emptied funds from a hot wallet in 12 minutes.", source: "AI Weekly", url: "https://aiweekly.co/ai-news-today"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "Cambodia approves a national AI strategy",
        summary: "The plan covers 2026 to 2030.", source: "AI Weekly", url: "https://aiweekly.co/ai-news-today"),
    Story(group: "SCIENCE", section: "ARCHAEOLOGY", headline: "New royal sarcophagi found at Saqqara",
        summary: "Scientists made the discovery at one of Egypt’s most important burial grounds.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/27/latest-news-bulletin-december-27th-2026-morning"),
    Story(group: "SCIENCE", section: "OCEANS", headline: "About 16,000 whales found feeding off East Greenland",
        summary: "Warmer seas and less ice appear to be drawing them north after a small fish called capelin.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261215225731.htm"),
    Story(group: "SCIENCE", section: "SPACE", headline: "Hubble images a galaxy whose centre spins sideways",
        summary: "The core of NGC 4698 rotates at right angles to its disk, perhaps after an old merger.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261213035439.htm"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "Manatees reappear across the Caribbean",
        summary: "Sightings are turning up on islands that saw few or none for generations.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/as-manatees-reappear-across-the-caribbean-conservationists-push-for-regional-cooperation/"),
    Story(group: "NATURE", section: "PLANTS", headline: "New magenta orchid found in Tanzania",
        summary: "It grows beside waterfalls in the Udzungwa Mountains. About 1,000 plants are known.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/magenta-orchid-discovery-highlights-rich-biodiversity-in-tanzanian-mountains/"),
    Story(group: "NATURE", section: "ARCTIC", headline: "Inuit hunters help uncover a caribou disease",
        summary: "Their reports led scientists to parasitic worms likely helped by a warming Arctic.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/indigenous-hunters-in-canada-help-scientists-detect-caribou-disease-likely-worsened-by-climate-change/"),
]
