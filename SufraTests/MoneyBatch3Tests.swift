import XCTest
@testable import Sufra

/// م٢ الران ٣ — رقم واحد بحالتين، ووجبة مكررة بقاعدتين، وتحصيل بلا سقف.
/// بنود: ١٩، ٢٠، ٣٠، ٩٤.
final class MoneyBatch3Tests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    // MARK: - ٩٤ — حد السالب رقم واحد

    func testAStockLineJustBelowZeroIsNotShortAndRaisesNoFinding() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":1,"uv":32,"d":"2026-12-01"}],
         "adj":{"أرز":-1.002}}
        """)
        let line = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(line.qty, -0.002, accuracy: 1e-9)
        XCTAssertFalse(line.isNegative, "a rounding crumb below zero is not a shortage")
        XCTAssertFalse(AuditEngine.findings(d, today: "2026-12-18").contains { $0.id == "audit:neg:أرز" })
        XCTAssertFalse(MonitorEngine.findings(d, today: "2026-12-18").contains { $0.id == "stockneg:أرز" },
                       "and the monitor says the same thing the store screen says")
    }

    func testAStockLineReallyShortIsShortOnEveryScreen() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":1,"uv":32,"d":"2026-12-01"}],
         "adj":{"أرز":-1.5}}
        """)
        let line = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "أرز" })
        XCTAssertTrue(line.isNegative)
        XCTAssertTrue(AuditEngine.findings(d, today: "2026-12-18").contains { $0.id == "audit:neg:أرز" })
        XCTAssertTrue(MonitorEngine.findings(d, today: "2026-12-18").contains { $0.id == "stockneg:أرز" })
    }

    // MARK: - ١٩ — العدد من مكان واحد، ومافيش فحص مرتين

    func testThePanelCountsEachFindingOnce() throws {
        let d = try doc("""
        {"per":3,
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":300,"eaters":[]},
                  {"id":"m2","date":"2026-12-11","t":"l","name":"غدا","total":300,"eaters":[]}]}
        """)
        let findings = MonitorEngine.findings(d, today: "2026-12-18")
        let ids = findings.map { $0.id }
        XCTAssertEqual(Set(ids).count, ids.count, "one row per finding: \(ids)")
        XCTAssertEqual(MonitorEngine.checks(d, today: "2026-12-18"), findings.count + MonitorEngine.panelFigures)
    }

    // MARK: - ٢٠ — الوجبة المكررة بقاعدة واحدة

    func testTwoDifferentMealsWithTheSameNameAreNotDuplicates() throws {
        let d = try doc("""
        {"per":3,
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":300,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":2,"p":32}]},
                  {"id":"m2","date":"2026-12-10","t":"l","name":"غدا","total":500,
                   "eaters":["o1","o2"],"ings":[{"n":"لحمة","s":"b","q":2,"p":200}]}]}
        """)
        let findings = MonitorEngine.findings(d, today: "2026-12-18")
        XCTAssertFalse(findings.contains { $0.id.hasPrefix("audit:dup:") },
                       "the loose rule is not shown at all")
        XCTAssertFalse(findings.contains { $0.title.contains("وجبة مكررة") },
                       "two meals that only share a name are two meals")
    }

    func testARealDuplicateIsShownOnce() throws {
        let d = try doc("""
        {"per":3,
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":300,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":2,"p":32}]},
                  {"id":"m2","date":"2026-12-10","t":"l","name":"غدا","total":300,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":2,"p":32}]}]}
        """)
        let duplicates = MonitorEngine.findings(d, today: "2026-12-18").filter { $0.title.contains("وجبة مكررة") }
        XCTAssertEqual(duplicates.count, 1, "one row for one duplicate, not one per rule")
    }

    // MARK: - ٣٠ — التحصيل محدود باللي على الضابط

    func testACollectionCannotExceedWhatHeOwes() {
        let why = PaymentsEngine.collectProblem(standing: 100, amount: 150)
        let text = why ?? ""
        XCTAssertTrue(text.contains("100"), text)
        XCTAssertNil(PaymentsEngine.collectProblem(standing: 100, amount: 100),
                     "exactly what he owes is allowed")
    }

    func testACollectionFromSomeoneWhoOwesNothingIsRefused() {
        XCTAssertNotNil(PaymentsEngine.collectProblem(standing: 0, amount: 50))
        XCTAssertNotNil(PaymentsEngine.collectProblem(standing: -50, amount: 50),
                        "the mess owes him, so there is nothing to collect")
        XCTAssertNotNil(PaymentsEngine.collectProblem(standing: 100, amount: 0))
    }
}
