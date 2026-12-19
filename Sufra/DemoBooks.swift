import Foundation

#if DEBUG
/// The opening the demo writes, kept apart from the writing so a test can hold it against the
/// arithmetic the opening screen does for the same figures.
///
/// The three figures come from the same engines the screen's card reads — the drawer, the stock and
/// the gas — and the equity is that card's own difference for them. Demo only.
enum DemoBooks {
    static func opening(_ doc: BattalionData) -> [String: Any] {
        let cashValue = rd(FinanceEngine.cash(doc))
        let stockValue = rd(StockEngine.compute(doc).totalValue)
        let gasValue = rd(BalanceEngine.gasBalance(doc))
        let equity = rd(OpeningMath.gap(exists: cashValue + stockValue + gasValue,
                                        onPeople: 0, lost: 0,
                                        intoMays: rd(FinanceEngine.depositsCash(doc)),
                                        supplierDebt: 0))
        return ["open": true,
                "cash": cashValue,
                "stock": stockValue,
                "gas": gasValue,
                "equity": equity,
                "openedAt": Date().timeIntervalSince1970 * 1000]
    }

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }
}
#endif
