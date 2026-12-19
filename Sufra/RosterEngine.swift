import Foundation

/// One line on الضباط: what the Mays asks of him, what he paid, and where his account stands.
///
///   أساسي الميس is a prepayment, not a debt: what he paid is a credit against what he consumed.
///   اللي على الضابط = صافي حسابه − أساسي الميس اللي دفعه
///
/// So the figure here is the same one the settle sheet acts on: a man who paid his 750 and ate 350
/// reads «له 400». `shortfall` and `overpaid` only say whether he has paid his own أساسي; neither is
/// added to his balance, and there is no «difference» owed to him beyond the credit itself.
/// Under half a pound is settled, a positive figure is what he owes, and a negative one is what the
/// Mays owes him.
enum RosterEngine {

    /// الاسم اللي بيتكتب على سطر الإجازة لما صاحبها مش في القايمة (اتمسح أو خرج).
    static let missingOfficerName = "ضابط محذوف"

    /// اسم صاحب الإجازة. القايمة هي المصدر: لو الضابط لسه فيها بنكتب اسمه، ولو مش فيها
    /// بنقول «ضابط محذوف» بدل ما نطبع المعرّف الخام اللي محدش بيعرفه.
    static func leaveName(_ leave: Leave, officers: [Officer]) -> String {
        let id = leave.officer.trimmingCharacters(in: .whitespaces)
        if !id.isEmpty,
           let found = officers.first(where: { $0.id == id }) {
            let name = found.name.trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { return name }
        }
        return missingOfficerName
    }

    enum Status: Equatable {
        case settled
        case due(Double)
        case credit(Double)
    }

    struct Row: Identifiable {
        let id: String
        let name: String
        let phone: String
        /// المطلوب منه: his own figure, or the battalion default
        let required: Double
        /// اللي دفعه
        let paid: Double
        /// المطلوب − المدفوع, floored at zero
        let shortfall: Double
        /// المدفوع − المطلوب when he paid more than asked
        let overpaid: Double
        /// صافي حسابه before the deposit shortfall
        let balance: Double
        /// اللي على الضابط: his balance plus the deposit shortfall
        let owed: Double
        /// he ate this period and still owes his mais
        let eatsNotPaid: Bool
        /// away today: still on the list, marked, and kept out of "who ate" by default
        let onLeaveToday: Bool
        let leaveNote: String

        var status: Status {
            if abs(owed) < 0.5 { return .settled }
            return owed > 0 ? .due(owed) : .credit(-owed)
        }

        var statusText: String {
            switch status {
            case .settled: return "مسدّد ✓"
            case .due(let v): return "عليه " + Theme.number(v)
            case .credit(let v): return "له " + Theme.number(v)
            }
        }
    }

    static func required(_ doc: BattalionData, _ o: Officer) -> Double {
        // the officer's own figure if he has one, otherwise the battalion's default
        o.req ?? doc.fee
    }

    /// What he still owes of his own أساسي, from the same figure الضباط prints as «دفع». Reading
    /// the officer row's stored `dep` here instead let a man show «دفع 100» and «ناقص 100» on the
    /// same line, and kept المراقبة quiet about it.
    /// What he still owes of his own أساسي, from the same figure الضباط prints as «دفع». A man whose
    /// settle was paid owes nothing on it: his account is closed and the fee he had not paid was
    /// settled with it, so a row that says «مسدّد ✓» can never carry «ناقص» beside it.
    static func shortfall(_ doc: BattalionData, _ o: Officer) -> Double {
        if SettleEngine.closedByPaidSettle(doc, officerID: o.id) { return 0 }
        return max(0, required(doc, o) - FinanceEngine.feePaid(doc, o))
    }

    static func overpaid(_ doc: BattalionData, _ o: Officer) -> Double {
        if SettleEngine.closedByPaidSettle(doc, officerID: o.id) { return 0 }
        return max(0, FinanceEngine.feePaid(doc, o) - required(doc, o))
    }

    /// Anyone's deposit shortfall, added up: the screen shows it, and a negative figure
    /// means the officers paid more than the Mays asked of them.
    static func totalShortfall(_ doc: BattalionData) -> Double {
        doc.officers.reduce(0.0) { $0 + shortfall(doc, $1) }
    }

    static func totalOverpaid(_ doc: BattalionData) -> Double {
        doc.officers.reduce(0.0) { $0 + overpaid(doc, $1) }
    }

    static func onLeave(_ doc: BattalionData, officerID: String, date: String) -> Leave? {
        doc.leaves.first { leave in
            leave.officer == officerID && !date.isEmpty && leave.from <= date && date <= leave.to
        }
    }

    static func rows(_ doc: BattalionData, today: String) -> [Row] {
        let accounts = BalanceEngine.accounts(doc)
        return doc.officers.map { o in
            let account = accounts.rows.first { $0.officerID == o.id }
            let balance = account?.balance ?? 0
            let standing = account?.standing ?? 0
            let short = shortfall(doc, o)
            let ate = doc.meals.contains { $0.eaters.contains(o.id) }
            let leave = onLeave(doc, officerID: o.id, date: today)
            return Row(id: o.id,
                       name: o.name,
                       phone: o.ph,
                       required: required(doc, o),
                       paid: FinanceEngine.feePaid(doc, o),
                       shortfall: short,
                       overpaid: overpaid(doc, o),
                       balance: balance,
                       owed: standing,
                       eatsNotPaid: ate && short > 0.005,
                       onLeaveToday: leave != nil,
                       leaveNote: leave?.note ?? "")
        }
    }

    /// What the bulk box turns into: one name per line, and a phone number after a comma
    /// when there is one. Empty lines are dropped.
    ///
    /// The comma is the one he types: the Arabic `،` as often as the ASCII `,`, and a tab for a
    /// column pasted out of a sheet (item 111). Before this, a line written with `،` kept the whole
    /// thing as the name, so the officer was added with his phone number glued to his name.
    static func parseBulk(_ text: String) -> [(name: String, phone: String)] {
        text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = String(raw).trimmingCharacters(in: .whitespaces)
            if line.isEmpty { return nil }
            let cut = line.firstIndex { $0 == "," || $0 == "\u{060C}" || $0 == "\t" }
            let name: String
            let phone: String
            if let cut {
                name = String(line[..<cut]).trimmingCharacters(in: .whitespaces)
                phone = phoneDigits(String(line[line.index(after: cut)...]))
            } else {
                name = line
                phone = ""
            }
            return name.isEmpty ? nil : (name, phone)
        }
    }

    /// A phone number the way a paste brings it: Arabic-Indic digits folded to ASCII, and the
    /// spaces, dashes and brackets a copied number carries dropped.
    static func phoneDigits(_ text: String) -> String {
        let digits: [Character: Character] = [
            "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
            "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
            "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
            "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9"
        ]
        return String(text.map { digits[$0] ?? $0 }).filter { $0.isNumber || $0 == "+" }
    }

    /// The row the sheet opens on, so the caller never has to reach into the doc again.
    static func officer(_ doc: BattalionData, id: String) -> Officer? {
        doc.officers.first { $0.id == id }
    }
}
