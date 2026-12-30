import Foundation

/// The month close: the month is folded into the next period, the way the web app's
/// closeMonth (index.html:1761) folds it. Every man's balance becomes his opening balance,
/// the month's meals and payments are cleared, the stock and the incidentals that are left
/// carry into the new period, and the drawer figure becomes the opening cash.
///
/// One deliberate difference from the web. The web sets the carried balance (`ob`) to the
/// drawer cash. That is only right when the mess holds nothing but cash: it leaves the stock,
/// the incidentals, the gas, the custody and the men's unpaid balances with no counterpart on
/// the sources side, so a month closed that way shows a card that is short by their value and a
/// drawer audit out by the same amount. Here المرحّل is set to ليّا minus عليّا, the mess's own
/// money, which is what makes the two sides of the card agree and the audit read zero.
enum MonthCloseEngine {

    /// The meals marked as having used the gas of the cylinder in use that has not been spread
    /// over them yet: the web app's gasUses(gasActive()) (index.html:1157). Only the cylinder in
    /// use counts — a meal still pointing at a finished or waiting cylinder is not waiting on
    /// anything.
    ///
    /// Both sides have to carry an id. A cylinder saved before the app wrote ids, and a meal
    /// recorded before it wrote `gasCylinder`, both decode to the empty string, and comparing the
    /// two would put every such meal on the open cylinder and refuse the close with a count of
    /// meals that were never marked for gas at all.
    static func pendingGas(_ doc: BattalionData) -> [Meal] {
        guard let active = GasSource.active(doc), !active.id.isEmpty else { return [] }
        return doc.meals.filter {
            !$0.gasCylinder.isEmpty && $0.gasCylinder == active.id && $0.gasCents == nil
        }
    }

    /// Why the month cannot be closed, or nil when it can, in the web app's own words
    /// (gasCloseAllowed, index.html:1237-1241). The close screen shows this before the lock
    /// button, and the close itself refuses on it, so nothing can close the month behind the
    /// screen's back.
    static func closeProblem(_ doc: BattalionData) -> String? {
        let n = pendingGas(doc).count
        if n > 0 {
            return "في \(n) وجبة متعلّم عليها استخدام الغاز ولسه ما اتوزّعتش. وزّعها من «النثريات» الأول، وبعدها اقفل الشهر."
        }
        // a new month is a new book: his balance carries into it, so he cannot walk into it with a
        // settle that was recorded and never paid
        let open = SettleEngine.unpaid(doc)
        if !open.isEmpty {
            let names = open.map { $0.name }.joined(separator: "، ")
            return "في \(open.count) تصفية لسه ما اتدفعتش: " + names
                + ". اقفلها الأول — «اتدفع» أو «لسه» — لأن حسابه هيرحّل للشهر الجديد، ومينفعش يدخل كتاب جديد وهو مش متصفّى."
        }
        return nil
    }

