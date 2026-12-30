import Foundation
import UIKit

/// كشف حساب الميس: the blocks of the web app's statement, in its order and its words. The paper
/// itself is drawn by StatementPaper; this decides what goes on it.
enum StatementDocument {

    /// What the page needs that is not arithmetic: who issued it and when, and — for a month that
    /// is already closed — the period line and the two approvers.
    struct Meta {
        let issuer: String
        let issued: String
        var period: String? = nil
        var signed: String? = nil
    }

    /// «17/12/2026 08:17 ص» — the date and the time of day, the way the web prints a stamp.
    static func stamp(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        // أرقام لاتينية وأسماء عربية: قرار طاهر إن المعروض لاتيني، والـlocale لوحده بيطلّع ٠-٩
        formatter.locale = Locale(identifier: "ar_EG@numbers=latn")
        formatter.dateFormat = "dd/MM/yyyy hh:mm a"
        return formatter.string(from: date)
    }

    /// A stored yyyy-MM-dd as the sheet prints it: dd/MM/yyyy.
    static func day(_ value: String) -> String {
        let parts = value.split(separator: "-")
        guard parts.count == 3 else { return value }
        return "\(parts[2])/\(parts[1])/\(parts[0])"
    }

    /// A stored millisecond stamp as a time of day, and nothing at all when there is no stamp.
    /// A sheet that says «وقت مش مسجل» under every date reads as a broken export; the line is left
    /// out instead of announcing what is missing.
    static func clock(_ millis: Double?) -> String {
        guard let millis else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_EG@numbers=latn")
        formatter.dateFormat = "hh:mm a"
        return formatter.string(from: Date(timeIntervalSince1970: millis / 1000))
    }

    // MARK: - the blocks

    static func blocks(doc: BattalionData, row: AccountRow, name: String,
                       meta: Meta) -> [StatementPaper.Block] {
        var out: [StatementPaper.Block] = []
        out.append(.h1("كشف حساب الميس، " + name))
        // no issuer on the record: the line says what it is, not that a name is missing
        let issuedBy = meta.issuer.isEmpty ? "مسؤول الميس" : "أصدره: " + meta.issuer + " (مسؤول الميس)"
        out.append(.strip("تاريخ ووقت الإصدار: " + meta.issued, issuedBy))
        if let period = meta.period { out.append(.note(period)) }
        if let signed = meta.signed { out.append(.greenNote(signed)) }

        // the meals he is charged for: the ones he ate, and the ones he put a guest on even if he
        // was not at the table. His account carries that charge (BalanceEngine adds the guest's
        // cost to the host), so the paper has to show a row for it or its column stops short of
        // what he owes.
        let his = doc.meals.filter { meal in
            meal.eaters.contains(row.officerID) || hosts(meal, officerID: row.officerID)
        }
            .sorted { $0.date < $1.date }
        out.append(.h2("الوجبات المحسوبة عليه (\(his.count))"))
        out.append(.table(mealsTable(his, officerID: row.officerID, total: row.own)))

        out.append(.h2("النثريات (غاز، توابل، صابون...)"))
        out.append(.table(incidentalsTable(doc: doc, row: row, meals: his, officerID: row.officerID)))

        out.append(.h2("الحساب"))
        out.append(.table(accountTable(row)))

        let pays = doc.pays.filter { $0.officer == row.officerID }
        if !pays.isEmpty {
            out.append(.h2("الدفعات"))
            out.append(.table(paymentsTable(pays)))
        }
        return out
    }

    static func pdf(doc: BattalionData, row: AccountRow, name: String, meta: Meta) -> Data {
        StatementPaper.pdf(blocks(doc: doc, row: row, name: name, meta: meta))
    }

    /// A guest a man hosts is charged to him, whether or not he sat at the table.
    static func hosts(_ meal: Meal, officerID: String) -> Bool {
        !meal.sub && meal.guest?.mode == "o" && meal.guest?.host == officerID
    }

    // MARK: - the tables

