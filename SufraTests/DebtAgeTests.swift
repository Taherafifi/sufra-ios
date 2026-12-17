import XCTest
@testable import Sufra

/// The age of a supplier's debt: which purchase the money still standing belongs to, once the
/// payments the supplier has received are allocated oldest-first. The supplier card prints this
/// beside «آخر حركة» (SuppliersView.swift), and it has to describe the same money that
/// `BalanceEngine.debts` reports, or the card prints a figure and an age that disagree.
final class DebtAgeTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func day(_ text: String) throws -> Date {
        try XCTUnwrap(DayText.date(text), "not a day: \(text)")
    }

    private func assertDay(_ got: Date?, _ expected: String, _ message: String,
                           file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(got, try day(expected), message, file: file, line: line)
    }

    /// His own case: a January buy of 1,000, a December buy of 500, and 1,000 paid in December. The
    /// thousand clears January, so what is still owed is December's and the age comes from there.
    func testPaymentClearsTheOldestBuyFirst() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"مورد","d":"2026-01-10"},
          {"id":"b2","item":"زيت","unit":"لتر","qty":1,"total":500,"paid":0,"who":"مورد","d":"2026-12-05"}
        ],
        "sp":[{"id":"s1","who":"مورد","a":1000,"d":"2026-12-10","p":1}]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? 0, 500, accuracy: 0.001)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-12-05",
                      "the thousand paid in December cleared January, so December's is what stands")
    }

    /// The same two buys with nothing paid: the oldest is still open, so the age is January's.
    func testNothingPaidIsTheOldestBuy() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"مورد","d":"2026-01-10"},
          {"id":"b2","item":"زيت","unit":"لتر","qty":1,"total":500,"paid":0,"who":"مورد","d":"2026-12-05"}
        ]}
        """)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-01-10",
                      "nothing was paid, so the debt started with the first buy")
    }

    /// Paid in full: nothing is open, so there is no age to print.
    func testPaidInFullHasNoAge() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"مورد","d":"2026-01-10"},
          {"id":"b2","item":"زيت","unit":"لتر","qty":1,"total":500,"paid":0,"who":"مورد","d":"2026-12-05"}
        ],
        "sp":[{"id":"s1","who":"مورد","a":1500,"d":"2026-12-10","p":1}]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? -1, 0, accuracy: 0.001)
        XCTAssertNil(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"))
    }

    /// Paid more than he was owed: still nothing open, and the overpayment is a credit on the card,
    /// not an age.
    func testOverpaidHasNoAge() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":500,"paid":0,"who":"مورد","d":"2026-01-10"}
        ],
        "sp":[{"id":"s1","who":"مورد","a":800,"d":"2026-12-10","p":1}]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? 0, -300, accuracy: 0.001)
        XCTAssertNil(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"))
    }

    /// One buy, nothing paid: its own day is the age.
    func testSingleBuy() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":700,"paid":0,"who":"مورد","d":"2026-11-20"}
        ]}
        """)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-11-20",
                      "one buy, so the age is its own day")
    }

    /// An opening debt is a name and an amount: the document carries no day for it, so there is no
    /// age to print and the card falls back to the last movement alone.
    func testOpeningDebtAloneHasNoAge() throws {
        let d = try doc("""
        {"odebt":[{"who":"مورد","a":2500}]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? 0, 2500, accuracy: 0.001)
        XCTAssertNil(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"))
    }

    /// A buy paid at the counter is already closed by that much, so a later buy carries the age even
    /// when no payment was made afterwards.
    func testBuyPaidAtTheCounterIsClosed() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":1000,"who":"مورد","d":"2026-01-10"},
          {"id":"b2","item":"زيت","unit":"لتر","qty":1,"total":500,"paid":200,"who":"مورد","d":"2026-12-05"}
        ]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? 0, 300, accuracy: 0.001)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-12-05",
                      "January was paid at the counter, so December carries the age")
    }

    /// A departure settlement is money out of the drawer, not a payment against a supplier's debt
    /// (BalanceEngine.debts skips it), so it must not close a buy here either.
    func testDepartureSettlementDoesNotCloseABuy() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"مورد","d":"2026-01-10"}
        ],
        "sp":[{"id":"s1","who":"مورد","a":1000,"d":"2026-12-10","p":1,"k":"settle"}]}
        """)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد"] ?? 0, 1000, accuracy: 0.001)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-01-10",
                      "a settle is not a supplier payment")
    }

    /// Another supplier's payments and buys never touch this one's age.
    func testAnotherSupplierIsIgnored() throws {
        let d = try doc("""
        {"buys":[
          {"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"مورد","d":"2026-01-10"},
          {"id":"b2","item":"زيت","unit":"لتر","qty":1,"total":900,"paid":0,"who":"مورد تاني","d":"2026-02-01"}
        ],
        "sp":[{"id":"s1","who":"مورد تاني","a":900,"d":"2026-12-10","p":1}]}
        """)
        try assertDay(BalanceEngine.oldestOpenBuyDate(d, supplier: "مورد"), "2026-01-10",
                      "the other supplier's payment cleared his own buy")
    }
}
