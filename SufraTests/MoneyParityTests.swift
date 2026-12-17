import XCTest
@testable import Sufra

/// The defects the parity audit found in the money sections: the carried balance, the
/// drawer-versus-book alarm, a departed officer's deposit, and a negative opening balance.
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
        {"per":3,"cash0":1000,"gas":50,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"who":"مورد","p":3,"d":"2026-12-02"},
                 {"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":20,"paid":20,"k":"m","p":3,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","use":2}]}]}
        """)
        let findings = MonitorEngine.findings(busy, today: "2026-12-15")
        XCTAssertNil(findings.first { $0.id == "gap" },
                     "the book and the cash figure describe the same drawer here")
        XCTAssertEqual(FinanceEngine.ledgerRows(busy, today: "2026-12-15").last?.bal ?? -1,
                       FinanceEngine.cash(busy), accuracy: 0.01)
    }

    /// An officer who leaves keeps his deposit in the drawer figure and in the book. The money really
    /// came in, and what takes money out is his departure settlement — never his leaving. Dropping his
    /// rows here would take the fee out of the drawer a second time, on top of the payout, which is a
    /// gap the size of the whole fee.
    func testADepartedOfficersDepositStaysInTheDrawerAndInTheBook() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "officers":[{"id":"o2","name":"كريم","dep":100,"req":100}],
         "deps":[{"o":"o1","a":200,"cash":true,"folded":false,"d":"2026-12-02"},
                 {"o":"o2","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "offGone":[{"name":"سيد","a":0,"how":"settled","dep":200,"per":3}]}
        """)
        XCTAssertEqual(FinanceEngine.cash(d), 1300, accuracy: 0.001,
                       "1000 in the box, 100 from the officer on the books, and the 200 the man who "
                       + "left paid in: that money came in and nothing has taken it out")
        let rows = FinanceEngine.ledgerRows(d, today: "2026-12-15")
        XCTAssertEqual(rows.last?.bal ?? -1, 1300, accuracy: 0.001,
                       "the book shows the same deposits the cash figure counts")
        let hisLine = rows.first { $0.t.contains("ضابط مشي") }
        XCTAssertEqual(hisLine?.i ?? -1, 200, accuracy: 0.001,
                       "and his fee keeps its own line in the book, named for what he is now")
        XCTAssertNil(MonitorEngine.findings(d, today: "2026-12-15").first { $0.id == "gap" },
                     "and no phantom gap between the book and the drawer")
    }

    func testAnEmptyMonthHasNoDrawerAlarm() throws {
        let clean = try doc(#"{"per":3,"cash0":0}"#)
        let findings = MonitorEngine.findings(clean, today: "2026-12-15")
        XCTAssertNil(findings.first { $0.id == "gap" })
    }

    /// What the audit finds reaches المراقبة as itself: the same finding, with the man and the
    /// figure in its title, the reason, the fix, and the screen that can carry it out. There is no
    /// summary row standing in for it — one problem, one line.
    func testTheSpecificAuditFindingReachesMonitorWithItsFix() throws {
        // a fee the books count as paid with no cash deposit row behind it
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":100}]}
        """)
        let audit = AuditEngine.findings(d, today: "2026-12-15")
        let bad = try XCTUnwrap(audit.first { $0.severity == "bad" })
        let findings = MonitorEngine.findings(d, today: "2026-12-15")
        let hit = try XCTUnwrap(findings.first { $0.id == bad.id },
                                "the finding itself has to be on المراقبة, not a summary of it")
        XCTAssertEqual(hit.title, bad.title, "with its own title, man and figure")
        XCTAssertFalse(hit.why.isEmpty, "and the reason")
        XCTAssertFalse(hit.fix.isEmpty, "and the fix")
        XCTAssertEqual(hit.place, "الضباط", "and the screen that can carry it out")
        XCTAssertEqual(findings.filter { $0.id == bad.id }.count, 1,
                       "one problem, one line")
        XCTAssertNil(findings.first { $0.id == "eq" }, "no summary row repeating it")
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