    /// The document as it should be written for the new period, or nil when the month cannot be
    /// closed yet. Gas that has not been spread over the meals it was marked on is refused here:
    /// the close archives the meals and clears the cylinder, so closing over it would leave the
    /// charge on nobody and the cylinder's remainder short.
    static func fold(_ raw: [String: Any], doc: BattalionData, today: String, label: String) -> [String: Any]? {
        guard rawCloseProblem(raw, doc: doc, today: today) == nil else { return nil }
        var out = raw
        let accounts = BalanceEngine.accounts(doc)
        let stock = StockEngine.compute(doc).totalValue
        let r = BalanceEngine.recon(doc, stockValue: stock)
        let cash = rd(FinanceEngine.cash(doc))
        // Each man's opening is written to the piastre, so المرحّل is worked out from the same
        // rounded figures: carrying a figure that disagrees with what was written would leave the
        // new month a piastre or two out on every man.
        // his standing figure, not his gross balance: the fee he paid is folded into المرحّل with
        // the cash, so carrying the gross one would charge him the fee a second time next month
        let openings = accounts.rows.map { (id: $0.officerID, balance: rd($0.standing)) }
        let owedCarried = rd(openings.reduce(0.0) { $0 + $1.balance } + rd(BalanceEngine.departedOwed(doc)))
        // the suppliers, both ways: what the mess still owes them comes off, and what it has paid
        // over and above is its own money still in their hands, so it goes on. Carrying only the
        // debt made a supplier's credit vanish at the close: the 400 was in the drawer's story one
        // day and nowhere the next.
        let carried = rd(cash + r.stockValue + r.miscRemaining + r.gasRemaining
                         + r.custodyHeld + r.shortagesOwed + owedCarried
                         - r.supplierDebt - r.supplierCredit)

        // the month as it closed, kept the way the web keeps it, with the audit's findings on it:
        // the close clears the meals and the payments, so a finding that came from them cannot be
        // worked out again afterwards and has to be written down while it can still be read
        guard var months = DocRows.writable(out["months"]) else { return nil }
        months.append(monthRecord(doc, label: label, today: today))
        out["months"] = months

        // the way back: the document exactly as it is now, less any earlier copy, so a month
        // closed with a mistake in it can be opened again and put back the way it was
        var snapshot = raw
        snapshot.removeValue(forKey: "closeUndo")
        if let data = try? JSONSerialization.data(withJSONObject: snapshot),
           let text = String(data: data, encoding: .utf8) {
            out["closeUndo"] = ["at": Date().timeIntervalSince1970 * 1000,
                                "per": doc.per,
                                "label": label,
                                "st": text]
        }

        // the month's meals are archived, and the stock they drew stays drawn after they are gone
        let meals = DocRows.read(out, "meals").rows
        guard var arch = DocRows.writable(out["arch"]) else { return nil }
        for var meal in meals {
            meal["per"] = doc.per
            arch.append(meal)
        }
        out["arch"] = arch

        var used = doc.used
        // read through CarriedFigure: `as? Double` dropped a figure written as a whole number, and
        // the month's carry disappeared without anything saying so
        var usedI = CarriedFigure.map(out["usedI"])
        for meal in doc.meals {
            for ing in meal.ings where !ing.n.isEmpty {
                let qty = ing.use ?? ing.q ?? 0
                if ing.s == "i" { usedI[ing.n, default: 0] += qty } else { used[ing.n, default: 0] += qty }
            }
        }
        out["used"] = used.mapValues { rd($0) }
        out["usedI"] = usedI.mapValues { rd($0) }

        // the incidentals that are left carry, with the count that says how much is left
        var mst: [String: Any] = [:]
        var mrem: [String: Any] = [:]
        for (key, row) in BalanceEngine.miscInventory(doc) where row.remaining > 1e-9 {
            mst[key] = ["src": key.hasPrefix("i|") ? "i" : "b",
                        "item": row.item,
                        "unit": row.unit,
                        "q": rd(row.remaining),
                        "v": rd(row.remainingValue)]
            mrem[key] = rd(row.remaining)
        }
        out["mst"] = mst
        out["mrem"] = mrem

        // each man's balance becomes his opening balance, dues included
        var open = out["open"] as? [String: Any] ?? [:]
        for row in openings { open[row.id] = row.balance }
        out["open"] = open
        out["odue"] = [[String: Any]]()

        // the fee money is inside the carried balance now, so it stops counting as this period's
        // income — every row, not only the cash ones. A fee paid outside the drawer is still a fee
        // he paid, and it was already netted into his carried opening: leaving its row unfolded
        // counted the same أساسي twice, once inside المرحّل and once again as this period's payment.
        if var deps = out["deps"] as? [[String: Any]] {
            for i in deps.indices {
                deps[i]["folded"] = true
            }
            out["deps"] = deps
        }

        // the drawer, and the mess's own money carried into the new period
        out["cash0"] = cash
        out["ob"] = carried
        out["count"] = ""
        out["countD"] = ""
        out.removeValue(forKey: "countAt")
        out.removeValue(forKey: "countPer")
        out["countExp"] = ""

        // the month itself is cleared
        out["meals"] = [[String: Any]]()
        // a confirmed payment's request id outlives the row that paid it: the server still holds
        // the request, so a reconcile in the new month would write the same money a second time
        out["reqDone"] = PaymentsEngine.carriedRequestIDs(out)
        out["pays"] = [[String: Any]]()
        // the settles belong to the month that closed: the archive keeps them, the new book starts
        // with none, so «لسه» can never leak into a period it was not recorded in
        out["settle"] = [[String: Any]]()

        // his fee belongs to the month that closed: the money it stood for is inside the carried
        // balance now, so the new period starts with nothing paid and «اللي عليه» reads the truth
        // instead of crediting him a fee he paid a month ago
        if var officers = out["officers"] as? [[String: Any]] {
            for i in officers.indices { officers[i].removeValue(forKey: "dep") }
            out["officers"] = officers
        }
        out["misc"] = 0
        out["gas"] = 0
        out["gasD"] = ""
        out["per"] = doc.per + 1
        out["perStart"] = today
        out["locked"] = true
        out["wiz"] = [String: Any]()
        return out
    }

