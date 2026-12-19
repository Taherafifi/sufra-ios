import Foundation

/// A supplier's account: every purchase from him, with what is still owed on each.
///
/// The screen used to list only the purchases with money left on them, so a supplier who had been
/// paid in full had an empty account, and the only line on it told him to go back to الموردين to pay
/// (١٨٤). A man's history is his history whether or not it is settled.
struct SupplierAccount {

    struct Line: Equatable {
        let id: String
        let item: String
        let date: String
        let total: Double
        let paid: Double

        /// what is still owed on this purchase
        var remaining: Double { max(0, total - paid) }
        var settled: Bool { remaining <= 0.005 }
    }

    /// Every purchase written to this supplier, newest first, each with its own state.
    static func lines(_ doc: BattalionData, supplier: String) -> [Line] {
        doc.buys
            .filter { $0.who == supplier }
            .map { Line(id: $0.id, item: $0.item, date: $0.d, total: $0.total, paid: $0.paid) }
            .sorted { $0.date > $1.date }
    }

    /// What the account still owes him: the same figure the row on الموردين shows.
    static func owed(_ lines: [Line]) -> Double {
        lines.reduce(0.0) { $0 + $1.remaining }
    }
}
