import Foundation
import UserNotifications

/// Optional recap notifications, off by default, one switch per kind. They are real scheduled local notifications:
/// iOS delivers them at 9 AM on the Monday (weekly) or on 1 December (annual) even when Hydrogen is closed.
/// They are armed each time the app goes to the background, and only while there is recap data for them to talk about.
/// Nothing is sent anywhere; the text is fixed and never contains what you browsed.
enum RecapNotifications {
    private static let weeklyId = "hydrogen.recap.weekly", annualId = "hydrogen.recap.annual"
    static let weeklyText = "Your Hydrogen Weekly is ready. See what you explored this week."
    static let annualText = "Your Hydrogen Annual is here. Every visit tells a story."

    static func requestAuthorization() { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in } }

    private static func at9(_ d: Date) -> Date { Cal.cal.date(bySettingHour: 9, minute: 0, second: 0, of: d) ?? d }
    private static func comps(_ d: Date) -> DateComponents { Cal.cal.dateComponents([.year, .month, .day, .hour, .minute], from: d) }

    static func reschedule(_ recap: RecapData, _ f: FeatureSettings) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [weeklyId, annualId])
        guard recap.enabled else { return }
        let now = Date()
        if f.recapNotifyWeekly {
            // The next Monday 9 AM that is still in the future; it will announce the week that ends just before it.
            var fire = at9(Cal.weekStart(of: now)); if fire <= now { fire = at9(Cal.addDays(Cal.weekStart(of: now), 7)) }
            let weekStart = Cal.addDays(Cal.weekStart(of: fire), -7)
            if RecapEngine.statsFor(recap, from: weekStart, to: Cal.addDays(weekStart, 6)).hasData { schedule(weeklyId, weeklyText, at: fire) }
        }
        if f.recapNotifyAnnual {
            let y = Cal.year(now)
            let dec1 = at9(Cal.cal.date(from: DateComponents(year: y, month: 12, day: 1)) ?? now)
            let hasData = RecapEngine.statsFor(recap, from: Cal.cal.date(from: DateComponents(year: y, month: 1, day: 1)) ?? now, to: Cal.cal.date(from: DateComponents(year: y, month: 12, day: 31)) ?? now).hasData
            let notified = UserDefaults.standard.integer(forKey: "recapNotifiedYear")
            if hasData && notified != y {
                if dec1 > now { schedule(annualId, annualText, at: dec1) }
                else if RecapEngine.annualPeriodYear(now) == y {                    // already in the annual period: send it once, a moment after the app closes
                    UserDefaults.standard.set(y, forKey: "recapNotifiedYear")
                    let c = UNMutableNotificationContent(); c.title = "Hydrogen"; c.body = annualText
                    center.add(UNNotificationRequest(identifier: annualId, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
                }
            }
        }
    }
    private static func schedule(_ id: String, _ text: String, at date: Date) {
        let c = UNMutableNotificationContent(); c.title = "Hydrogen"; c.body = text; c.sound = .default
        let trig = UNCalendarNotificationTrigger(dateMatching: comps(date), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: trig))
    }
    static func achievement(_ name: String, enabled: Bool) {
        guard enabled else { return }
        let c = UNMutableNotificationContent(); c.title = "Hydrogen"; c.body = "A new chapter unlocked: \(name)."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "hydrogen.recap.badge.\(UUID().uuidString)", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)))
    }
}
