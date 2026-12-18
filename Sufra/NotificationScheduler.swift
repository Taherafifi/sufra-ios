import Foundation
import UserNotifications

/// The phone's notification centre, behind one small surface: ask once, put the reminders it was
/// given on the phone, and take its own back off again. Nothing here needs an entitlement: a
/// local notification is fired by the phone itself, so it rings with the app closed and with no
/// server involved.
enum NotificationScheduler {

    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asks the phone for the first time. A refusal is a real answer: nothing will ring, and the
    /// screen says so and shows the way to Settings.
    static func ask() async -> Bool {
        let granted = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])
        return granted ?? false
    }

    /// Everything this app scheduled is cancelled, then the reminders he has on are put back. A
    /// reminder he turned off is simply not scheduled again, so it stops ringing.
    /// Returns why a reminder could not be scheduled, or nil when all of them were.
    static func sync(_ reminders: [Reminder]) async -> String? {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(Reminders.idPrefix) }
        if !ours.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ours)
        }

        // one reminder that will not register must not leave the rest unscheduled: this loop used to
        // return on the first failure, after every reminder had already been taken off the phone (٣٩ب)
        var failed: [String] = []
        for reminder in reminders where Reminders.shouldSchedule(reminder) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: Reminders.components(reminder),
                                                       repeats: Reminders.repeats(reminder))
            let request = UNNotificationRequest(identifier: Reminders.identifier(reminder),
                                                content: content,
                                                trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                failed.append(reminder.title)
            }
        }
        guard failed.isEmpty else {
            return "التنبيهات دي مش اتسجلت على الموبايل: " + failed.joined(separator: "، ") + ". جرّب تاني."
        }
        return nil
    }
}
