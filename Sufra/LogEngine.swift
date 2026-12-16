import Foundation

/// One change log line ready for the screen.
struct LogEntry {
    let text: String
    let author: String
    let date: Date
    /// newest first, so the original position breaks ties
    let order: Int
}

struct LogDay {
    let label: String
    let entries: [LogEntry]
}

/// Port of the web app's vchanges(): read-only change log, newest first,
/// grouped by day, filterable by the person who made the change.
enum LogEngine {

    static let unknownAuthor = "بدون اسم"

    private static func parse(_ items: [LogItem]) -> [LogEntry] {
        items.enumerated().compactMap { index, item in
            let text = item.a.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, item.t > 0 else { return nil }
            let date = Date(timeIntervalSince1970: item.t / 1000)
            return LogEntry(text: text,
                            author: item.u.trimmingCharacters(in: .whitespaces),
                            date: date,
                            order: index)
        }
        .sorted { a, b in
            if a.date != b.date { return a.date > b.date }
            return a.order > b.order
        }
    }

    static func entries(_ doc: BattalionData) -> [LogEntry] {
        parse(doc.log)
    }

    /// Everyone whose name can appear in the filter: the officers, then the
    /// authors actually written in the log.
    static func authors(_ doc: BattalionData) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for name in doc.officers.map({ $0.name.trimmingCharacters(in: .whitespaces) }) where !name.isEmpty {
            if seen.insert(name).inserted { out.append(name) }
        }
        for e in entries(doc) where !e.author.isEmpty {
            if seen.insert(e.author).inserted { out.append(e.author) }
        }
        return out.sorted()
    }

    static func dayLabel(_ date: Date, today: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_EG")
        f.calendar = calendar
        if calendar.isDate(date, inSameDayAs: today) { return "اليوم" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "أمس"
        }
        f.dateFormat = calendar.component(.year, from: date) == calendar.component(.year, from: today)
            ? "EEEE d MMMM" : "EEEE d MMMM yyyy"
        return f.string(from: date)
    }

    static func timeLabel(_ date: Date, timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    /// Groups the log by day, newest day first, optionally only one author.
    static func days(_ doc: BattalionData, author: String?, today: Date,
                     calendar: Calendar = .current) -> [LogDay] {
        var order: [Date] = []
        var byDay: [Date: [LogEntry]] = [:]
        for entry in entries(doc) {
            if let author, entry.author != author { continue }
            let day = calendar.startOfDay(for: entry.date)
            if byDay[day] == nil { order.append(day) }
            byDay[day, default: []].append(entry)
        }
        return order
            .sorted(by: >)
            .map { day in
                LogDay(label: dayLabel(day, today: today, calendar: calendar),
                       entries: byDay[day] ?? [])
            }
    }

    static func displayAuthor(_ author: String) -> String {
        author.isEmpty ? unknownAuthor : author
    }
}
