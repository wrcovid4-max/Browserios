import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 29 December 2026. Some science and nature items are from the past few days."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "CUBA", headline: "Cuba vows no concessions after US strikes",
        summary: "Havana has cut ties with Washington, and Trump has left the door open to further military action.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/liveblog/2026/12/29/us-strikes-cuba-live-havana-slams-imperial-aggression-vows-to-prevail"),
    Story(group: "TOP STORIES", section: "BANGLADESH", headline: "Sheikh Hasina says she was denied entry to Bangladesh",
        summary: "The ousted prime minister, sentenced to death in absentia, vows to keep trying to return.", source: "Dawn", url: "https://www.dawn.com/news/2054337/ousted-prime-minister-sheikh-hasina-says-denied-entry-into-bangladesh"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russia rules out a permanent ceasefire",
        summary: "Foreign Minister Lavrov says Kyiv would use one to regroup. Short holiday truces are still planned.", source: "SRN News", url: "https://srnnews.com/russia-wont-agree-to-a-permanent-ceasefire-lavrov-tells-tass/"),
    Story(group: "TOP STORIES", section: "GULF", headline: "Tanker hit off Oman near the Strait of Hormuz",
        summary: "All crew were reported safe. It is not known who fired the projectile.", source: "Arab News", url: "https://www.arabnews.pk/world/tanker-struck-by-unknown-projectile-off-omans-khasab-ukmto-says-3011241"),
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Five killed as a coach falls into a ravine in Chitral",
        summary: "Officials say the road was slippery after snowfall. Twelve people were badly hurt.", source: "Dawn", url: "https://www.dawn.com/news/2054355/5-killed-as-coach-plunges-into-ravine-in-chitral-amid-snowfall"),
    Story(group: "TOP STORIES", section: "ECONOMY", headline: "Rs129bn approved to clear power sector debt",
        summary: "The government aims to stop circular debt from growing by the end of June 2027.", source: "Dawn", url: "https://www.dawn.com/news/2054370/ecc-approves-rs129bn-grant-to-clear-power-sector-circular-debt-rs15bn-to-promote-digital-learning"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Ansible Galaxy code registry compromised",
        summary: "Attackers uploaded packages built to steal credentials. The service was taken offline.", source: "The Hacker News", url: "https://thehackernews.com/2026/12/hackers-breached-ansible-galaxy-and.html"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Citrix says a hacker stole customer data",
        summary: "It urges cloud users of its device management service to change stored passwords and keys.", source: "The Hacker News", url: "https://thehackernews.com/2026/12/citrix-says-hacker-stole-customer-data.html"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Cyberattack takes Nature’s publisher offline",
        summary: "Springer Nature shut systems as a precaution and says customer data was not accessed.", source: "BleepingComputer", url: "https://bleepingcomputer.com/news/security/academic-publishing-giant-springer-nature-hit-by-cyberattack"),
    Story(group: "TECHNOLOGY", section: "PHONES", headline: "Samsung unveils a larger 200-megapixel camera sensor",
        summary: "The sensor is expected to appear first in a Vivo phone next spring.", source: "9to5Google", url: "https://9to5google.com/2026/12/28/samsungs-latest-200mp-camera-sensor-is-40-larger-than-the-one-in-the-galaxy-s26-ultra"),
    Story(group: "SCIENCE", section: "ANCIENT HUMANS", headline: "Five new Denisovan fossils found in China",
        summary: "They include the first confirmed Denisovan forearm bone.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261220235624.htm"),
    Story(group: "SCIENCE", section: "SPACE", headline: "Bent light offers a new test for dark matter",
        summary: "Simulations of ultralight particles matched a quasar’s images well, but do not prove they exist.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261222065127.htm"),
    Story(group: "SCIENCE", section: "HEALTH", headline: "Few Americans use salt substitutes",
        summary: "Early findings show use has fallen. Substitutes are not safe for everyone, so ask a doctor first.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261221080327.htm"),
    Story(group: "NATURE", section: "INSECTS", headline: "UK flying insects decline for a sixth year",
        summary: "A volunteer survey counts insects splattered on car number plates.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/bug-splats-show-large-scale-insect-decline-in-the-uk/"),
    Story(group: "NATURE", section: "CONSERVATION", headline: "Women farmers revive rare Himalayan herbs",
        summary: "In Uttarakhand, growing them on farms aims to ease pressure on wild meadows.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2026/12/women-farmers-in-india-revive-threatened-himalayan-medicinal-plants/"),
    Story(group: "NATURE", section: "POLLUTION", headline: "Another mining waste spill hits Zambia",
        summary: "Residents near Kitwe were told not to drink stream water or eat its fish.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2026/12/latest-mining-waste-spill-in-zambia-raises-concerns-over-environmental-oversight/"),
    Story(group: "SPORT", section: "CRICKET", headline: "Australia lead by 87 going into the final day",
        summary: "Steve Smith is unbeaten on 64 as Australia reach 233 for four against New Zealand.", source: "ABC News", url: "https://www.abc.net.au/news/2026-12-29/australia-vs-new-zealand-boxing-day-test-live-updates-day-four/107542326"),
    Story(group: "SPORT", section: "NFL", headline: "Lions beat the Giants 17-10",
        summary: "Jahmyr Gibbs scored two touchdowns, tightening the NFC East race.", source: "Yahoo Sports", url: "https://sports.yahoo.com/nfl/live/giants-lions-score-live-updates-highlights-stats-week-16-monday-night-football-235213555.html"),
    Story(group: "SPORT", section: "NBA", headline: "Suns edge the Warriors 110-107",
        summary: "Devin Booker scored 32 for Phoenix.", source: "ESPN", url: "https://www.espn.com/nba/boxscore/_/gameId/401910209"),
]
