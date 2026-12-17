import Foundation

/// «داخل الميس من يوم»: the day an officer joined the mess, and the only place the app answers
/// "how much of this period was he here for". The meal base, his share of the monthly-average
/// pools and the settle sheet all read it from here, so no two screens can count his days
/// differently.
///
/// A man with no date on him was there from the start of the period: that is what every document
/// written before this field means, and it keeps an old month reading exactly as it did.
enum JoinDate {

    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// The period's first day, or nil when the document has no start date.
    static func start(_ doc: BattalionData) -> Date? {
        doc.perStart.isEmpty ? nil : iso.date(from: doc.perStart)
    }

    /// How many days the period has: the days of the month it starts in. Zero when unknown.
    static func periodDays(_ doc: BattalionData) -> Double {
        guard let start = start(doc),
              let range = Calendar.current.range(of: .day, in: .month, for: start)
        else { return 0 }
        return Double(range.count)
    }

    /// The days he served inside the period: from the day he joined to its end. A man who joined
    /// before the period, or has no date at all, served all of it.
    static func servedDays(_ doc: BattalionData, _ officer: Officer) -> Double {
        let total = periodDays(doc)
        guard total > 0, let first = start(doc) else { return 0 }
        guard let joined = iso.date(from: officer.from), joined > first else { return total }
        let calendar = Calendar.current
        let before = Double(calendar.dateComponents([.day],
                                                    from: calendar.startOfDay(for: first),
                                                    to: calendar.startOfDay(for: joined)).day ?? 0)
        return min(max(total - before, 0), total)
    }

    /// His part of the period as a fraction: 1 for a man who was there all month.
    static func weight(_ doc: BattalionData, _ officer: Officer) -> Double {
        let total = periodDays(doc)
        guard total > 0 else { return 1 }
        return min(max(servedDays(doc, officer) / total, 0), 1)
    }

    /// Whether he was in the mess on that day — what the meal base asks before it seats him.
    /// A date that is not a date cannot answer, so an empty one counts as joined.
    static func joined(_ officer: Officer, by day: String) -> Bool {
        officer.from.isEmpty || day >= officer.from
    }
}
