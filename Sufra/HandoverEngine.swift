import Foundation

enum HandoverEngine {

    struct Record: Identifiable {
        let id: String
        let from: String
        let to: String
        let date: String
        let note: String
        let expected: Double
        let given: Double
        let reason: String
        let kind: String

        var diff: Double { given - expected }
    }

    /// What should be in a man's hand.
    ///
    /// It is his custody balance and nothing else. A cash shortage standing against him is
    /// recorded as a custody advance in his name, so it is already inside that balance;
    /// adding it again would ask him to hand over the same forty pounds twice.
    static func cashInHand(_ doc: BattalionData, _ name: String) -> Double {
        // Nobody has a balance. An empty name would add up every row that carries no name —
        // the purchases paid straight from the drawer among them — and report a man who does
        // not exist as owing thousands. Nothing picked means nothing owed.
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return 0 }
        return BalanceEngine.custodyBalance(doc, name)
    }

    /// The cash shortage already inside his balance, for the screen to name rather than add.
    static func oldShortage(_ doc: BattalionData, _ name: String) -> Double {
        // the rows an older build wrote for a shortfall, and only those: they start with «عجز». A
        // movement row now carries the shortfall in its note too — «تسليم من … — اتسلَّم 60 من 100،
        // عجز 40» — and matching on the word alone counted the whole handover as an old shortage.
        doc.custodies
            .filter { $0.who == name && $0.note.hasPrefix("عجز") }
            .reduce(0.0) { $0 + $1.amount }
    }

    /// The custody rows for one handover. `given` is the money that actually moved; `expected` never
    /// reaches the book, because the difference is already his custody. He hands over 60 of 100 and
    /// is 40 short: his custody reads 40, not 80.
    static func movements(from: String, to: String, given: Double, day: String, period: Any,
                          shortfallNote: String = "") -> [[String: Any]] {
        // nothing is written for a handover the rules refuse: a zero handover used to leave a
        // record saying money changed hands, and an empty recipient was read as the drawer
        guard HandoverRules.problem(from: from, to: to, given: given) == nil else { return [] }
        let moved = (given * 100).rounded() / 100
        var note = "تسليم من " + from + " إلى " + to
        if !shortfallNote.isEmpty { note += " — " + shortfallNote }
        var row: [String: Any] = ["id": UUID().uuidString, "a": moved, "d": day,
                                  "at": (Date().timeIntervalSince1970 * 1000).rounded(),
                                  "p": period, "sg": day, "note": note]
        if from == "الخزنة" {
            row["k"] = "adv"
            row["who"] = to
        } else if to == HandoverRules.drawer {
            row["k"] = "ret"
            row["who"] = from
        } else {
            row["k"] = "tr"
            row["who"] = from
            row["to"] = to
        }
        return [row]
    }

    /// The words the shortfall is written down with, on the movement and in the report: named, with
    /// both figures, so the reason is on the record without a row being invented for it.
    static func shortfallNote(expected: Double, given: Double, reason: String) -> String {
        let short = (max(0, expected - given) * 100).rounded() / 100
        var text = "اتسلّم " + NumberText.plain(given) + " من " + NumberText.plain(expected)
            + "، عجز " + NumberText.plain(short)
        let why = reason.trimmingCharacters(in: .whitespaces)
        if !why.isEmpty { text += " — " + why }
        return text
    }

    static func rows(_ doc: BattalionData) -> [Record] {
        doc.handovers
            .map { row in
                Record(id: row.id.isEmpty ? UUID().uuidString : row.id,
                       from: row.from, to: row.to, date: row.d,
                       note: row.note, expected: row.expected, given: row.given,
                       reason: row.reason, kind: row.kind)
            }
            .sorted { $0.date > $1.date }
    }
}
