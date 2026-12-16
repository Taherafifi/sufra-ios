import XCTest
@testable import Sufra

/// The three defects the parity audit found in the money sections: the carried balance, the
/// drawer-versus-equation alarm, and a negative opening balance.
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

    /// A drawer that disagrees with the equation raises the alarm, and it says it is not lost
    /// money. A drawer that agrees raises nothing.
    func testTheDrawerGapRaisesAnAlarm() throws {
        // a meal whose rice was charged to the officers but never bought or issued
        let broken = try doc("""
        {"per":3,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","use":2}]}]}
        """)
        let findings = MonitorEngine.findings(broken, today: "2026-12-15")
        let gap = findings.first { $0.id == "gap" }
        XCTAssertNotNil(gap, "the drawer and the equation disagree here")
        XCTAssertTrue(gap?.why.contains("مش فلوس ضايعة") ?? false)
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
