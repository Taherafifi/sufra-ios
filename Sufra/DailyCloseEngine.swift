import Foundation

/// قفل اليوم: the arithmetic behind «تقفيل اليوم», out of the screen and out of the model, so it can
/// be tested without a session, a server or a view.
///
/// The rules are the ones the screen already had, moved as they are: the drawer is compared with the
/// ledger, a difference worth writing has to be allocated before the day is recorded, the allocation
/// is written as custody rows (one per man, the odd piastre included), and a day has one record that
/// is replaced rather than added to. Nothing here reads the app: it takes the document, the day, the
/// count and the allocation, and answers either the rows to write or the sentence that refuses.
///
/// ٢٤٨ مرحلة (أ): this is the tested copy. `AppModel.closeDay` still runs its own copy of the same
/// arithmetic until phase (ب) turns it into a thin caller, so any change to that arithmetic has to
/// land here as well, or the tests will be guarding a copy that does not run.
enum DailyCloseEngine {

    /// The refusal, carrying the sentence the screen shows.
    struct Refusal: Error {
        let why: String
    }

    struct Plan {
        /// the day's rows, with this day's record replaced or added at the front
        let days: [[String: Any]]
        /// the drawer's rows, with this close's shortage or surplus appended
        let custodies: [[String: Any]]
        /// the count to record, when one was taken
        let count: Double?
        /// the line the log gets, empty when nothing was allocated
        let log: String
        /// the record written for this day
        let record: [String: Any]
    }

    // MARK: - التوزيع كنصوص

    /// What the allocation block holds, as a number.
    ///
    /// The block is text because the manager types into it, and it is filled with `Theme.number`,
    /// which groups thousands with a comma («31,815»). Reading that with `Double` answers `nil`,
    /// so every share of a thousand or more counted as zero: the remaining never reached zero,
    /// «اقفل اليوم» stayed disabled, and a day off by more than a thousand could not be closed
    /// from that screen at all (run #298: 63,629 left unallocated with the split already pressed).
    /// One reader, the same one the close itself uses on the way to `plan`.
    static func allocationTotal(_ allocation: [String: String]) -> Double {
        allocation.values.reduce(0.0) { $0 + (NumberField.read($1).value ?? 0) }
    }

    /// What is still not on anybody: the gap less what the block holds.
    static func remaining(deficit: Double, allocation: [String: String]) -> Double {
        ((abs(deficit) - allocationTotal(allocation)) * 100).rounded() / 100
    }

    /// The rule the «اقفل اليوم» button is disabled by, out of the screen so it can be tested.
    static func allowsClose(deficit: Double, allocation: [String: String]) -> Bool {
        abs(remaining(deficit: deficit, allocation: allocation)) < 0.005
    }

    /// The plan, or the sentence that refuses it. `who` is the name that goes on the record and on
    /// the custody rows, and `now` is the instant the close is taken, so the same document with the
    /// same count always produces the same rows.
    static func plan(doc: BattalionData, raw: [String: Any], today: String, who: String,
                     count: Double?, allocation: [String: Double], stockValue: Double,
                     now: Double) -> Result<Plan, Refusal> {
        func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

        let lines = FinanceEngine.dayLines(doc, today: today, day: today)
        let before = BalanceEngine.recon(doc, stockValue: stockValue)
        let cashAtClose = FinanceEngine.cash(doc)
        let exp = rd(before.expectedCash)
        let dg = count.map { rd($0 - exp) }

        // A gap the drawer is off by has to be on somebody before the day is written: an allocation
        // that does not reach it, or one that names nobody, leaves the shortage on no account.
        var rows: [(who: String, a: Double)] = []
        if let dg, abs(dg) >= BalanceEngine.countSlack {
            let allocated = allocation.values.reduce(0.0, +)
            guard abs(abs(dg) - allocated) <= 0.005 else {
                return .failure(Refusal(why: "التوزيع مش مظبوط — الباقي "
                                        + NumberText.plain(abs(abs(dg) - allocated)) + " جنيه لازم يتوزّع"))
            }
            for (name, amount) in allocation where amount > 0.005 {
                let man = name == "الميس" ? who : name
                rows.append((who: man, a: rd(amount)))
            }
            guard !rows.isEmpty else { return .failure(Refusal(why: "وزّع العجز على حد الأول")) }
        }

        var days = raw["days"] as? [[String: Any]] ?? []
        var custodies = raw["cl"] as? [[String: Any]] ?? []

        // A gap is written only for what the drawer is still off by: this screen and التقفيل both
        // compare the count against the drawer as it stands, so the same gap recorded twice — in
        // either order, from either screen — leaves one row and one amount, and no close deletes a
        // shortage it did not write.
        var after = doc
        if let dg, !rows.isEmpty {
            let short = dg < 0
            for r in rows {
                let row: [String: Any] = [
                    "id": UUID().uuidString,
                    "k": short ? "adv" : "ret",
                    "who": r.who,
                    "a": r.a,
                    "d": today,
                    "at": now,
                    "by": who,
                    "note": (short ? "عجز" : "زيادة") + " عدّ الخزنة",
                    "p": doc.per,
                    "sg": today
                ]
                custodies.append(row)
                after.custodies.append(Custody(id: row["id"] as? String ?? UUID().uuidString,
                                               kind: short ? "adv" : "ret",
                                               who: r.who,
                                               to: "",
                                               amount: r.a,
                                               d: today,
                                               per: doc.per,
                                               at: now,
                                               by: who,
                                               note: (short ? "عجز" : "زيادة") + " عدّ الخزنة",
                                               sg: today))
            }
        }

        // the web app works the gap out after the allocation is in place
        let sides = BalanceEngine.sides(after, stockValue: stockValue, counted: count)
        let sysDiff = BalanceEngine.recon(after, stockValue: stockValue).systemDiff

        let rec: [String: Any] = [
            "d": today,
            "at": now,
            "inn": lines.inn,
            "out": lines.out,
            "net": lines.net,
            "cash": rd(cashAtClose),
            "gap": rd(sides.gap),
            "n": lines.rows.count,
            "cnt": (count.map { rd($0) as Any }) ?? NSNull(),
            "exp": exp,
            "dg": (dg.map { rd($0) as Any }) ?? NSNull(),
            "by": who,
            "sgs": rows.isEmpty ? (NSNull() as Any) : (rows.map { ["who": $0.who, "a": $0.a] as [String: Any] } as Any),
            "sys": sysDiff
        ]
        if let idx = days.firstIndex(where: { ($0["d"] as? String) == today }) {
            days[idx] = rec
        } else {
            days.insert(rec, at: 0)
        }
        if days.count > 120 { days = Array(days.prefix(120)) }

        var log = ""
        if let dg, !rows.isEmpty {
            let what = dg < 0 ? "عجز" : "زيادة"
            let spread = rows.map { $0.who + " " + NumberText.plain($0.a) }.joined(separator: " · ")
            log = what + " عدّ الخزنة " + NumberText.plain(abs(dg)) + " جنيه — اتوزّع: " + spread
        }

        return .success(Plan(days: days,
                             custodies: custodies,
                             count: count.map { rd($0) },
                             log: log,
                             record: rec))
    }
}
