import Foundation
import UserNotifications

/// إشعار واحد جاهز للجدولة، بالشكل اللي المركز بيفهمه.
struct ReminderRequest {
    let id: String
    let title: String
    let body: String
    let components: DateComponents
    let repeats: Bool
}

/// مركز إشعارات الموبايل ورا واجهة صغيرة.
///
/// `NotificationScheduler` كان بينادي `UNUserNotificationCenter` على طول، فمستحيل يتختبر:
/// «الإشعار اتجدول ولا لأ» و«اتلغى ولا لأ» و«اتبدّل ولا لأ» كلهم كانوا بره أي تست. الواجهة دي
/// بتخلي المركز نفسه بديل: تست بيحط مركز مزيف ويشوف اللي اتطلب بالحرف.
protocol NotificationCentre {
    /// المعرّفات المتسجلة على الموبايل دلوقتي.
    func pendingIdentifiers() async -> [String]
    /// بيلغي المعرّفات دي.
    func cancel(_ identifiers: [String])
    /// بيجدول واحد.
    func add(_ request: ReminderRequest) async throws
}

/// المركز الحقيقي: الموبايل نفسه.
struct SystemNotificationCentre: NotificationCentre {

    func pendingIdentifiers() async -> [String] {
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return pending.map(\.identifier)
    }

    func cancel(_ identifiers: [String]) {
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func add(_ request: ReminderRequest) async throws {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: request.components,
                                                   repeats: request.repeats)
        try await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: request.id, content: content, trigger: trigger))
    }
}