    /// Whether this document has a closed month behind it: the close writes the flag and the
    /// reopen takes it off. Nothing used to read it, so a document that had been closed could not
    /// be told from one that never was.
    static func isLocked(_ raw: [String: Any]) -> Bool {
        if let b = raw["locked"] as? Bool { return b }
        if let n = raw["locked"] as? Int { return n == 1 }
        return false
    }

    /// How many rows belong to the open period: the meals, the money that moved, and the stock that
    /// left the store. A month with none of them is not a month to close.
    /// العدّاد كله في `MonthCloseGate.activity` — مكان واحد، والوجبات والتحصيلات والسدادات فيه
    /// بتتفلتر بالفترة واليوم زي أخواتها. قبل كده كانوا بيتعدّوا **بلا فلتر**، فسطر من يوم القفل
    /// كان بيتحسب نشاط للفترة الجديدة ويبرّر قفل تاني (F-BRK-29).
    static func periodActivity(_ doc: BattalionData) -> Int {
        MonthCloseGate.activity(doc).total
    }

    /// The refusals that need the document itself and not only its numbers: the month that closed
    /// and left nothing behind it, and a drawer count that disagrees with the book. `closeProblem`
    /// is the numbers' own refusal, the gas that was never spread and the settle never paid, and it
    /// comes first because neither can be forced past.
    static func rawCloseProblem(_ raw: [String: Any], doc: BattalionData, today: String) -> String? {
        if let problem = closeProblem(doc) { return problem }
        if isLocked(raw), periodActivity(doc) == 0 {
            return "الشهر اللي قبل ده اتقفل، ومفيش حركة في الفترة الجديدة. مفيش حاجة تتقفل، والقفل هيكتب فوق النسخة اللي بترجّع الشهر اللي فات."
        }
        if CashCount.problem(raw, doc: doc, today: today) == nil, let counted = CashCount.value(raw) {
            let book = rd(FinanceEngine.cash(doc))
            let diff = rd(counted - book)
            if abs(diff) >= BalanceEngine.countSlack {
                return "العدّ في الخزنة " + NumberText.plain(counted) + " والدفتر " + NumberText.plain(book)
                    + ": الفرق " + NumberText.plain(abs(diff))
                    + " جنيه لسه مش مسجّل. سجّله من «تقفيل اليوم» الأول، وبعدها اقفل الشهر."
            }
        }
        return nil
    }

    /// A backup within six hours counts, the web app's own rule. Nothing in the app used to write
    /// the stamp this reads, so the close's backup step was red for good and could only be forced
    /// past.
    static func backupFresh(_ raw: [String: Any], now: Date = Date()) -> Bool {
        guard let at = backupAt(raw) else { return false }
        return now.timeIntervalSince1970 * 1000 - at < 6 * 3600 * 1000
    }

    /// The document with a backup taken now on it. Written when the copy has actually left the
    /// phone, so the step means a backup was taken and not that a button was pressed.
    static func withBackupStamp(_ raw: [String: Any], at millis: Double) -> [String: Any] {
        var out = raw
        out["bkAt"] = millis.rounded()
        return out
    }

    /// When the last backup this app took was, or nil when it never took one.
    static func backupAt(_ raw: [String: Any]) -> Double? {
        guard let at = figure(raw["bkAt"]), at > 0 else { return nil }
        return at
    }

