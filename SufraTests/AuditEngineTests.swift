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

    /// A count matched when it was taken, then money arrived. Nothing is missing, so the audit
    /// must stay quiet: comparing the saved count against the drawer as it stands now reported a
    /// shortage for money that was sitting right there, and a man who sees that learns to ignore
    /// the whole review.
    func testCountThatMatchedStaysCleanWhenMoneyArrivesAfterIt() throws {
        let counted = try doc("""
        {"per":3,"cash0":500,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "days":[{"d":"2026-12-15","cnt":500,"exp":500,"gap":0,"cash":500}]}
        """)
        XCTAssertFalse(ids(counted).contains("audit:count"))

        let after = try doc("""
        {"per":3,"cash0":500,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-15"}],
         "days":[{"d":"2026-12-15","cnt":500,"exp":500,"gap":0,"cash":500}]}
        """)
        // the same 100 the count could not have known about
        XCTAssertFalse(ids(after).contains("audit:count"))
    }

    /// The other side of the same rule: a count that really was short is still named, and by its
    /// own figure. Freezing the expected cash must not make a wrong count disappear.
    func testCountThatIsShortIsStillNamed() throws {
        let d = try doc("""
        {"per":3,"cash0":500,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "days":[{"d":"2026-12-15","cnt":450,"exp":500,"gap":0}]}
        """)
        let found = AuditEngine.findings(d, today: today).first { $0.id == "audit:count" }
        XCTAssertNotNil(found)
        XCTAssertEqual(found?.severity, "bad")
        XCTAssertTrue(found?.title.contains("عجز") == true)
        XCTAssertTrue(found?.title.contains("50") == true)
    }

    /// A gap the close already allocated is explained by its rows, not an open shortage.
    func testAllocatedGapIsNotAnOpenShortage() throws {
        let d = try doc("""
        {"per":3,"cash0":500,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "cl":[{"id":"c1","k":"adv","who":"محمود","a":50,"d":"2026-12-15","p":3}],
         "days":[{"d":"2026-12-15","cnt":450,"exp":500,"gap":-50,"dg":-50}]}
        """)
        XCTAssertFalse(ids(d).contains("audit:count"))
    }

    /// A clean book records the fee where it belongs: a cash deposit row. With only the officer's
    /// `dep` field the drawer never received the money, and that is a finding of its own below.
    func testCleanDocumentHasNothing() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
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

    /// A payment bigger than what the man owes at that moment is a fault the screen has to name:
    /// 500 paid against 300 of charges.
    /// A fee the books treat as paid with nothing in the drawer: the settle spends it as money the
    /// mess is holding, so مراجعة الأرقام has to name the man and the figure instead of letting the
    /// two readings disagree silently.
    func testAFeeWithNothingInTheDrawerIsNamed() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":100}]}
        """)
        let hit = try XCTUnwrap(AuditEngine.findings(d, today: today).first { $0.id == "audit:feeindrawer:o1" })
        XCTAssertEqual(hit.severity, "bad")
        XCTAssertTrue(hit.title.contains("محمود"), hit.title)
        XCTAssertTrue(hit.title.contains("100"), "the figure is named: \(hit.title)")
        XCTAssertEqual(hit.place, "الضباط")

        // the same fee, recorded where it belongs: the finding is gone
        let recorded = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """)
        XCTAssertFalse(AuditEngine.findings(recorded, today: today)
            .contains { $0.id == "audit:feeindrawer:o1" },
                       "the money reached the box, so there is nothing to name")

        // folded into المرحّل by a close: it reached the box then, so it is not this finding
        let folded = try doc("""
        {"per":3,"cash0":100,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":true,"d":"2026-12-02"}]}
        """)
        XCTAssertFalse(AuditEngine.findings(folded, today: today)
            .contains { $0.id == "audit:feeindrawer:o1" },
                       "a folded deposit is money that came in and is in المرحّل now")
    }

    func testAPaymentBiggerThanWhatHeOwesIsFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}],
         "pays":[{"o":"o1","a":500,"d":"2026-12-10"}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "audit:payover:o1" })
        XCTAssertTrue(hit.title.contains("500"), hit.title)
        XCTAssertTrue(hit.why.contains("200"), "the excess is named: \(hit.why)")

        // paying part of what he owes is not a fault
        let fine = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}],
         "pays":[{"o":"o1","a":200,"d":"2026-12-10"}]}
        """)
        XCTAssertFalse(ids(fine).contains("audit:payover:o1"))
    }

    /// A purchase dated outside the open period, before it started or after today.
    func testAPurchaseDatedOutsideThePeriodIsFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":10,"paid":10,"p":3,"d":"2026-11-20"},
                 {"id":"b2","item":"سكر","unit":"كيلو","qty":1,"total":10,"paid":10,"p":3,"d":"2027-01-05"},
                 {"id":"b3","item":"عدس","unit":"كيلو","qty":1,"total":10,"paid":10,"p":3,"d":"2026-12-10"}]}
        """)
        let got = ids(d)
        XCTAssertTrue(got.contains("audit:outperiod:b1"), "dated before the period started")
        XCTAssertTrue(got.contains("audit:future:b2"), "dated after today")
        XCTAssertFalse(got.contains("audit:outperiod:b3"), "inside the period, not a fault")
    }

    /// Two identical payment rows for the same man on the same day are both counted and nothing
    /// says so. The same amount on another day is two real payments.
    func testTheSamePaymentTwiceOnOneDayIsFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}],
         "pays":[{"o":"o1","a":100,"d":"2026-12-10"},{"o":"o1","a":100,"d":"2026-12-10"}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id.hasPrefix("audit:paydup:") })
        XCTAssertTrue(hit.title.contains("محمود"), hit.title)
        XCTAssertTrue(hit.title.contains("مرتين"), hit.title)

        let other = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}],
         "pays":[{"o":"o1","a":100,"d":"2026-12-10"},{"o":"o1","a":100,"d":"2026-12-11"}]}
        """)
        XCTAssertFalse(ids(other).contains { $0.hasPrefix("audit:paydup:") }, "two payments on two days")
    }

    /// The same officer twice on one meal is charged for it twice.
    func testTheSameOfficerTwiceOnOneMealIsFlagged() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1","o1"]}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "audit:eaterdup:m1:o1" })
        XCTAssertTrue(hit.title.contains("محمود"), hit.title)
        XCTAssertTrue(hit.title.contains("مرتين"), hit.title)
    }

    /// Two cylinders in one month is either a duplicate entry or gas spread over two.
    func testMoreThanOneCylinderInAMonthIsFlagged() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "buys":[{"id":"g1","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-02"},
                 {"id":"g2","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-12"}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "audit:cylinders" })
        XCTAssertTrue(hit.title.contains("2"), hit.title)

        let one = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "buys":[{"id":"g1","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-02"}]}
        """)
        XCTAssertFalse(ids(one).contains("audit:cylinders"))
    }

    /// A row with no name says so in words: a blank after «لـ» reads as a fault in the screen.
    func testAnUnnamedExpenseIsNamedInWords() throws {
        let d = try doc("""
        {"per":3,"sp":[{"who":"","a":100,"d":"2026-12-10","p":3}]}
        """)
        let findings = AuditEngine.findings(d, today: today)
        let hit = try XCTUnwrap(findings.first { $0.id == "audit:over:من غير اسم" })
        XCTAssertTrue(hit.title.contains("من غير اسم"), hit.title)
        XCTAssertFalse(hit.title.contains("لـ  "), "no blank where the name goes: \(hit.title)")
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
        {"per":3,
         "buys":[{"id":"b1","item":"صابون","unit":"قطعه","qty":1,"total":150,"paid":150,
                  "k":"m","p":3,"d":"2026-12-02"}],
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}]}
        """)
        XCTAssertTrue(ids(d).contains("audit:indirect"))
    }

    func testCountedDrawerAgainstTheBooks() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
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
