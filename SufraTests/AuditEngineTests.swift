import XCTest
@testable import Sufra

/// The «مراجعة الأرقام» checks that المراقبة also shows. Wording and thresholds
/// come from the web app's checks().
final class AuditEngineTests: XCTestCase {

    private let today = "2026-12-15"

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func ids(_ d: BattalionData) -> [String] {
        AuditEngine.findings(d, today: today).map { $0.id }
    }

    func testCleanDocumentHasNothing() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"],
                   "ings":[{"n":"لحمة","s":"b","q":2,"p":150}]}]}
        """)
        XCTAssertEqual(ids(d), [])
    }

    func testMealWithoutEatersOrDate() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "meals":[{"id":"m1","date":"","t":"l","name":"وجبة","total":300,"eaters":[]}]}
        """)
        let got = ids(d)
        XCTAssertTrue(got.contains("audit:eaters:m1"))
        XCTAssertTrue(got.contains("audit:date:m1"))
        // a supported meal is allowed to have no eaters
        let supported = try doc("""
        {"per":3,"meals":[{"id":"m2","date":"2026-12-15","t":"l","name":"مدعومة","total":100,"sub":true,"eaters":[]}]}
        """)
        XCTAssertFalse(ids(supported).contains("audit:eaters:m2"))
    }

    func testDuplicateByDayTypeAndName() throws {
        let d = try doc("""
        {"per":3,
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]},
                  {"id":"m2","date":"2026-12-15","t":"l","name":"غدا","total":310,"eaters":["o1"]}]}
        """)
        // the audit duplicate key ignores the amount, so the second one is flagged
        XCTAssertTrue(ids(d).contains("audit:dup:m2"))
    }

    func testIncompatibleUnitsAreFlagged() throws {
        let d = try doc("""
        {"per":3,
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-01"},
                 {"item":"أرز","unit":"شيكارة","qty":1,"total":900,"paid":900,"p":3,"d":"2026-12-05"}]}
        """)
        XCTAssertTrue(ids(d).contains("audit:units:أرز"))
    }

    func testSupplierOverpaymentAndCustodyDebt() throws {
        let d = try doc("""
        {"per":3,
         "sp":[{"who":"مورد الخضار","a":250,"d":"2026-12-15","p":3}],
         "cl":[{"k":"ret","who":"محمود","a":50,"d":"2026-12-15","p":3}]}
        """)
        let got = ids(d)
        XCTAssertTrue(got.contains("audit:over:مورد الخضار"))
        XCTAssertTrue(got.contains("audit:custody:محمود"))
    }

    func testIndirectCostsWithNoMeals() throws {
        // incidentals, not gas: gas is no longer a typed figure, and the finding is about a
        // pool of incidentals with no meals to spread it over
        let d = try doc("""
        {"per":3,"misc":150,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}]}
        """)
        XCTAssertTrue(ids(d).contains("audit:indirect"))
    }

    func testCountedDrawerAgainstTheBooks() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "days":[{"d":"2026-12-15","cnt":900,"exp":1000,"cash":1000,"inn":0,"out":0,"net":0,"gap":0,"n":0,"by":""}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let count = try XCTUnwrap(findings.first { $0.id == "audit:count" })
        XCTAssertEqual(count.severity, "bad")
        XCTAssertTrue(count.title.contains("عجز"))
    }

    func testMonitorShowsTheAuditChecksToo() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":[]}]}
        """)
        let monitorIDs = MonitorEngine.findings(d, today: today).map { $0.id }
        XCTAssertTrue(monitorIDs.contains("audit:eaters:m1"))
    }
}