    private static func mealsTable(_ meals: [Meal], officerID: String, total: Double)
        -> StatementPaper.Table {
        var rows: [StatementPaper.Row] = []
        for meal in meals {
            let share = meal.sub ? 0 : MealEngine.share(meal, for: officerID)
            // the guest he hosts is charged at the guest's own share, the figure his account is
            // charged with: the last eater takes the odd piastres, so his own share times the
            // number of guests is not that figure (320 over three portions is 106.66 and 106.68)
            let hosted = hosts(meal, officerID: officerID) ? MealEngine.guestCost(meal) : 0
            let mine = share + hosted
            var eaters: [StatementPaper.Run] = [
                StatementPaper.Run("\(meal.eaters.count)", size: StatementPaper.tableSize)
            ]
            let guests = MealEngine.guestLine(meal)
            if !guests.isEmpty {
                eaters.append(StatementPaper.Run(guests, size: StatementPaper.smallSize, grey: true))
            }
            let label = MealEngine.typeLabel(meal.t)
            let kind = meal.sub ? "مدعومة، موزعة على الكل" : MealEngine.kind(meal)
            let second = kind.isEmpty || kind == label ? label : label + " · " + kind
            var dateRuns = [StatementPaper.Run(day(meal.date))]
            let time = clock(meal.at)
            if !time.isEmpty {
                dateRuns.append(StatementPaper.Run(time, size: StatementPaper.smallSize, grey: true))
            }
            rows.append(StatementPaper.Row([
                StatementPaper.Cell(dateRuns),
                StatementPaper.Cell([
                    StatementPaper.Run(meal.name, bold: true),
                    StatementPaper.Run(second, size: StatementPaper.smallSize, grey: true)
                ]),
                StatementPaper.Cell(ingredients(meal)),
                StatementPaper.Cell(NumberText.plain(meal.total)),
                StatementPaper.Cell(eaters),
                StatementPaper.Cell([StatementPaper.Run(NumberText.plain(mine), bold: true)])
            ]))
        }
        rows.append(StatementPaper.Row([
            StatementPaper.Cell("إجمالي أكله", bold: true, span: 5),
            StatementPaper.Cell(NumberText.plain(total), bold: true)
        ], total: true))
        return StatementPaper.Table(fractions: [0.13, 0.16, 0.26, 0.14, 0.15, 0.16],
                                    header: [StatementPaper.Cell("التاريخ"),
                                             StatementPaper.Cell("الأكلة"),
                                             StatementPaper.Cell("المكونات وأسعارها"),
                                             StatementPaper.Cell("إجمالي الوجبة"),
                                             StatementPaper.Cell("عدد الآكلين"),
                                             StatementPaper.Cell("نصيبه")],
                                    rows: rows)
    }

    /// «رز 4 × 45 = 180», one ingredient per line, and «(صرف)» for what came out of the store
    /// rather than off a purchase.
    private static func ingredients(_ meal: Meal) -> [StatementPaper.Run] {
        if meal.ings.isEmpty { return [] }
        return meal.ings.map { ing in
            let qty = NumberText.plain(ing.q ?? ing.use ?? 0)
            let pieces = ing.b == "c" ? " قطعة" : ""
            if ing.s == "i" {
                return StatementPaper.Run(ing.n + " " + qty + pieces + " (صرف)",
                                          size: StatementPaper.smallSize)
            }
            let price = ing.p
            let line = (ing.q ?? ing.use ?? 0) * price
            return StatementPaper.Run(ing.n + " " + qty + pieces + " × " + NumberText.plain(price)
                                      + " = " + NumberText.plain(line),
                                      size: StatementPaper.smallSize)
        }
    }

    private static func incidentalsTable(doc: BattalionData, row: AccountRow,
                                         meals: [Meal], officerID: String) -> StatementPaper.Table {
        var rows: [StatementPaper.Row] = []
        let items = BalanceEngine.miscRows(doc).filter { $0.usedValue > 0.001 }
        for item in items {
            let used = item.available - item.remaining
            rows.append(StatementPaper.Row([
                StatementPaper.Cell(item.item),
                StatementPaper.Cell(NumberText.plain(used) + " " + item.unit),
                StatementPaper.Cell(NumberText.plain(item.usedValue))
            ]))
        }
        let waste = BalanceEngine.wasteDistributed(doc)
        if waste > 0.005 {
            rows.append(StatementPaper.Row([
                StatementPaper.Cell("هالك/تالف موزّع", span: 2),
                StatementPaper.Cell(NumberText.plain(waste))
            ]))
        }
        let miscUsed = BalanceEngine.miscUsed(doc)
        let total = miscUsed + waste
        rows.append(StatementPaper.Row([
            StatementPaper.Cell("نثريات الشهر " + NumberText.plain(total) + ": "
                                + NumberText.plain(miscUsed) + " بالتساوي على الضباط + "
                                + NumberText.plain(waste) + " على الوجبات", bold: true, span: 2),
            StatementPaper.Cell(NumberText.plain(total), bold: true)
        ], total: true))

        var gasMine = 0.0
        var gasMeals = 0
        for meal in meals {
            let share = (meal.gasShares).filter { $0.id == officerID }.reduce(0.0) { $0 + $1.cents } / 100
            if share > 0.005 { gasMine += share; gasMeals += 1 }
        }
        if gasMine > 0.004 {
            rows.append(StatementPaper.Row([
                StatementPaper.Cell("غاز الأنبوبة"),
                StatementPaper.Cell("\(gasMeals) وجبة"),
                StatementPaper.Cell(NumberText.plain(gasMine))
            ]))
        }
        let shareLabel = gasMine > 0.004
            ? "نصيبه من النثريات + غاز " + NumberText.plain(gasMine)
            : "نصيبه من النثريات"
        rows.append(StatementPaper.Row([
            StatementPaper.Cell(shareLabel, bold: true, span: 2),
            StatementPaper.Cell(NumberText.plain(row.nc), bold: true)
        ], total: true))

        return StatementPaper.Table(fractions: [0.46, 0.30, 0.24],
                                    header: [StatementPaper.Cell("الصنف"),
                                             StatementPaper.Cell("المستهلك"),
                                             StatementPaper.Cell("القيمة")],
                                    rows: rows)
    }