    /// The meals a closed month kept. The close archives the period's meal rows under `arch`, each
    /// stamped with the period it belongs to, so the archive can show them with the same arithmetic
    /// the open period uses. Read only: this returns the rows as they were archived and writes
    /// nothing back.
    static func archivedMeals(_ raw: [String: Any], per: Double) -> [Meal] {
        DocRows.read(raw, "arch").rows.compactMap { row in
            // a row whose period cannot be read is not this period's: it is left where it is
            guard let rowPer = figure(row["per"]), abs(rowPer - per) < 0.001 else { return nil }
            guard let data = try? JSONSerialization.data(withJSONObject: row) else { return nil }
            return try? JSONDecoder().decode(Meal.self, from: data)
        }
    }

    // MARK: - المدة الفعلية للفترة

    /// The period a close is folding: the day it started, and the elapsed difference between it
    /// and the close day. حكم الناظر في seq306 (٣٠ ديسمبر ٢٠٢٦): **المخزّن هو الفرق** —
    /// ١ ديسمبر → ٣٠ ديسمبر = ٢٩ — والعدّ الشامل (٣٠ يوم) بيتشتق للعرض لوحده. الاتنين مش رقم واحد:
    /// اللي بيتكتب في السجل لازم يبقى الفرق، واللي بيتقال على الشاشة لازم يبقى طول الفترة.
    struct PeriodLength {
        let start: String
        /// الفرق بين بداية الفترة ويوم القفل — ده اللي بيتخزّن.
        let daysElapsed: Int
        /// طول الفترة بالعدّ الشامل — للعرض بس، ومشتق من `daysElapsed` مش مخزّن معاه.
        var days: Int { daysElapsed + 1 }
    }

