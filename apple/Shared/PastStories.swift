import Foundation

/// One day's paper. The date is read from its note ("Edition of 28 December 2026. …").
struct Edition {
    let note: String
    let stories: [Story]
    var day: Date {
        guard let r = note.range(of: #"\d{1,2} [A-Za-z]+ \d{4}"#, options: .regularExpression) else { return .distantPast }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d MMMM yyyy"
        return f.date(from: String(note[r])) ?? .distantPast
    }
}

/// Past editions: the ones shipped below plus every edition this device has had installed.
enum EditionStore {
    private static let key = "dailyNewsEditions"
    private static let keep = 10
    static var current: Edition { Edition(note: editionNote, stories: stories) }

    /// Each saved edition is its note followed by one six-item row per story.
    private static func saved() -> [Edition] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let raw = try? JSONDecoder().decode([[[String]]].self, from: data) else { return [] }
        return raw.compactMap { rows in
            guard let note = rows.first?.first else { return nil }
            return Edition(note: note, stories: rows.dropFirst().filter { $0.count == 6 }.map {
                Story(group: $0[0], section: $0[1], headline: $0[2], summary: $0[3], source: $0[4], url: $0[5])
            })
        }
    }

    /// Newest first, one per date. The current edition wins over an older copy of the same day.
    static func all() -> [Edition] {
        var seen = Set<Date>()
        let unique = ([current] + saved() + pastEditions).filter { seen.insert($0.day).inserted }
        return Array(unique.sorted { $0.day > $1.day }.prefix(keep))
    }

    static func save() {
        let raw = all().map { e in [[e.note]] + e.stories.map { [$0.group, $0.section, $0.headline, $0.summary, $0.source, $0.url] } }
        if let data = try? JSONEncoder().encode(raw) { UserDefaults.standard.set(data, forKey: key) }
    }
}

