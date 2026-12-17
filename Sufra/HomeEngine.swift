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
    /// price of one portion from the indirect costs (acc().rate)
    let rate: Double
    let officerCount: Int
    let today: String
    let todayMeals: [Meal]
    /// audit findings the app can compute, split by severity
    let badCount: Int
    let noteCount: Int
    /// stock and price warnings
    let alerts: [String]
    let undoLabel: String
    let canUndo: Bool
}

enum HomeEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func snapshot(_ doc: BattalionData, today: String, raw: [String: Any]) -> HomeSnapshot {
        let stock = StockEngine.compute(doc)
        let accounts = BalanceEngine.accounts(doc)
        let debts = BalanceEngine.debts(doc)
        let audit = AuditEngine.findings(doc, today: today)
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
            badCount: audit.filter { $0.severity == "bad" }.count,
            noteCount: audit.filter { $0.severity != "bad" }.count,
            alerts: alerts(doc),
            undoLabel: UndoStack.labels(raw).last ?? "",
            canUndo: !UndoStack.isEmpty(raw)
        )
    }

    /// The two stock and price warnings this app can work out on its own:
    /// an item gone negative, and a price that jumped more than 10% between two
    /// purchases of the same item. The web app has more alert kinds.
    static func alerts(_ doc: BattalionData) -> [String] {
        var out: [String] = []

        for line in StockEngine.compute(doc).lines where line.qty < -1e-6 {
            out.append("رصيد \(line.name) سالب (\(NumberText.plain(line.qty)) \(line.unit)): اتصرف أكتر من اللي اتسجل")
        }

        for row in PurchasesEngine.priceHistory(doc) where row.points.count >= 2 {
            let previous = row.points[row.points.count - 2].unitPrice
            let last = row.points[row.points.count - 1].unitPrice
            if previous > 0 && last / previous > 1.1 {
                let pct = Int(((last / previous) - 1) * 100)
                out.append("سعر \(row.item) زاد من \(NumberText.plain(previous)) لـ \(NumberText.plain(last)) (+\(pct)%)")
            }
        }

        return out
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
    static func dayHeading(_ today: String, calendar: Calendar = .current) -> String {
        "النهارده · " + dayLabel(today, calendar: calendar)
    }

    /// «الأحد ١٥ ديسمبر», the day on its own, as the web's fmtDay writes it.
    static func dayLabel(_ today: String, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_EG")
        f.calendar = calendar
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: today) else { return today }
        let show = DateFormatter()
        show.locale = Locale(identifier: "ar_EG")
        show.calendar = calendar
        show.dateFormat = "EEEE d MMMM"
        return show.string(from: date)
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
/// 2. otherwise it is every officer who is not on leave that day and whose meal pattern
///    does not exclude this meal (`pat[meal] == false` excludes it; a missing entry does not).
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
            .filter { !onLeave(doc, $0.id, date) && $0.pat[type] != false }
            .map { $0.id }
    }

    /// The guests expected at a meal. Only a written list carries a guest count.
    static func guests(_ doc: BattalionData, _ date: String, _ type: String) -> Double {
        doc.attendance[key(date, type)]?.guests ?? 0
    }
}