    /// The length of the open period, or nil when there is nothing to count from.
    ///
    /// The start is the document's own `perStart`. A book whose start was never written falls back
    /// to its first dated meal — the same day the ledger opens the book on (`FinanceEngine`), so
    /// the length and the opening line agree instead of telling two stories. A start that cannot
    /// be read, a start after the close day, and a book with no dated row at all all give nil: the
    /// record then carries no length at all, rather than a zero that would read as «صفر يوم».
    static func periodLength(_ doc: BattalionData, today: String) -> PeriodLength? {
        let firstMeal = doc.meals.map { $0.date }.filter { !$0.isEmpty }.sorted().first ?? ""
        let start = !doc.perStart.isEmpty ? doc.perStart : firstMeal
        guard !start.isEmpty, let from = DayText.date(start), let to = DayText.date(today) else {
            return nil
        }
        // بالتقويم مش بالقسمة على ٨٦٤٠٠: يوم فيه تغيير توقيت مش ٢٤ ساعة، والقسمة كانت هتطلع
        // يوم ناقص مرة كل سنة
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = BooksTime.zone
        let span = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: from),
                                           to: calendar.startOfDay(for: to)).day ?? 0
        guard span >= 0 else { return nil }
        return PeriodLength(start: start, daysElapsed: span)
    }

    /// The length as the screens say it: «٣٠ يوم من الأحد ١ ديسمبر». العدّ الشامل بيتشتق هنا من
    /// `daysElapsed` (مش مخزّن)، والإعراب نفس قاعدة عدّادات البوابة، فوقت يوم واحد مايتقريش «١ يوم».
    static func lengthText(_ length: PeriodLength) -> String {
        let figure = NumberText.plain(Double(length.days))
        let days: String
        switch length.days {
        case 1: days = "يوم واحد"
        case 2: days = "يومين"
        case 3...10: days = figure + " أيام"
        default: days = figure + " يوم"
        }
        return days + " من " + HomeEngine.dayLabel(length.start)
    }

    static func monthRecord(_ doc: BattalionData, label: String, today: String) -> [String: Any] {
        let summary = MealEngine.summary(doc)
        let misc = BalanceEngine.miscUsed(doc)
        // the findings as they read at the close: the wording, the amount inside it, and the day
        let audit: [[String: Any]] = AuditEngine.findings(doc, today: today).map { f in
            ["id": f.id, "severity": f.severity, "title": f.title, "why": f.why,
             "fix": f.fix, "place": f.place, "d": today]
        }
        var record: [String: Any] = [
            "id": "m" + String(UUID().uuidString.prefix(8)),
            "label": label,
            "per": doc.per,
            "meals": Double(summary.count),
            "total": rd(summary.cost),
            "average": rd(summary.average),
            "miscPerMeal": summary.count > 0 ? rd(misc / Double(summary.count)) : 0,
            "approved": false,
            "closedAt": Date().timeIntervalSince1970 * 1000,
            "audit": audit,
            // the gas as it stands at the close: what is left in the cylinders (the same figure
            // ليّا carries) and what the period spent buying gas, the web app's own two figures
            "gasRemaining": rd(BalanceEngine.gasBalance(doc)),
            "buyGas": rd(doc.buys.filter { $0.k == "gas" && $0.per == doc.per }.reduce(0.0) { $0 + $1.total })
        ]
        // المدة الفعلية على الصف نفسه: نسخة الرجوع (`closeUndo`) بتتفضّى أول ما الشهر يتفتح تاني،
        // فمدة محفوظة فيها بس كانت هتضيع معاها — والحساب بيتقرأ من السجل بعد كده.
        if let length = periodLength(doc, today: today) {
            record["perStart"] = length.start
            // الفرق مش العدّ الشامل: القارئ اللي عايز «٣٠ يوم» بيشتقها (+١)، واللي بيقيس المدة
            // بياخد ٢٩ زي ما هي
            record["daysElapsed"] = Double(length.daysElapsed)
        }
        return record
    }

    /// مدة الفترة من صف الشهر نفسه (`months`)، للقراءة بس. الصف القديم اللي اتقفل قبل ما
    /// الحقلين يتكتبوا بيرجع nil — يعني «مش مسجّلة»، مش صفر.
    static func monthLength(_ row: [String: Any]) -> PeriodLength? {
        let start = (row["perStart"] as? String) ?? ""
        guard !start.isEmpty, DayText.date(start) != nil, let elapsed = figure(row["daysElapsed"]),
              elapsed >= 0 else { return nil }
        return PeriodLength(start: start, daysElapsed: Int(elapsed.rounded()))
    }

    // MARK: - opening a closed month again

    /// The month a close is holding open for a way back.
    struct ClosedMonth {
        let label: String
        let per: Double
        let at: Double
        let approved: Bool
    }

    /// What the close kept, if this document was closed by a build that keeps it.
    static func closedMonth(_ raw: [String: Any]) -> ClosedMonth? {
        guard let undo = raw["closeUndo"] as? [String: Any],
              let text = undo["st"] as? String, !text.isEmpty
        else { return nil }
        // a record whose period cannot be read is no closed month this build can open: naming a
        // month it invented would be worse than saying there is no record
        guard let per = figure(undo["per"]) else { return nil }
        let approved = DocRows.read(raw, "months").rows.contains {
            figure($0["per"]) == per && (($0["approved"] as? Bool) ?? false)
        }
        // the instant the close was taken, or 0 when the record carries nothing readable: a time,
        // not money, and nothing is decided by it
        return ClosedMonth(label: (undo["label"] as? String) ?? "شهر \(Int(per))",
                           per: per, at: figure(undo["at"]) ?? 0, approved: approved)
    }

    /// Why the closed month cannot be opened, or nil when it can.
    static func reopenProblem(_ raw: [String: Any]) -> String? {
        guard let closed = closedMonth(raw) else {
            return "مفيش نسخة محفوظة من الشهر اللي قبل القفل، فمش هقدر أرجّعه. النسخة بتتحفظ مع القفل من النسخة دي من التطبيق."
        }
        if closed.approved {
            return "الشهر ده معتمد في الأرشيف. فك الاعتماد الأول وبعدها افتحه."
        }
        return nil
    }

    /// The document as it was before the close, or nil when there is no copy of it. Nothing is
    /// approximated: either the whole period comes back or nothing moves.
    static func reopened(_ raw: [String: Any]) -> [String: Any]? {
        guard reopenProblem(raw) == nil,
              let undo = raw["closeUndo"] as? [String: Any],
              let text = undo["st"] as? String,
              let data = text.data(using: .utf8),
              let restored = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return nil }
        var out = restored
        out.removeValue(forKey: "locked")
        out.removeValue(forKey: "closeUndo")
        return out
    }

    /// The figure the document wrote, or nil when it wrote nothing this build can read (item 264).
    /// The one reader, the same one a box uses: a figure written as text folds the same way, and
    /// text that is not a figure is not a zero the engine then acts on.
    private static func figure(_ v: Any?) -> Double? {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let s = v as? String { return NumberField.read(s).value }
        return nil
    }

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }
}
