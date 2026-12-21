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

    /// How many days the period has run: from its first day to today, both of them counted.
    ///
    /// A free period opens on the day the book was opened and closes on the day it is closed, so
    /// its length is the days it actually ran — not the calendar month's. A period that opened on
    /// the 10th and is read on the 25th ran 16 days.
    ///
    /// While the period is open the last day it has run is today in the book's own timezone
    /// (`BooksTime.today()`, Cairo), not the phone's. A closed period is never recomputed: the
    /// close folds every balance into the next period (`MonthCloseEngine.fold`) and the archive
    /// keeps the summary, so this is only ever asked about the period that is open now.
    ///
    /// Zero when the document has no start date, or when today is before it. The callers then fall
    /// back to a full share, which is what a document written before this rule means.
    static func periodDays(_ doc: BattalionData, today: String = BooksTime.today()) -> Double {
        guard let start = start(doc), let end = iso.date(from: today) else { return 0 }
        let calendar = Calendar.current
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: end)
        guard to >= from else { return 0 }
        return Double((calendar.dateComponents([.day], from: from, to: to).day ?? 0) + 1)
    }

    /// The days he served inside the period: from the day he joined to its end. A man who joined
    /// before the period, or has no date at all, served all of it.
    static func servedDays(_ doc: BattalionData, _ officer: Officer,
                           today: String = BooksTime.today()) -> Double {
        let total = periodDays(doc, today: today)
        guard total > 0, let first = start(doc) else { return 0 }
        guard let joined = iso.date(from: officer.from), joined > first else { return total }
        let calendar = Calendar.current
        let before = Double(calendar.dateComponents([.day],
                                                    from: calendar.startOfDay(for: first),
                                                    to: calendar.startOfDay(for: joined)).day ?? 0)
        return min(max(total - before, 0), total)
    }

    /// His part of the period as a fraction: 1 for a man who was there all month.
    static func weight(_ doc: BattalionData, _ officer: Officer,
                       today: String = BooksTime.today()) -> Double {
        let total = periodDays(doc, today: today)
        guard total > 0 else { return 1 }
        return min(max(servedDays(doc, officer, today: today) / total, 0), 1)
    }

    /// Whether he was in the mess on that day — what the meal base asks before it seats him.
    /// A date that is not a date cannot answer, so an empty one counts as joined.
    static func joined(_ officer: Officer, by day: String) -> Bool {
        officer.from.isEmpty || day >= officer.from
    }
}
