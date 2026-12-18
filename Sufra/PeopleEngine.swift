import Foundation

/// حساب الأشخاص: one row per person, keyed by who he is rather than by the name written next to him.
///
/// A custody or a shortage row is written against a name, and a name is not an identity: a battalion
/// has more than one أحمد محمد. The rows here are keyed by the officer's id, so two men who share a
/// name stay two rows with two accounts, and a name that belongs to more than one officer is refused
/// by name instead of being guessed onto one of them (item 13, decision 44).
enum PeopleEngine {

    struct Person: Identifiable {
        /// the officer's id, or "name:<name>" for someone who is not on the roll
        let id: String
        /// what the screen prints
        let name: String
        let custody: Double
        let goods: Double
        let account: Double
        /// why this row's account is not counted, when it cannot be known
        let refusal: String

        var total: Double { custody + goods + account }
        var settled: Bool { refusal.isEmpty && abs(total) < 0.5 }
    }

    static func rows(_ doc: BattalionData) -> [Person] {
        let accounts = BalanceEngine.accounts(doc)
        var sharedNames: [String: Int] = [:]
        for officer in doc.officers { sharedNames[officer.name, default: 0] += 1 }

        var out: [Person] = []
        for officer in doc.officers {
            let shared = (sharedNames[officer.name] ?? 1) > 1
            // his own custody and goods hang off his name; when the name is shared they are shown
            // once on the refusal row below, never on every man who carries it
            out.append(Person(id: officer.id,
                              name: officer.name,
                              custody: shared ? 0 : BalanceEngine.custodyBalance(doc, officer.id, alsoName: officer.name),
                              goods: shared ? 0 : goods(doc, officer.id, alsoName: officer.name),
                              account: accounts.rows.first { $0.officerID == officer.id }?.standing ?? 0,
                              refusal: ""))
        }

        // a name that belongs to more than one officer: the money is real and visible, the account
        // is not guessed onto any of them
        for (name, count) in sharedNames where count > 1 {
            out.append(Person(id: "ambiguous:" + name,
                              name: name,
                              custody: BalanceEngine.custodyBalance(doc, name),
                              goods: goods(doc, name),
                              account: 0,
                              refusal: "فيه \(count) ضباط بنفس الاسم «\(name)» — حسابهم مش هيتحسب لحد ما يتحدد"))
        }

        // and everyone the document names who is not on the roll: a soldier, a guest, a supplier's man
        var officerNames = Set(doc.officers.map { $0.name })
        var others = Set<String>()
        for row in doc.custodies {
            others.insert(row.who)
            if !row.to.isEmpty { others.insert(row.to) }
        }
        for row in doc.shortages where !row.from.isEmpty { others.insert(row.from) }
        for name in others.subtracting(officerNames) where !name.isEmpty {
            out.append(Person(id: "name:" + name,
                              name: name,
                              custody: BalanceEngine.custodyBalance(doc, name),
                              goods: goods(doc, name),
                              account: 0,
                              refusal: ""))
        }

        return out.sorted { $0.total > $1.total }
    }

    /// The goods short in the store against him, net of what he has paid back. `key` is an officer id
    /// for a man on the roll, or a name for anyone else: a row that carries the link is his whatever
    /// he calls himself now (item 13).
    static func goods(_ doc: BattalionData, _ key: String, alsoName name: String = "") -> Double {
        func either(_ value: String) -> Bool { value == key || (!name.isEmpty && value == name) }
        return doc.shortages
            .filter { (!($0.officer.isEmpty) && either($0.officer)) || either($0.from) }
            .reduce(0.0) { $0 + BalanceEngine.shortageRemaining($1) }
    }
}
