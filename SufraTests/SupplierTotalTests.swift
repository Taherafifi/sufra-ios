import XCTest
@testable import Sufra

/// One supplier, one number. The suppliers list prints it on his row, the closing card carries it
/// as «ديون الموردين», and his own sheet prints it in «المستحق له» — all three have to read the
/// same money, or the app says two things about one man.
///
/// The sheet used to add up the purchases still open and nothing else, so a supplier carrying an
/// opening debt read zero, and a supplier who had already been paid read the whole price of his
/// goods. These two cases are exactly that.
final class SupplierTotalTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// A supplier with a debt from before the app and a purchase already paid in full: the sheet
    /// has to show the 600, not the 0 the open purchases come to.
    func testAnOpeningDebtIsTheSheetsNumber() throws {
        let d = try doc("""
        {"odebt":[{"who":"مورد اللحوم","a":600}],
         "buys":[{"id":"b1","item":"لحمة","unit":"كيلو","qty":10,"total":4300,"paid":4300,
                  "who":"مورد اللحوم","d":"2026-12-06"}]}
        """)
        XCTAssertEqual(BalanceEngine.supplierTotal(d, supplier: "مورد اللحوم"), 600, accuracy: 0.001,
                       "the purchase was paid in full, but the opening debt still stands")

        let standing = BalanceEngine.supplierStanding(d, supplier: "مورد اللحوم")
        XCTAssertEqual(standing.label, "المستحق له")
        XCTAssertEqual(standing.value, 600, accuracy: 0.001)
        XCTAssertFalse(standing.overpaid)
    }

    /// A supplier the drawer has paid more than he was owed: the sheet says so in words, and the
    /// figure it prints is what went out beyond the debt, not a minus sign he has to read backwards.
    func testOverpaidSupplierReadsAsCredit() throws {
        let d = try doc("""
        {"buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":600,
                  "who":"مورد الأرز","d":"2026-12-05"}],
         "sp":[{"id":"s1","who":"مورد الأرز","a":500,"d":"2026-12-15","p":3}]}
        """)
        XCTAssertEqual(BalanceEngine.supplierTotal(d, supplier: "مورد الأرز"), -300, accuracy: 0.001,
                       "200 open on the purchase, and 500 paid against it")

        let standing = BalanceEngine.supplierStanding(d, supplier: "مورد الأرز")
        XCTAssertEqual(standing.label, "دفعنا أكتر من المستحق")
        XCTAssertEqual(standing.value, 300, accuracy: 0.001)
        XCTAssertTrue(standing.overpaid)
    }

    /// A supplier who is square reads «مفيش مستحق» and zero, not an empty label over a stray figure.
    func testSettledSupplierReadsZero() throws {
        let d = try doc("""
        {"buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":800,
                  "who":"مورد الأرز","d":"2026-12-05"}]}
        """)
        let standing = BalanceEngine.supplierStanding(d, supplier: "مورد الأرز")
        XCTAssertEqual(standing.label, "مفيش مستحق")
        XCTAssertEqual(standing.value, 0, accuracy: 0.001)
    }

    /// The sheet's figure and the list's figure are one figure for every name in the demo document,
    /// which is the whole point of the change: no supplier can read two numbers on two screens.
    func testEverySupplierOnTheDemoSheetMatchesHisRow() {
        let d = DemoData.doc()
        let rows = BalanceEngine.debts(d)
        XCTAssertFalse(rows.isEmpty, "the demo document carries supplier debts to compare")
        for (name, owed) in rows {
            XCTAssertEqual(BalanceEngine.supplierTotal(d, supplier: name),
                           (owed * 100).rounded() / 100, accuracy: 0.001,
                           "\(name): the sheet and the row have to print the same money")
        }
    }

    /// And the closing card's «ديون الموردين» is the sum of the same rows, so a sheet that agrees
    /// with its row also agrees with the card.
    func testTheClosingCardsSupplierDebtIsTheSumOfTheSameRows() {
        let d = DemoData.doc()
        let rows = BalanceEngine.debts(d).values.reduce(0.0) { $0 + max(0, $1) }
        let r = BalanceEngine.recon(d, stockValue: StockEngine.compute(d).totalValue)
        XCTAssertEqual(r.supplierDebt, rows, accuracy: 0.001)
    }
}
