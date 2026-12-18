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
    /// The kinds of change the log can be filtered by. The kind is read from the sentence the writer
    /// left: every write in the app starts with its own verb, so the log's own text is the only
    /// classification the document carries.
    struct Kind {
        let id: String
        let label: String
        let prefixes: [String]
    }

    static let kinds: [Kind] = [
        Kind(id: "buy", label: "مشتريات", prefixes: ["تسجيل مشتريات", "حذف مشتريات", "تعديل مشتريات"]),
        Kind(id: "spend", label: "مصاريف", prefixes: ["سداد", "مصروف"]),
        Kind(id: "collect", label: "تحصيل", prefixes: ["تحصيل", "دفعة"]),
        Kind(id: "meal", label: "وجبات", prefixes: ["وجبة", "تسجيل وجبة", "حذف وجبة", "تعديل وجبة"]),
        Kind(id: "issue", label: "صرف", prefixes: ["صرف", "تسجيل صرف", "حذف صرف"]),
        Kind(id: "custody", label: "عهد وتسليم", prefixes: ["عهدة", "تسليم", "رجوع عهدة"]),
        Kind(id: "settle", label: "تصفية", prefixes: ["تصفية"]),
        Kind(id: "opening", label: "بداية الحساب", prefixes: ["بداية الحساب", "رصيد البداية", "فتح الحساب"]),
        Kind(id: "misc", label: "نثريات", prefixes: ["نثريات", "تحديث متبقي"])
    ]

    /// Which kind a log line belongs to, from the verb it starts with. «other» is its own answer
    /// rather than a guess, and the menu has no entry for it: a line nobody classified still shows
    /// under «الكل».
    static func kindID(of text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for kind in kinds {
            for prefix in kind.prefixes where trimmed.hasPrefix(prefix) { return kind.id }
        }
        return "other"
    }

    static func days(_ doc: BattalionData, author: String? = nil, kind: String? = nil, today: Date,
                     calendar: Calendar = .current) -> [LogDay] {
        var order: [Date] = []
        var byDay: [Date: [LogEntry]] = [:]
        for entry in entries(doc) {
            if let author, entry.author != author { continue }
            if let kind, kindID(of: entry.text) != kind { continue }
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

    /// ذاكرة السجل: التجميع والفرز بيتحسبوا على السجل كله، والشاشة كانت بتعيدهم في كل رسمة —
    /// والسجل بيوصل ٦٠٠ سطر، فكل تمرير أو تغيير حالة كان بيعيد الشغل كله.
    ///
    /// `DaysCache` بترجّع آخر نتيجة طول ما المستند والفلتر واليوم ما اتغيّروش. المفتاح بيشيل
    /// عدد السطور وآخر وقت، لأن السجل بيزيد من الآخر وبس، واليوم داخل المفتاح عشان «اليوم»
    /// و«أمس» ما يفضلوش على حالهم بعد نص الليل.
    final class DaysCache {
        private var key: String = ""
        private var stored: [LogDay] = []
        /// عدد المرات اللي التجميع اتحسب فيها فعلاً.
        private(set) var builds = 0

        func days(_ doc: BattalionData, author: String? = nil, kind: String? = nil,
                  today: Date = Date(), calendar: Calendar = .current) -> [LogDay] {
            let day = Int(calendar.startOfDay(for: today).timeIntervalSince1970)
            let k = "\(doc.log.count)|\(doc.log.last?.t ?? 0)|\(kind ?? "*")|\(author ?? "*")|\(day)"
            if k == key { return stored }
            key = k
            builds += 1
            stored = LogEngine.days(doc, author: author, kind: kind, today: today, calendar: calendar)
            return stored
        }
    }

    /// ١٣٩ — سطر الفراغ. كان بيقول «مفيش تعديلات للشخص ده» والفلتر على التصنيف، فالنص كان
    /// بيوصف فلتر مش موجود. بقى بيسمّي الفلتر الشغال فعلًا، ولو مفيش فلتر بيقول كده.
    static func emptyLine(hasAny: Bool, author: String?, kindLabel: String?) -> String {
        guard hasAny else { return "لسه مفيش تعديلات اتسجلت." }
        let who = (author?.isEmpty == false) ? "لـ «" + (author ?? "") + "»" : ""
        let what = (kindLabel?.isEmpty == false && kindLabel != "الكل")
            ? "في تصنيف «" + (kindLabel ?? "") + "»" : ""
        switch (who.isEmpty, what.isEmpty) {
        case (true, true): return "مفيش تعديلات في الفلتر ده."
        case (false, true): return "مفيش تعديلات " + who + "."
        case (true, false): return "مفيش تعديلات " + what + "."
        default: return "مفيش تعديلات " + who + " " + what + "."
        }
    }
}
