import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 24 December 2026. Top stories are new; the other sections are older."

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
]
