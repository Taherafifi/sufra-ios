import Foundation

/// تنبيهات الموبايل: the reminders the phone itself fires: the month close, the stock review,
/// and one of his own. The list lives on this phone, not in the battalion document: a reminder is
/// something this phone does at a time he picked, and another officer's phone is not woken by it.
///
/// Nothing here reaches the notification centre; the decisions are kept in one place so they can
/// be tested without a phone, and NotificationScheduler carries them out.
struct Reminder: Codable, Identifiable, Equatable {

    enum Kind: String, Codable {
        /// the month close, once a month on a day he picks
        case monthClose
        /// the stock review, once a week on a day he picks
        case stockReview
        /// his own reminder, every day at a time he picks
        case free
    }

    var id: String
    var kind: Kind
    var enabled: Bool
    /// what the notification says when it fires
    var title: String
    var body: String
    /// month close: the day of the month, 1...28
    var day: Int
    /// stock review: Calendar's weekday, 1 = Sunday ... 7 = Saturday
    var weekday: Int
    var hour: Int
    var minute: Int
    /// his own reminder can ring once instead of every day
    var once: Bool
    /// when a «مرة واحدة» reminder was handed to the phone, in millis. It had no record of having
    /// been scheduled, so every sync put it back and it rang again (٣٩ب).
    var onceHandedAt: Double?

    init(id: String, kind: Kind, enabled: Bool = true, title: String, body: String,
         day: Int = 1, weekday: Int = 7, hour: Int = 20, minute: Int = 0, once: Bool = false) {
        self.id = id
        self.kind = kind
        self.enabled = enabled
        self.title = title
        self.body = body
        self.day = day
        self.weekday = weekday
        self.hour = hour
        self.minute = minute
        self.once = once
        self.onceHandedAt = nil
    }

    /// Read the way the rest of the app reads the document: one bad field does not throw the whole
    /// list away, and a value of the wrong type falls back to the field's own default.
    private enum K: String, CodingKey {
        case id, kind, enabled, title, body, day, weekday, hour, minute, once, onceHandedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        let rawKind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        kind = Kind(rawValue: rawKind) ?? .free
        enabled = (try? c.decodeIfPresent(Bool.self, forKey: .enabled)) ?? false
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        body = (try? c.decodeIfPresent(String.self, forKey: .body)) ?? ""
        day = (try? c.decodeIfPresent(Int.self, forKey: .day)) ?? 1
        weekday = (try? c.decodeIfPresent(Int.self, forKey: .weekday)) ?? 7
        hour = (try? c.decodeIfPresent(Int.self, forKey: .hour)) ?? 20
        minute = (try? c.decodeIfPresent(Int.self, forKey: .minute)) ?? 0
        once = (try? c.decodeIfPresent(Bool.self, forKey: .once)) ?? false
        onceHandedAt = try? c.decodeIfPresent(Double.self, forKey: .onceHandedAt)
    }
}

enum Reminders {

    /// Where the list lives on this phone.
    static let storeKey = "sufra.reminders"

    /// Every notification this app schedules starts with this, so the ones it scheduled can be
    /// cleared again without touching anything else on the phone.
    static let idPrefix = "sufra.reminder."

    static func identifier(_ reminder: Reminder) -> String {
        idPrefix + reminder.id
    }

    /// The three reminders the screen starts with. The month close and the stock review are off
    /// until he turns them on: a reminder that rings without his word is worse than none.
    static func defaults() -> [Reminder] {
        [Reminder(id: "close", kind: .monthClose, enabled: false,
                  title: "قفل الشهر",
                  body: "افتح التطبيق واقفل الشهر: راجع الخزنة والمخزن والكشوف.",
                  day: 1, hour: 20),
         Reminder(id: "stock", kind: .stockReview, enabled: false,
                  title: "جرد المخزن",
                  body: "راجع المخزن: اللي خلص واللي لسه.",
                  weekday: 7, hour: 18),
         Reminder(id: "free", kind: .free, enabled: false,
                  title: "تنبيه",
                  body: "",
                  hour: 9)]
    }

    /// The moments the list is handed to the phone. Editing is the obvious one; launch and coming
    /// back to the app are the two that were missing, so a reminder he turned on was only ever
    /// scheduled if he went back to that screen, and a phone that dropped one kept it dropped (٣٩).
    enum SyncPoint { case launch, foreground, edit }

    static let syncPoints: Set<SyncPoint> = [.launch, .foreground, .edit]

    static func needsSync(_ point: SyncPoint) -> Bool { syncPoints.contains(point) }

    /// Whether the phone should be given this reminder now.
    ///
    /// A reminder he turned off is not scheduled, and neither is one that cannot be scheduled as it
    /// stands. A «مرة واحدة» that has already been handed over is not handed over again: it had no
    /// record of having rung, so every sync put it back and it rang a second time (٣٩ب).
    static func shouldSchedule(_ reminder: Reminder) -> Bool {
        guard reminder.enabled else { return false }
        guard problem(reminder) == nil else { return false }
        if reminder.kind == .free && reminder.once { return reminder.onceHandedAt == nil }
        return true
    }