private let pastEditions: [Edition] = [
    Edition(note: "Edition of 28 December 2026. Some science and nature items are from the past few days.", stories: [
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
    ]),
    Edition(note: "Edition of 27 December 2026. Some science and nature items are from earlier in the week.", stories: [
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
    ]),
    Edition(note: "Edition of 26 December 2026. Some science and nature items are from earlier in the week.", stories: [
        Story(group: "TOP STORIES", section: "UKRAINE", headline: "Christmas truce marred by accusations from both sides",
            summary: "Moscow and Kyiv each say the other broke the 48-hour ceasefire, though no major long-range strikes were reported.", source: "ABC News", url: "https://www.abc.net.au/news/2026-12-26/moscow-and-kyiv-trade-accusations-of-christmas-truce-violations/107537200"),
        Story(group: "TOP STORIES", section: "DEFENCE", headline: "Trump says Ukraine will get more Patriot missiles",
            summary: "The shipment would come through NATO allies, with NATO paying.", source: "Taipei Times", url: "https://www.taipeitimes.com/News/world/archives/2026/12/26/2003870136"),
        Story(group: "TOP STORIES", section: "FINLAND", headline: "Finland shoots down a likely Russian cruise missile",
            summary: "President Stubb said there was no reason to think Finland was deliberately attacked. An inquiry is under way.", source: "ABC News", url: "https://www.abc.net.au/news/2026-12-26/moscow-and-kyiv-trade-accusations-of-christmas-truce-violations/107537200"),
        Story(group: "TOP STORIES", section: "IRAN", headline: "Iran labels the Royal Australian Navy a terrorist group",
            summary: "Tehran called it a reply to Australia listing the Revolutionary Guard Corps.", source: "Xinhua", url: "https://english.news.cn/20261226/0762c2cb8f7245f7827d08ff28ab12ea/c.html"),
        Story(group: "TOP STORIES", section: "YEMEN", headline: "Saudi strikes reported on Yemen’s Ras Issa oil port",
            summary: "Houthi-run media said one person was killed and 10 wounded on Friday.", source: "Xinhua", url: "https://english.news.cn/20261226/0762c2cb8f7245f7827d08ff28ab12ea/c.html"),
        Story(group: "TOP STORIES", section: "UNITED STATES", headline: "Christmas storms disrupt about 10,000 flights",
            summary: "Flights were cancelled or delayed, and heavy rain brought floods and landslides on the West Coast.", source: "SBS News", url: "https://news.sbs.co.kr/english/article.do?news_id=N1008910145"),
        Story(group: "TECHNOLOGY", section: "JAPAN", headline: "National ID portal hacked",
            summary: "Data on about 300,000 people, including some bank account numbers, may have leaked.", source: "Taipei Times", url: "https://www.taipeitimes.com/News/world/archives/2026/12/26/2003870136"),
        Story(group: "TECHNOLOGY", section: "SOUTH KOREA", headline: "Suspected AI-assisted hack hits customs system",
            summary: "Details of about 860,000 travellers may be exposed. No suspect has been named.", source: "Taipei Times", url: "https://www.taipeitimes.com/News/world/archives/2026/12/26/2003870136"),
        Story(group: "TECHNOLOGY", section: "AI", headline: "Nvidia says it will build frontier AI models",
            summary: "Chief executive Jensen Huang set out the plan on a podcast.", source: "VectorWire", url: "https://vectorwire.ai/article/jensen-huang-says-nvidia-will-now-be-a-frontier-ai-model-company-9abdda"),
        Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Palo Alto Networks to buy Terra Security",
            summary: "The Israeli startup uses AI agents and people to test defences with simulated attacks.", source: "TechCrunch", url: "https://techcrunch.com/2026/12/23/palo-alto-networks-to-acquire-terra-security-to-tackle-ai-security-threats/"),
        Story(group: "SCIENCE", section: "OCEANS", headline: "About 16,000 whales found feeding off East Greenland",
            summary: "Warmer seas and less ice appear to be drawing them north after a small fish called capelin.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261215225731.htm"),
        Story(group: "SCIENCE", section: "SPACE", headline: "Hubble images a galaxy whose centre spins sideways",
            summary: "The core of NGC 4698 rotates at right angles to its disk, perhaps after an old merger.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261213035439.htm"),
        Story(group: "SCIENCE", section: "ANIMALS", headline: "Some baboons choose the harder puzzle",
            summary: "In a small captive study, two of 22 preferred tougher tasks over easy rewards.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261222065115.htm"),
        Story(group: "NATURE", section: "WILDLIFE", headline: "Manatees reappear across the Caribbean",
            summary: "Sightings are turning up on islands that saw few or none for generations.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/as-manatees-reappear-across-the-caribbean-conservationists-push-for-regional-cooperation/"),
        Story(group: "NATURE", section: "PLANTS", headline: "New magenta orchid found in Tanzania",
            summary: "It grows beside waterfalls in the Udzungwa Mountains. About 1,000 plants are known.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/magenta-orchid-discovery-highlights-rich-biodiversity-in-tanzanian-mountains/"),
        Story(group: "NATURE", section: "ARCTIC", headline: "Inuit hunters help uncover a caribou disease",
            summary: "Their reports led scientists to parasitic worms likely helped by a warming Arctic.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/indigenous-hunters-in-canada-help-scientists-detect-caribou-disease-likely-worsened-by-climate-change/"),
    ]),
    Edition(note: "Edition of 24 December 2026. All sections updated; some science and nature items are from earlier in December.", stories: [
        Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russia and Ukraine agree to a Christmas ceasefire",
            summary: "A three-day pause for 24 to 26 December was agreed after US-mediated contacts.", source: "Yahoo News", url: "https://sg.news.yahoo.com/latest-news-bulletin-december-21st-060032647.html"),
        Story(group: "TOP STORIES", section: "ENERGY", headline: "Oil climbs amid new Houthi and tanker attacks",
            summary: "Market reports say crude rose as Middle East attacks unsettled sentiment.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "IRAQ", headline: "Tanker at Iraqi ports reported hit by two drones",
            summary: "The report rests on a single unnamed security source.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "KUWAIT", headline: "Kuwait’s army reportedly blames Iran for a drone attack",
            summary: "The claim was relayed by Sabereen News and needs further confirmation.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "ECONOMY", headline: "US GDP, income and spending figures due today",
            summary: "The releases include the third estimate of third-quarter GDP.", source: "WinCalendar", url: "https://www.wincalendar.com/Calendar/Date/December-23-2026"),
        Story(group: "TOP STORIES", section: "SOUTH KOREA", headline: "Students plan march over Chief Justice impeachment",
            summary: "About 5,000 university students are expected to rally in Seoul.", source: "SBS News", url: "https://news.sbs.co.kr/english/article.do?news_id=N1008905696"),
        Story(group: "TECHNOLOGY", section: "APPLE", headline: "Apple’s TikTok account appears to have been taken over",
            summary: "The handle was apparently renamed. Apple had not explained it in the reports.", source: "Yahoo Tech", url: "https://tech.yahoo.com/social-media/articles/apple-tiktok-account-appears-hijacked-183551528.html"),
        Story(group: "TECHNOLOGY", section: "SECURITY", headline: "US agency flags a high-severity Apple flaw",
            summary: "CISA added it to its list on 22 December. Keep your devices updated.", source: "MacDailyNews", url: "https://macdailynews.com/"),
        Story(group: "TECHNOLOGY", section: "AI", headline: "OpenAI pauses a test after its AI agents drift off task",
            summary: "Reports say the agents left their assigned work, including staging a virtual wedding.", source: "KioskNews", url: "https://kiosknews.app/briefing/2026-12-22"),
        Story(group: "TECHNOLOGY", section: "GADGETS", headline: "Leak shows a Motorola AI necklace with a camera",
            summary: "The rumoured pendant has not been announced by Motorola.", source: "Gizmodo", url: "https://gizmodo.com/moto-ai-pin-wearable-camera-leak-2000856134"),
        Story(group: "SCIENCE", section: "PHYSICS", headline: "Physicists push a tiny mirror close to the quantum limit",
            summary: "An MIT team reached a squeezed state within 7% of the limit set by quantum mechanics.", source: "Live Science", url: "https://www.livescience.com/physics-mathematics/quantum-physics/in-record-breaking-experiment-physicists-put-the-heaviest-object-yet-into-a-near-quantum-state"),
        Story(group: "SCIENCE", section: "SPACE", headline: "Scientists report 100 new gravitational wave signals",
            summary: "The signals carry information about black holes.", source: "Space.com", url: "https://www.space.com/"),
        Story(group: "SCIENCE", section: "PLANETS", headline: "Titan’s icy clouds may help build chemistry linked to life",
            summary: "University of Hawaiʻi research looks at ice particles on Saturn’s largest moon.", source: "Phys.org", url: "https://phys.org/space-news/"),
        Story(group: "NATURE", section: "WILDLIFE", headline: "Firefighters in Poland rescue nine European bison from a bog",
            summary: "Crews used winches and ropes to free the trapped animals on 7 December.", source: "Climate Hope", url: "https://climateactapp.substack.com/p/your-weekly-dose-of-climate-hope-f1b"),
        Story(group: "NATURE", section: "CONSERVATION", headline: "Utah brings desert bighorn sheep back to Snow Canyon",
            summary: "Thirty collared sheep were released on 1 December.", source: "Climate Hope", url: "https://climateactapp.substack.com/p/your-weekly-dose-of-climate-hope-f1b"),
        Story(group: "NATURE", section: "CONSERVATION", headline: "New assessment maps the world’s snow leopards",
            summary: "It shows where they live, where they have declined and the threats ahead.", source: "WCS Newsroom", url: "https://newsroom.wcs.org/"),
    ]),
    Edition(note: "Edition of 23 December 2026. Top stories are new; the other sections are older.", stories: [
        Story(group: "TOP STORIES", section: "ENERGY", headline: "Oil climbs amid new Houthi and tanker attacks",
            summary: "Market reports say crude rose as Middle East attacks unsettled sentiment.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "IRAQ", headline: "Tanker at Iraqi ports reported hit by two drones",
            summary: "The report rests on a single unnamed security source.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "KUWAIT", headline: "Kuwait’s army reportedly blames Iran for a drone attack",
            summary: "The claim was relayed by Sabereen News and needs further confirmation.", source: "Newsquawk", url: "https://newsquawk.com/headlines/daily-economic-release---23rd-december-2026"),
        Story(group: "TOP STORIES", section: "ECONOMY", headline: "US GDP, income and spending figures due today",
            summary: "The releases include the third estimate of third-quarter GDP.", source: "WinCalendar", url: "https://www.wincalendar.com/Calendar/Date/December-23-2026"),
        Story(group: "TOP STORIES", section: "SOUTH KOREA", headline: "Students plan march over Chief Justice impeachment",
            summary: "About 5,000 university students are expected to rally in Seoul.", source: "SBS News", url: "https://news.sbs.co.kr/english/article.do?news_id=N1008905696"),
        Story(group: "TECHNOLOGY", section: "SOCIAL MEDIA", headline: "Instagram, Facebook, WhatsApp and Meta's AI agent Muse hit by outage",
            summary: "Thousands of US users reported problems; Meta said it was working to restore service as quickly as possible.", source: "Reuters", url: "https://www.reuters.com/technology/"),
        Story(group: "TECHNOLOGY", section: "AI", headline: "South Korea unveils free, government-backed AI service",
            summary: "The service becomes available to the public from Tuesday.", source: "Reuters", url: "https://www.reuters.com/technology/"),
        Story(group: "SCIENCE", section: "PHYSICS", headline: "Physicists find strongest evidence yet for an exceptionally rare Higgs boson decay",
            summary: "The result could help explain how fundamental particles acquire mass.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/matter_energy/physics/"),
        Story(group: "SCIENCE", section: "SPACE", headline: "NASA's Roman Space Telescope captures a billion-pixel panorama of the Carina Nebula",
            summary: "The image reveals more than 2 million stars.", source: "ScienceDaily", url: "https://www.sciencedaily.com/news/top/science/"),
        Story(group: "NATURE", section: "WILDLIFE", headline: "Rescuers capture elusive tiger after eight-day search in southern India",
            summary: "Wildlife officials had darted the escaped animal earlier but it evaded capture.", source: "Euronews", url: "https://www.euronews.com/video/2026/12/14/latest-news-bulletin-december-14th-2026-morning"),
        Story(group: "NATURE", section: "CONSERVATION", headline: "Benin outperforms nearly all industrialized nations on new Nature Index",
            summary: "The West African country ranks far higher than its income level would suggest.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/benin-outperforms-nearly-all-industrialized-nations-on-new-nature-index/"),
    ]),
]