    private static func accountTable(_ row: AccountRow) -> StatementPaper.Table {
        var rows: [StatementPaper.Row] = [
            StatementPaper.Row([StatementPaper.Cell("أكله"),
                                StatementPaper.Cell(NumberText.plain(row.own))]),
            StatementPaper.Row([StatementPaper.Cell("نثرياته"),
                                StatementPaper.Cell(NumberText.plain(row.nc))])
        ]
        let subsidised = row.share - row.nc
        if subsidised > 0.005 || subsidised < -0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("أكل مدعوم موزع"),
                                            StatementPaper.Cell(NumberText.plain(subsidised))]))
        }
        rows.append(StatementPaper.Row([StatementPaper.Cell("مرحّل من قبل"),
                                        StatementPaper.Cell(NumberText.plain(row.opening))]))
        rows.append(StatementPaper.Row([StatementPaper.Cell("الإجمالي", bold: true),
                                        StatementPaper.Cell(NumberText.plain(row.total), bold: true)],
                                       total: true))
        rows.append(StatementPaper.Row([StatementPaper.Cell("المدفوع"),
                                        StatementPaper.Cell(NumberText.plain(row.paid))]))
        // what he paid of his أساسي comes off the same account: «المتبقي» is his total less what
        // he paid and less that fee, and without the line the table stopped short of its own last
        // row by exactly that figure
        if row.feePaid > 0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("أساسي الميس المدفوع (يخصم)"),
                                            StatementPaper.Cell(NumberText.plain(row.feePaid))]))
        }
        // اللي رجع له وقت ما تصفيته اتدفعت: نصيب من نفس الحساب، وبدون سطره الورق بيقف عن
        // «المتبقي» بفرق المبلغ ده — والضابط بيوازن صفوفه مع آخر سطر. نفس اسم الشاشة بالحرف.
        if row.takenBack > 0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("اللي أخده وقت التصفية"),
                                            StatementPaper.Cell(NumberText.plain(row.takenBack))]))
        }
        rows.append(StatementPaper.Row([StatementPaper.Cell("المتبقي", bold: true),
                                        standingCell(row)], total: true))
        return StatementPaper.Table(fractions: [0.5, 0.5], header: nil, rows: rows)
    }

    /// «عليه 633.75» in red, «له 70» in green, or «خالص».
    private static func standingCell(_ row: AccountRow) -> StatementPaper.Cell {
        if row.standing > 0.005 {
            return StatementPaper.Cell([StatementPaper.Run("عليه " + NumberText.plain(row.standing),
                                                           bold: true, color: StatementPaper.owed)])
        }
        if row.standing < -0.005 {
            return StatementPaper.Cell([StatementPaper.Run("له " + NumberText.plain(-row.standing),
                                                           bold: true, color: StatementPaper.credit)])
        }
        return StatementPaper.Cell([StatementPaper.Run("خالص", bold: true)])
    }

    private static func paymentsTable(_ pays: [Payment]) -> StatementPaper.Table {
        let rows = pays.map { pay in
            var runs = [StatementPaper.Run(day(pay.d))]
            let time = clock(pay.at)
            if !time.isEmpty {
                runs.append(StatementPaper.Run(time, size: StatementPaper.smallSize, grey: true))
            }
            return StatementPaper.Row([
                StatementPaper.Cell(runs),
                StatementPaper.Cell(NumberText.plain(pay.amount))
            ])
        }
        return StatementPaper.Table(fractions: [0.6, 0.4],
                                    header: [StatementPaper.Cell("التاريخ"),
                                             StatementPaper.Cell("المبلغ")],
                                    rows: rows)
    }
}
