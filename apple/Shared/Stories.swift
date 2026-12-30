import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 29 December 2026. Some science and nature items are from the past few days."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "CUBA", headline: "Cuba vows no concessions after US strikes",
        summary: "China has condemned the strikes and Britain says it cannot support them. Havana has cut ties with Washington.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/liveblog/2026/12/29/us-strikes-cuba-live-havana-slams-imperial-aggression-vows-to-prevail"),
    Story(group: "TOP STORIES", section: "EUROPE", headline: "Putin blames missile entry into Finland on a fault",
        summary: "Russia’s president called it a technical malfunction, a rare admission.", source: "NPR", url: "https://www.npr.org/sections/news/"),
    Story(group: "TOP STORIES", section: "BANGLADESH", headline: "Sheikh Hasina says she was denied entry to Bangladesh",
        summary: "The ousted prime minister, sentenced to death in absentia, vows to keep trying to return.", source: "Dawn", url: "https://www.dawn.com/news/2054337/ousted-prime-minister-sheikh-hasina-says-denied-entry-into-bangladesh"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russia rules out a permanent ceasefire",
        summary: "Foreign Minister Lavrov says Kyiv would use one to regroup. Short holiday truces are still planned.", source: "SRN News", url: "https://srnnews.com/russia-wont-agree-to-a-permanent-ceasefire-lavrov-tells-tass/"),
    Story(group: "TOP STORIES", section: "GULF", headline: "IRGC says three tankers hit mines in Hormuz",
        summary: "The IRGC Navy says they took unauthorised routes and caught fire. The claim has not been independently confirmed.", source: "Mehr News", url: "https://en.mehrnews.com/news/250441/3-violating-oil-tankers-explode-in-north-Khasab-west-Hormuz"),
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Five killed as a coach falls into a ravine in Chitral",
        summary: "Officials say the road was slippery after snowfall. Twelve people were badly hurt.", source: "Dawn", url: "https://www.dawn.com/news/2054355/5-killed-as-coach-plunges-into-ravine-in-chitral-amid-snowfall"),
    Story(group: "TOP STORIES", section: "ECONOMY", headline: "Rs129bn approved to clear power sector debt",
        summary: "The government aims to stop circular debt from growing by the end of June 2027.", source: "Dawn", url: "https://www.dawn.com/news/2054370/ecc-approves-rs129bn-grant-to-clear-power-sector-circular-debt-rs15bn-to-promote-digital-learning"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Pentagon delists a possible Apple memory supplier",
        summary: "China’s CXMT is off a military blocklist. Apple has reportedly tested its memory chips.", source: "9to5Mac", url: "https://9to5mac.com/2026/12/28/department-of-defense-removes-potential-apple-memory-supplier-from-military-blocklist/"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Citrix says a hacker stole customer data",
        summary: "It urges cloud users of its device management service to change stored passwords and keys.", source: "The Hacker News", url: "https://thehackernews.com/2026/12/citrix-says-hacker-stole-customer-data.html"),
    Story(group: "TECHNOLOGY", section: "SECURITY", headline: "Singapore Pools breach hits about 494,000 people",
        summary: "Names, ID numbers and addresses were accessed. There is no sign betting accounts were hit.", source: "The Edge Singapore", url: "https://www.theedgesingapore.com/news/cybersecurity/singapore-gaming-operator-latest-be-hit-cyber-hack"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "Do not give AI agents your bank logins, says UK watchdog",
        summary: "The Financial Conduct Authority warns against sharing banking passwords with AI assistants.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/2026/12/29/uk-watchdog-warns-consumers-against-sharing-bank-logins-with-ai-agents"),
    Story(group: "TECHNOLOGY", section: "PHONES", headline: "Samsung unveils a larger 200-megapixel camera sensor",
        summary: "The sensor is expected to appear first in a Vivo phone next spring.", source: "9to5Google", url: "https://9to5google.com/2026/12/28/samsungs-latest-200mp-camera-sensor-is-40-larger-than-the-one-in-the-galaxy-s26-ultra"),
    Story(group: "SCIENCE", section: "ANCIENT HUMANS", headline: "Five new Denisovan fossils found in China",
        summary: "They include the first confirmed Denisovan forearm bone.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261220235624.htm"),
    Story(group: "SCIENCE", section: "SPACE", headline: "Bent light offers a new test for dark matter",
        summary: "Simulations of ultralight particles matched a quasar’s images well, but do not prove they exist.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261222065127.htm"),
    Story(group: "SCIENCE", section: "BRAIN", headline: "Short meditation may sharpen error spotting",
        summary: "A study links 20 minutes of practice to stronger brain activity when noticing mistakes.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261221234333.htm"),
    Story(group: "NATURE", section: "INSECTS", headline: "UK flying insects decline for a sixth year",
        summary: "A volunteer survey counts insects splattered on car number plates.", source: "Mongabay", url: "https://news.mongabay.com/2026/12/bug-splats-show-large-scale-insect-decline-in-the-uk/"),
    Story(group: "NATURE", section: "BUSHFIRES", headline: "Southern Australia faces catastrophic fire danger",
        summary: "Total fire bans cover parts of Victoria and South Australia amid heat and strong winds.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/2026/12/29/southern-australia-warned-of-catastrophic-bushfire-risk"),
    Story(group: "NATURE", section: "POLLUTION", headline: "Another mining waste spill hits Zambia",
        summary: "Residents near Kitwe were told not to drink stream water or eat its fish.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2026/12/latest-mining-waste-spill-in-zambia-raises-concerns-over-environmental-oversight/"),
    Story(group: "SPORT", section: "CRICKET", headline: "Rain saves Australia as Boxing Day Test is drawn",
        summary: "New Zealand were 27 for one chasing 201 and keep a 1-0 series lead.", source: "ANI", url: "https://www.aninews.in/news/sports/cricket/rain-denies-new-zealand-victory-as-boxing-day-test-against-australia-ends-in-draw20261230123442/"),
    Story(group: "SPORT", section: "CRICKET", headline: "South Africa beat England by 191 runs",
        summary: "The hosts won the second Test at Centurion inside four days.", source: "VAVEL", url: "https://www.vavel.com/en/cricket/2026/12/29/1285396-south-africa-vs-england-2nd-test-day-4-live-proteas-cricket-scorecard-wickets-and-centurion-upd.html"),
    Story(group: "SPORT", section: "NFL", headline: "Lions beat the Giants 17-10",
        summary: "Jahmyr Gibbs scored two touchdowns, tightening the NFC East race.", source: "Yahoo Sports", url: "https://sports.yahoo.com/nfl/live/giants-lions-score-live-updates-highlights-stats-week-16-monday-night-football-235213555.html"),
    Story(group: "SPORT", section: "NBA", headline: "Suns edge the Warriors 110-107",
        summary: "Devin Booker scored 32 for Phoenix.", source: "ESPN", url: "https://www.espn.com/nba/boxscore/_/gameId/401910209"),
    Story(group: "SPORT", section: "NBA", headline: "Timberwolves beat the Nuggets 113-101",
        summary: "Jaden McDaniels scored 25 points for Minnesota.", source: "KORN", url: "https://kornradio.com/sports/tuesday-sports-december-29-2026/"),
]
