import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 24 December 2026. All sections updated; some science and nature items are from earlier in December."

let stories: [Story] = [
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
]
