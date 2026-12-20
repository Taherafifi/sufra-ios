import Foundation

/// What الرئيسية shows, worked out from the same engines the other screens use.
/// Nothing here is a new calculation: cash, accounts, debts, stock, meals and the
/// audit checks all come from the functions the rest of the app already calls.
struct HomeSnapshot {
    let cash: Double
    let owedByOfficers: Double
    let supplierDebt: Double
    let stockValue: Double
    let mealsCount: Int
    /// food cost only, the money split between people
    let mealsCost: Double
    /// gas charged to meals, kept apart from the per-portion figure
    let mealsGas: Double
    /// His share of the incidentals: what was consumed over the men on the roll (acc().rate).
    /// Not a price of a meal — النثريات prints that one, consumed over the meals logged.
    let rate: Double
    let officerCount: Int
    let today: String
    let todayMeals: [Meal]
    /// audit findings the app can compute, split by severity
    let badCount: Int
    let noteCount: Int
    let undoLabel: String
    let canUndo: Bool
}

enum HomeEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func snapshot(_ doc: BattalionData, today: String, raw: [String: Any]) -> HomeSnapshot {
        let stock = StockEngine.compute(doc)
        let accounts = BalanceEngine.accounts(doc)
        let debts = BalanceEngine.debts(doc)
        // the review's own list, not the audit's: the home row is a door to المراقبة, and a number
        // that does not match the screen it opens is the bug this replaced
        let review = MonitorEngine.findings(doc, today: today)
        let meals = MealEngine.summary(doc)

        return HomeSnapshot(
            cash: rd(FinanceEngine.cash(doc)),
            // his standing figure, the one التحصيل collects on: the gross balance counted the fee a
            // man had already paid as money he still owes
            owedByOfficers: rd(accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) }),
            supplierDebt: rd(debts.values.reduce(0.0) { $0 + max(0, $1) }),
            stockValue: rd(stock.totalValue),
            mealsCount: meals.count,
            mealsCost: rd(meals.cost),
            mealsGas: rd(meals.gas),
            rate: rd(accounts.rate),
            officerCount: doc.officers.count,
            today: today,
            todayMeals: doc.meals.filter { $0.date == today },
            badCount: review.filter { $0.severity == "bad" }.count,
            noteCount: review.filter { $0.severity != "bad" }.count,
            undoLabel: UndoStack.labels(raw).last ?? "",
            canUndo: !UndoStack.isEmpty(raw)
        )
    }

    /// Which meal of the day is still unrecorded, the way the web app picks the
    /// segment to open on.
    static func nextMealType(_ doc: BattalionData, today: String) -> String {
        let recorded = Set(doc.meals.filter { $0.date == today }.map { $0.t })
        return MealEngine.types.first { !recorded.contains($0) } ?? "l"
    }

    static func mealOfType(_ doc: BattalionData, today: String, type: String) -> Meal? {
        doc.meals.first { $0.date == today && $0.t == type }
    }

    /// «النهارده · الأحد ١٥ ديسمبر»
    static func dayHeading(_ today: String, calendar: Calendar = HomeEngine.bookCalendar) -> String {
        "النهارده · " + dayLabel(today, calendar: calendar)
    }

    /// The book's own calendar: Gregorian, on Cairo's day (decision 4). A device set to a Hijri
    /// calendar must not relabel a day the books stored.
    static var bookCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = BooksTime.zone
        return c
    }

    /// Latin digits everywhere a number is printed (decision 1): the weekday and month names stay
    /// Arabic, the figures do not.
    static func latinDigits(_ text: String) -> String {
        String(text.map { ch in
            guard ch >= "\u{0660}", ch <= "\u{0669}", let d = ch.wholeNumberValue else { return ch }
            return Character(String(d))
        })
    }

    /// A day as the app prints it: «الأحد ١٥ ديسمبر», the way the web's fmtDay writes it. A day it
    /// cannot read comes back as the text it was given when that text says something, so a legacy
    /// typed date stays visible instead of disappearing — and as «من غير تاريخ» when there is
    /// nothing to show at all, so a date row never renders blank.
    static func dayLabel(_ today: String, calendar: Calendar = HomeEngine.bookCalendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = BooksTime.zone
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: today) else {
            let text = today.trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? "من غير تاريخ" : text
        }
        let show = DateFormatter()
        show.locale = Locale(identifier: "ar_EG")
        show.calendar = calendar
        show.timeZone = BooksTime.zone
        show.dateFormat = "EEEE d MMMM"
        return latinDigits(show.string(from: date))
    }

    /// Everything the web app's الرئيسية has that this app cannot fill in yet.
    /// Listed on the screen instead of showing a made-up number.
    static let notPorted = [
        "النسخة الاحتياطية",
        "سلة المحذوفات",
        "المراجع",
        "تحصيل جماعي",
        "دفتر الخزنة",
        "قفل الشهر"
    ]
}

/// «الحضور المتوقع»: who is expected at a meal on a day, and how many guests.
///
/// Two rules, in this order, the same order the web uses:
/// 1. a list written for that date and meal by hand wins over everything;
/// 2. otherwise it is every officer who was in the mess that day, is not on leave, and whose meal
///    pattern does not exclude this meal (`pat[meal] == false` excludes it; a missing entry does
///    not). «In the mess that day» is «داخل الميس من يوم»: a man who joined on the 15th is not
///    seated at the meals before it, so the meal base counts from his day, not from the 1st.
enum AttendanceEngine {

    /// The key a saved list is filed under: the date and the meal, joined with a bar.
    static func key(_ date: String, _ type: String) -> String { date + "|" + type }

    /// On leave that day. Dates are ISO strings, so the day-to-day comparison is a string one.
    static func onLeave(_ doc: BattalionData, _ officerID: String, _ date: String) -> Bool {
        doc.leaves.contains {
            $0.officer == officerID && !$0.from.isEmpty && !$0.to.isEmpty
                && $0.from <= date && date <= $0.to
        }
    }

    /// The men whose leave covers that day.
    static func away(_ doc: BattalionData, _ date: String) -> [Officer] {
        doc.officers.filter { onLeave(doc, $0.id, date) }
    }

    /// The officers expected at a meal.
    static func expected(_ doc: BattalionData, _ date: String, _ type: String) -> [String] {
        if let saved = doc.attendance[key(date, type)] { return saved.eaters }
        return doc.officers
            .filter { JoinDate.joined($0, by: date) && !onLeave(doc, $0.id, date) && $0.pat[type] != false }
            .map { $0.id }
    }

    /// The guests expected at a meal. Only a written list carries a guest count.
    static func guests(_ doc: BattalionData, _ date: String, _ type: String) -> Double {
        doc.attendance[key(date, type)]?.guests ?? 0
    }
}
