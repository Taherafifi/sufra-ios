import XCTest
@testable import Sufra

/// The defects the parity audit found in the money sections: the carried balance, the
/// drawer-versus-book alarm, a movement counted in two periods, and a negative opening balance.
final class MoneyParityTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    // MARK: carried balance

    /// A carried balance is a source: it is in the obligations equation and on the sources
    /// side of the balance, not a hardcoded zero.
    func testCarriedBalanceIsInTheEquationAndTheBalance() throws {
        let without = try doc(#"{"per":3,"cash0":1000,"ob":0}"#)
        let with = try doc(#"{"per":3,"cash0":1000,"ob":500}"#)

        let a = BalanceEngine.recon(without, stockValue: 0)
        let b = BalanceEngine.recon(with, stockValue: 0)
        XCTAssertEqual(b.carried, 500, accuracy: 0.001)
        XCTAssertEqual(b.expectedObligations - a.expectedObligations, 500, accuracy: 0.001,
                       "the carried figure moves the obligations by its own amount")

        let sidesA = BalanceEngine.sides(without, stockValue: 0, counted: nil)
        let sidesB = BalanceEngine.sides(with, stockValue: 0, counted: nil)
        XCTAssertEqual(sidesB.sourcesTotal - sidesA.sourcesTotal, 500, accuracy: 0.001)
        let line = try XCTUnwrap(sidesB.sources.first { $0.label.contains("مرحّل") })
        XCTAssertEqual(line.value, 500, accuracy: 0.001)
    }

    // MARK: the drawer against the equation

    /// The alarm compares like with like: the book's own drawer figure against the cash
    /// figure. A book whose numbers agree raises nothing, however busy it is.
    func testAWorkingBookRaisesNoDrawerAlarm() throws {
        let busy = try doc("""
        {"per":3,"cash0":1000,"gas":50,"misc":20,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"who":"مورد","p":3,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","use":2}]}]}
        """)
        let findings = MonitorEngine.findings(busy, today: "2026-12-15")
        XCTAssertNil(findings.first { $0.id == "gap" },
                     "the book and the cash figure describe the same drawer here")
        XCTAssertEqual(FinanceEngine.ledgerRows(busy, today: "2026-12-15").last?.bal ?? -1,
                       FinanceEngine.cash(busy), accuracy: 0.01)
    }

    // MARK: a pound belongs to one period

    /// The drawer figure of a closed period becomes the next period's opening balance, so a
    /// movement recorded in the closed period must not be counted again. The book already
    /// scopes movements to the period; the cash figure now does too, and the two agree.
    func testAMovementFromAClosedPeriodIsNotCountedTwice() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "mv":[{"dir":"in","a":500,"why":"فكة الشهر اللي فات","d":"2026-11-20","p":2},
               {"dir":"in","a":50,"why":"فكة","d":"2026-12-11","p":3},
               {"dir":"out","a":30,"why":"تاكسي","d":"2026-12-12","p":3}]}
        """)
        XCTAssertEqual(FinanceEngine.cash(d), 1020, accuracy: 0.001,
                       "1000 + 50 − 30; the 500 from period 2 is already inside the 1000")
        XCTAssertEqual(FinanceEngine.ledgerRows(d, today: "2026-12-15").last?.bal ?? -1,
                       1020, accuracy: 0.001)
    }

    /// An officer who leaves takes his deposit out of the drawer figure with him, and the book
    /// stops showing his deposit rows in the same breath. The web app lets the two part company
    /// here — the book keeps his rows while the cash figure drops him — and the difference is
    /// the phantom gap the closing screen reports until the next month close.
    func testADepartedOfficersDepositLeavesTheDrawerAndTheBook() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "officers":[{"id":"o2","name":"كريم","dep":100,"req":100}],
         "deps":[{"o":"o1","a":200,"cash":true,"folded":false,"d":"2026-12-02"},
                 {"o":"o2","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "offGone":[{"name":"سيد","a":0,"how":"settled","dep":200,"per":3}]}
        """)
        XCTAssertEqual(FinanceEngine.cash(d), 1100, accuracy: 0.001,
                       "1000 in the box plus the 100 the officer on the books paid")
        let rows = FinanceEngine.ledgerRows(d, today: "2026-12-15")
        XCTAssertEqual(rows.last?.bal ?? -1, 1100, accuracy: 0.001,
                       "the book shows the same deposits the cash figure counts")
        XCTAssertNil(rows.first { $0.t.contains("ضابط مشي") },
                     "a man who has left gets no deposit line")
        XCTAssertNil(MonitorEngine.findings(d, today: "2026-12-15").first { $0.id == "gap" },
                     "and no phantom gap between the book and the drawer")
    }

    func testAnEmptyMonthHasNoDrawerAlarm() throws {
        let clean = try doc(#"{"per":3,"cash0":0}"#)
        let findings = MonitorEngine.findings(clean, today: "2026-12-15")
        XCTAssertNil(findings.first { $0.id == "gap" })
    }

    /// The audit's own disagreements are summarised as one alarm pointing at مراجعة الأرقام.
    func testTheAuditSummaryAlarm() throws {
        let clean = try doc(#"{"per":3,"cash0":0}"#)
        let findings = MonitorEngine.findings(clean, today: "2026-12-15")
        let eq = findings.first { $0.id == "eq" }
        if AuditEngine.findings(clean, today: "2026-12-15").contains(where: { $0.severity == "bad" }) {
            XCTAssertNotNil(eq, "an audit disagreement has to reach المراقبة")
            XCTAssertEqual(eq?.place, "مراجعة الأرقام")
        } else {
            XCTAssertNil(eq, "nothing for the audit to disagree about")
        }
    }

    // MARK: the opening balance

    func testANegativeOpeningIsRefused() throws {
        XCTAssertFalse(OpeningRules.canFix(cash: -1, gap: 0, locked: false))
        XCTAssertFalse(OpeningRules.canFix(cash: 0, gap: 12, locked: false), "the sides must agree first")
        XCTAssertFalse(OpeningRules.canFix(cash: 500, gap: 0, locked: true), "a fixed opening cannot be fixed again")
        XCTAssertTrue(OpeningRules.canFix(cash: 0, gap: 0, locked: false))
        XCTAssertTrue(OpeningRules.canFix(cash: 500, gap: 0.4, locked: false))
    }
}
