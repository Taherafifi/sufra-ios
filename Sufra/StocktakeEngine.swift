import Foundation

/// جرد موجّه: what a count writes, worked out in one place so the rule is tested rather than trusted
/// to a screen.
///
/// The rule (طاهر's decision): a shortage taken out of the store is valued at what it was bought for,
/// and it moves the stock once — as the waste row itself, not as an adjustment and a waste row both.
/// A count above the book is a plain adjustment and costs nothing.
enum StocktakeEngine {

    /// Which shelf is being counted. The store's count adjusts `adj`; the kitchen's adjusts `adjI`,
    /// and its shortage is a quantity with no money in it — those goods were paid for when they were
    /// bought, so nothing new is lost.
    enum Source: String {
        case store
        case issued
    }

    struct Outcome {
        /// the document key the adjustment goes into: `adj` or `adjI`
        let key: String
        /// the adjustment written for a surplus; zero when the shortage is written as waste
        let adj: Double
        /// the waste row written for a shortage, or nil
        let waste: [String: Any]?
        /// what the confirmation says before anything is written
        let message: String
        /// how much money this count moves, in pounds
        let loss: Double
    }

    /// What counting `counted` against `current` writes. nil when the count matches the book.
    static func outcome(name: String, current: Double, unitCost: Double, counted: Double,
                        period: Double, source: Source = .store) -> Outcome? {
        let delta = counted - current
        guard abs(delta) > 0.0001 else { return nil }
        // a shortage comes out of the shelf, so it can never be bigger than the shelf: the row the
        // count writes is the waste itself, and a waste of more than there is would take the balance
        // below zero through the back door
        guard -delta <= current + 0.0001 else { return nil }
        // The loss is the value of what was lost, wherever it was standing. Goods bought with money
        // carry their cost into the kitchen too; a free issue carries none, and its line has no price,
        // so the figure comes out zero on its own. Reading the source instead wrote every kitchen
        // shortage as a quantity with no money in it — the rice's pounds left the card and nothing
        // said where they went.
        let figure = ((abs(delta) * unitCost) * 100).rounded() / 100
        let countedText = NumberText.plain(counted)
        let currentText = NumberText.plain(current)
        let diffText = NumberText.plain(abs(delta))
        if delta < 0 {
            let message = "جرد " + name + ": الفعلي " + countedText + " بدل " + currentText
                + " — ناقص " + diffText + " بتمن " + NumberText.plain(figure)
                + " جنيه. هيتسجّل هالك على المخزون."
            // the waste row carries how much was lost, as a positive figure: the store takes it away
            return Outcome(key: source == .store ? "adj" : "adjI", adj: 0,
                           waste: ["item": name, "qty": -delta,
                                   "src": source == .store ? "b" : "i", "v": figure,
                                   "mode": "d", "p": period],
                           message: message,
                           loss: figure)
        }
        let message = "جرد " + name + ": الفعلي " + countedText + " بدل " + currentText
            + " — زيادة " + diffText + ". مفيش فلوس بتتحرك، الرصيد بيتظبط."
        return Outcome(key: source == .store ? "adj" : "adjI", adj: delta, waste: nil,
                       message: message, loss: 0)
    }
}