    /// The list with every «مرة واحدة» that was just scheduled marked as handed over.
    static func markedHanded(_ list: [Reminder], at millis: Double) -> [Reminder] {
        list.map { reminder in
            guard reminder.kind == .free, reminder.once, reminder.enabled,
                  reminder.onceHandedAt == nil, problem(reminder) == nil else { return reminder }
            var copy = reminder
            copy.onceHandedAt = millis
            return copy
        }
    }

    static func data(_ list: [Reminder]) -> Data? {
        try? JSONEncoder().encode(list)
    }

    /// What is stored on this phone, or the three defaults when nothing is stored yet.
    static func load(_ data: Data?) -> [Reminder] {
        guard let data, let list = try? JSONDecoder().decode([Reminder].self, from: data),
              !list.isEmpty else { return defaults() }
        return ordered(list)
    }

    /// The order the screen shows them in: the month close, the stock review, then his own.
    static func ordered(_ list: [Reminder]) -> [Reminder] {
        let order: [Reminder.Kind: Int] = [.monthClose: 0, .stockReview: 1, .free: 2]
        return list.sorted { (order[$0.kind] ?? 3) < (order[$1.kind] ?? 3) }
    }

    /// The repeat rule the phone is given: a monthly reminder matches a day of the month, a weekly
    /// one a weekday, and his own reminder matches every day at that time.
    static func components(_ reminder: Reminder) -> DateComponents {
        var parts: DateComponents
        switch reminder.kind {
        case .monthClose:
            parts = DateComponents(day: clamp(reminder.day, 1, 28),
                                   hour: clamp(reminder.hour, 0, 23),
                                   minute: clamp(reminder.minute, 0, 59))
        case .stockReview:
            // calendar order: hour and minute come before weekday in DateComponents' initialiser
            parts = DateComponents(hour: clamp(reminder.hour, 0, 23),
                                   minute: clamp(reminder.minute, 0, 59),
                                   weekday: clamp(reminder.weekday, 1, 7))
        case .free:
            parts = DateComponents(hour: clamp(reminder.hour, 0, 23),
                                   minute: clamp(reminder.minute, 0, 59))
        }
        // الساعة اللي اختارها ساعة الكتيبة: جهاز بتوقيت تاني ما بيرنّش التنبيه في وقت تاني.
        parts.timeZone = BooksTime.zone
        return parts
    }

    /// Whether the phone should put it back on the calendar every time it rings. A one-off is
    /// scheduled without a repeat, so it rings at the next time he picked and then stops.
    static func repeats(_ reminder: Reminder) -> Bool {
        !(reminder.kind == .free && reminder.once)
    }

    /// Why a reminder cannot be scheduled as it stands, or nil when it can. A reminder he turned
    /// off is never a problem: it is simply not scheduled.
    static func problem(_ reminder: Reminder) -> String? {
        guard reminder.enabled else { return nil }
        if reminder.hour < 0 || reminder.hour > 23 { return "الساعة لازم تكون من 0 لـ 23" }
        if reminder.minute < 0 || reminder.minute > 59 { return "الدقيقة لازم تكون من 0 لـ 59" }
        switch reminder.kind {
        case .monthClose:
            if reminder.day < 1 || reminder.day > 28 {
                return "اليوم لازم يكون من 1 لـ 28، عشان اليوم ده موجود في كل الشهور"
            }
        case .stockReview:
            if reminder.weekday < 1 || reminder.weekday > 7 { return "اختار يوم من أيام الأسبوع" }
        case .free:
            if reminder.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "اكتب نص التنبيه"
            }
        }
        return nil
    }

    /// The time the picker opens on, anchored to today so a time-only picker shows what he picked.
    static func date(hour: Int, minute: Int) -> Date {
        var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        c.hour = clamp(hour, 0, 23)
        c.minute = clamp(minute, 0, 59)
        return Calendar.current.date(from: c) ?? Date()
    }

    static func hourAndMinute(_ date: Date) -> (hour: Int, minute: Int) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0, c.minute ?? 0)
    }

    /// «8:05 م», the way he reads a time.
    static func clock(_ hour: Int, _ minute: Int) -> String {
        let h24 = clamp(hour, 0, 23)
        let m = clamp(minute, 0, 59)
        var h12 = h24 % 12
        if h12 == 0 { h12 = 12 }
        let mm = m < 10 ? "0" + String(m) : String(m)
        return "\(h12):\(mm) " + (h24 < 12 ? "ص" : "م")
    }

    /// Calendar's weekday, in the names he uses.
    static func weekdayName(_ weekday: Int) -> String {
        let names = ["الأحد", "الاتنين", "الثلاثا", "الأربعا", "الخميس", "الجمعة", "السبت"]
        let index = clamp(weekday, 1, 7) - 1
        return names[index]
    }

    /// The one line under each reminder saying when it will ring.
    static func summary(_ reminder: Reminder) -> String {
        let time = clock(reminder.hour, reminder.minute)
        switch reminder.kind {
        case .monthClose:
            return "كل شهر يوم \(clamp(reminder.day, 1, 28)) · \(time)"
        case .stockReview:
            return "كل \(weekdayName(reminder.weekday)) · \(time)"
        case .free:
            return reminder.once ? "مرة واحدة · \(time)" : "كل يوم · \(time)"
        }
    }

    private static func clamp(_ value: Int, _ low: Int, _ high: Int) -> Int {
        min(max(value, low), high)
    }
}
