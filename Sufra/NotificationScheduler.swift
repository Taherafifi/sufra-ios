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
    static func sync(_ reminders: [Reminder],
                     centre: NotificationCentre = SystemNotificationCentre()) async -> String? {
        // بيتشال اللي التطبيق جدوله هو بس: أي إشعار تاني على الموبايل مابيتلمسش.
        let pending = await centre.pendingIdentifiers()
        let ours = pending.filter { $0.hasPrefix(Reminders.idPrefix) }
        centre.cancel(ours)

        var failed: [String] = []
        for reminder in reminders where Reminders.shouldSchedule(reminder) {
            let request = ReminderRequest(id: Reminders.identifier(reminder),
                                          title: reminder.title,
                                          body: reminder.body,
                                          components: Reminders.components(reminder),
                                          repeats: Reminders.repeats(reminder))
            do {
                try await centre.add(request)
            } catch {
                failed.append(reminder.title)
            }
        }
        guard failed.isEmpty else {
            if failed.count == 1 {
                return "التنبيه «" + failed[0] + "» مش اتسجل على الموبايل. جرّب تاني."
            }
            return "التنبيهات دي مش اتسجلت على الموبايل: " + failed.joined(separator: "، ") + ". جرّب تاني."
        }
        return nil
    }
}
