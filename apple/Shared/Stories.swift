import Foundation

struct Story: Identifiable {
    let id = UUID()
    let group: String, section: String, headline: String, summary: String, source: String, url: String
}

let editionNote = "Edition of 31 December 2026. Some science and nature items are from the past few days."

let stories: [Story] = [
    Story(group: "TOP STORIES", section: "CUBA", headline: "UN Security Council takes no action on Cuba strike",
        summary: "Several members said the US attack broke international law. A US veto made action unlikely.", source: "PBS NewsHour", url: "https://www.pbs.org/newshour/world/the-latest-on-u-s-strikes-on-cuba"),
    Story(group: "TOP STORIES", section: "UKRAINE", headline: "Russia and Ukraine swap prisoners before New Year truce",
        summary: "Each side returned 350 prisoners after heavy air attacks. A 48-hour ceasefire followed.", source: "Al Jazeera", url: "https://www.aljazeera.com/news/2026/12/30/russian-attacks-on-ukraine-kill-at-least-one-trap-miners-underground"),
    Story(group: "TOP STORIES", section: "PAKISTAN", headline: "Six militants killed in KP and Balochistan",
        summary: "State media reports two operations, in Dera Ismail Khan and Sibbi.", source: "Dawn", url: "https://www.dawn.com/news/2054760/security-forces-kill-6-terrorists-in-separate-operations-in-kp-balochistan-state-media"),
    Story(group: "TOP STORIES", section: "ECONOMY", headline: "Diesel cut by Rs2, petrol stays at Rs306",
        summary: "High-speed diesel costs Rs311 a litre from 31 December.", source: "Dawn", url: "https://www.dawn.com/news/2054797/diesel-rate-reduced-by-rs2-per-litre-petrol-price-unchanged"),
    Story(group: "TOP STORIES", section: "FINANCE", headline: "State Bank warns of cyber threats as banking apps falter",
        summary: "Easypaisa paused services for security maintenance. Reports of stolen money are unverified.", source: "Daily Pakistan", url: "https://en.dailypakistan.com.pk/30-Dec-2026/state-bank-warns-of-rising-cyber-threats-amid-easypaisa-jazzcash-other-banking-apps-outages"),
    Story(group: "TECHNOLOGY", section: "AI", headline: "Hacker stole code from two Gemini 4 models",
        summary: "Google says an employee credential was used to get into a testing environment over Christmas.", source: "Al Jazeera", url: "https://www.aljazeera.com/economy/2026/12/30/google-says-hackers-stole-code-from-gemini-ai-models"),
    Story(group: "TECHNOLOGY", section: "PRIVACY", headline: "Anthropic pulls hidden device scanner from Claude",
        summary: "After a backlash, it ended an undisclosed fraud test that collected device details, and apologised.", source: "MacRumors", url: "https://www.macrumors.com/2026/12/29/anthropic-removes-claude-spyware/"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Meta warns old iPhones about DarkSword malware",
        summary: "Users on outdated iOS are getting alerts. Update your iPhone.", source: "Fox News", url: "https://www.foxnews.com/tech/meta-urges-iphone-owners-update-dangerous-malware"),
    Story(group: "TECHNOLOGY", section: "APPLE", headline: "Rumour: a slightly smaller titanium iPhone 20 Pro",
        summary: "A Chinese leaker makes the claim. Apple has not announced it.", source: "MacRumors", url: "https://www.macrumors.com/"),
    Story(group: "SCIENCE", section: "SPACE", headline: "Life on Mars could hide just below the surface",
        summary: "Researchers outline ways microbes might survive there. None has been found.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261230080907.htm"),
    Story(group: "SCIENCE", section: "PHYSICS", headline: "Magnetic whirlwinds expose flaws in quantum devices",
        summary: "The method finds hidden defects without taking devices apart.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261229020619.htm"),
    Story(group: "SCIENCE", section: "SPACE", headline: "The most chemically pristine galaxy yet",
        summary: "It holds almost nothing but hydrogen and helium from the Big Bang.", source: "ScienceDaily", url: "https://www.sciencedaily.com/releases/2026/12/261217005624.htm"),
    Story(group: "NATURE", section: "OCEANS", headline: "Ocean protection advances but 30 by 30 is off track",
        summary: "Experts welcome new protected areas but say far more is needed by 2030.", source: "Mongabay", url: "https://news.mongabay.com/short-article/2026/12/ocean-conservation-made-progress-in-2026-but-30-by-30-target-remains-off-track-experts-say/"),
    Story(group: "NATURE", section: "WILDLIFE", headline: "World’s largest wildlife crossing opens in California",
        summary: "It lets mountain lions, deer and coyotes cross Highway 101 near Los Angeles.", source: "Yahoo News", url: "https://www.yahoo.com/news/science/articles/record-renewables-wildlife-recoveries-environmental-060218832.html"),
    Story(group: "SPORT", section: "NBA", headline: "Doncic scores 40 as Lakers beat Rockets",
        summary: "Los Angeles won 131-113.", source: "ESPN", url: "https://www.espn.co.uk/nba/schedule"),
    Story(group: "SPORT", section: "NBA", headline: "Gilgeous-Alexander’s 40 lifts Thunder past Bucks",
        summary: "Oklahoma City won 116-104.", source: "ESPN", url: "https://www.espn.co.uk/nba/schedule"),
    Story(group: "SPORT", section: "CRICKET", headline: "Laura Harris smashes 129 off 57 balls",
        summary: "Her innings helped Otago beat Wellington in the Super Smash.", source: "HerWay Sports", url: "https://herwaysportsmedia.substack.com/p/whats-happened-30th-december-2026"),
    Story(group: "SPORT", section: "CHESS", headline: "Pranav wins the World Rapid Championship",
        summary: "He took the FIDE title in Istanbul.", source: "Dainik Jagran", url: "https://english.dainikjagranmpcg.com/top-stories/december-31-news-itr-deadline-global-updates-new-year/article-55431"),
]
