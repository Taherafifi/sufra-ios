import XCTest
@testable import Sufra

/// الرئيسية: the figures it shows must be the ones the other screens already
/// compute, so every number here is checked against the engine that owns it.
final class HomeEngineTests: XCTestCase {

    private let today = "2026-12-15"

    // MARK: - الحضور المتوقع

    /// Leave takes a man out of the expected list for the days it covers, and only those days.
    func testLeaveRemovesAnOfficerFromTheExpectedList() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
         "leaves":[{"o":"o3","from":"2026-12-14","to":"2026-12-16"}]}
        """)
        XCTAssertEqual(AttendanceEngine.away(d, "2026-12-15").map { $0.id }, ["o3"])
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "l"), ["o1", "o2"])
        XCTAssertTrue(AttendanceEngine.away(d, "2026-12-13").isEmpty, "the leave has not started")
        XCTAssertTrue(AttendanceEngine.away(d, "2026-12-17").isEmpty, "the leave has ended")
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-17", "l"), ["o1", "o2", "o3"])
        // «الموجودين» on the home card: the battalion less the men on leave, out of the battalion
        XCTAssertEqual(d.officers.count - AttendanceEngine.away(d, "2026-12-15").count, 2)
    }

    /// A meal the officer's pattern turns off is not his meal; a meal the pattern does not
    /// mention is. Only `false` excludes.
    func testMealPatternExcludesOnlyTheMealItTurnsOff() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"},
                     {"id":"o2","name":"سيد","pat":{"l":false}},
                     {"id":"o3","name":"كريم","pat":{"l":true}}]}
        """)
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "l"), ["o1", "o3"])
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "d"), ["o1", "o2", "o3"])
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "b"), ["o1", "o2", "o3"])
    }

    /// A list written for that date and meal wins over the leave and the pattern, and carries
    /// the guest count; a meal with no written list still comes from the rule.
    func testAWrittenAttendanceListWinsOverTheRule() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "leaves":[{"o":"o2","from":"2026-12-15","to":"2026-12-15"}],
         "att":{"2026-12-15|l":{"e":["o1","o2"],"g":2}}}
        """)
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "l"), ["o1", "o2"])
        XCTAssertEqual(AttendanceEngine.guests(d, "2026-12-15", "l"), 2, accuracy: 0.001)
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "d"), ["o1"], "no list written for dinner")
        XCTAssertEqual(AttendanceEngine.guests(d, "2026-12-15", "d"), 0, accuracy: 0.001)
    }

    /// A document with no attendance and no leave expects the whole battalion, and no guests.
    func testAnEmptyDocumentExpectsEveryOfficer() throws {
        let d = try doc("""
        {"per":3,"officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}]}
        """)
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "l"), ["o1", "o2"])
        XCTAssertEqual(AttendanceEngine.guests(d, "2026-12-15", "l"), 0, accuracy: 0.001)
        XCTAssertEqual(AttendanceEngine.key("2026-12-15", "l"), "2026-12-15|l")
    }

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        (try JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String: Any] ?? [:]
    }

    private let fixture = """
    {"per":3,"perStart":"2026-12-01","cash0":12000,"fee":100,"gas":150,
     "open":{"o1":25,"o2":-10},
     "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100},
                 {"id":"o2","name":"سيد","req":100,"dep":100},
                 {"id":"o3","name":"كريم","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"},
                  {"o":"o2","a":100,"cash":true,"folded":false,"d":"2026-12-02"},
                  {"o":"o3","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "odebt":[{"who":"مورد اللحوم","a":600}],
     "offGone":[{"dep":40,"how":"debt","a":75,"per":3}],
     "pays":[{"o":"o1","a":100,"d":"2026-12-10"},{"o":"o2","a":40,"d":"2026-12-15"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":600,"who":"مورد الأرز","p":3,"d":"2026-12-05"},
             {"id":"b2","item":"لحمة","unit":"كيلو","qty":10,"total":4300,"paid":4300,"who":"مورد اللحوم","p":3,"d":"2026-12-06"},
             {"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":80,"paid":80,"k":"m","p":3,"d":"2026-12-02"}],
     "sp":[{"who":"مورد الخضار","a":250,"d":"2026-12-15","p":3}],
     "mv":[{"dir":"in","a":150,"why":"فكة","d":"2026-12-15","p":3},{"dir":"out","a":40,"why":"تاكسي","d":"2026-12-15","p":3}],
     "cl":[{"k":"adv","who":"محمود","a":120,"d":"2026-12-15","p":3}],
     "short":[{"from":"عسكري الصالة","total":100,"pays":[{"a":30,"p":3}],"got":[{"v":20}]}],
     "ogas":[{"q":1,"uv":150}],
     "gasCylinders":[{"id":"c1","closed":false,"remainingCents":9000}],
     "mst":{},"mrem":{},"iss":[],
     "waste":[],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,"eaters":["o1","o2","o3"],
               "g":{"n":2,"mode":"c"},"gasShares":[{"id":"o1","cents":450}]}],
     "days":[],"ost":[],"used":{},"adj":{},
     "log":[{"t":1766000000000,"u":"طاهر","a":"تسجيل مشتريات أرز 800"}],
     "undo":[{"a":"حذف وجبة","t":1766000000000,"st":"{}"}]}
    """

    func testFiguresComeFromTheOtherEngines() throws {
        let d = try doc(fixture)
        let s = HomeEngine.snapshot(d, today: today, raw: try raw(fixture))

        // cash: FinanceEngine, the same figure اليومية shows
        XCTAssertEqual(s.cash, FinanceEngine.cash(d), accuracy: 0.01)
        // owed: only positive balances, the way the web adds them up
        let accounts = BalanceEngine.accounts(d)
        XCTAssertEqual(s.owedByOfficers,
                       (accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) } * 100).rounded() / 100,
                       accuracy: 0.01)
        // suppliers: only positive debts
        let debts = BalanceEngine.debts(d)
        XCTAssertEqual(s.supplierDebt,
                       (debts.values.reduce(0.0) { $0 + max(0, $1) } * 100).rounded() / 100,
                       accuracy: 0.01)
        XCTAssertEqual(s.stockValue, StockEngine.compute(d).totalValue, accuracy: 0.01)
        XCTAssertEqual(s.rate, (accounts.rate * 100).rounded() / 100, accuracy: 0.01)
        XCTAssertEqual(s.mealsCount, 1)
        XCTAssertEqual(s.mealsCost, 900, accuracy: 0.01)
        XCTAssertEqual(s.officerCount, 3)
    }

    func testTodayMealsAndTheNextUnrecordedOne() throws {
        let d = try doc(fixture)
        let s = HomeEngine.snapshot(d, today: today, raw: try raw(fixture))
        XCTAssertEqual(s.todayMeals.count, 1)
        XCTAssertEqual(s.todayMeals.first?.name, "غدا الضباط")
        // lunch is recorded, so the next one to register is breakfast
        XCTAssertEqual(HomeEngine.nextMealType(d, today: today), "b")
        XCTAssertNotNil(HomeEngine.mealOfType(d, today: today, type: "l"))
        XCTAssertNil(HomeEngine.mealOfType(d, today: today, type: "d"))
    }

    func testUndoComesFromTheStack() throws {
        let s = HomeEngine.snapshot(try doc(fixture), today: today, raw: try raw(fixture))
        XCTAssertTrue(s.canUndo)
        XCTAssertEqual(s.undoLabel, "حذف وجبة")

        let empty = try doc("""
        {"per":3,"officers":[{"id":"o1","name":"محمود","ph":"0100"}]}
        """)
        let s2 = HomeEngine.snapshot(empty, today: today, raw: [:])
        XCTAssertFalse(s2.canUndo)
        XCTAssertEqual(s2.undoLabel, "")
    }

    /// The two warnings moved into the review itself, with the screen that fixes each one, so the home
    /// row and المراقبة are one number and one answer. The rule is the same; only its home moved.
    func testTheReviewCoversNegativeStockAndAPriceJump() throws {
        let d = try doc("""
        {"per":3,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"who":"أ","p":3,"d":"2026-12-01"},
                 {"id":"b2","item":"أرز","unit":"كيلو","qty":10,"total":450,"paid":450,"who":"ب","p":3,"d":"2026-12-05"}],
         "meals":[{"id":"m1","date":"2026-12-06","t":"l","name":"غدا","total":0,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","use":30,"q":30,"p":0}]}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        let price = findings.first { $0.id.hasPrefix("priceup:") }
        XCTAssertEqual(price?.place, "المشتريات",
                       "the price jump names المشتريات, where the price is fixed")
        XCTAssertTrue(price?.title.contains("سعر أرز زاد") == true, "price jump missing: \(findings.map(\.title))")
        let stock = findings.first { $0.id.hasPrefix("stockneg:") }
        XCTAssertEqual(stock?.place, "المخزون",
                       "the negative stock names المخزون, where the count is corrected")
        XCTAssertTrue(stock?.title.contains("سالب") == true, "negative stock missing: \(findings.map(\.title))")
    }

    func testAuditCountsAreSplitBySeverity() throws {
        // a meal with no date is a bad finding, a repeated meal is a warning
        let d = try doc("""
        {"per":3,"perStart":"2026-12-14",
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "meals":[{"id":"m1","date":"","t":"l","name":"وجبة","total":300,"eaters":["o1"]},
                  {"id":"m2","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]},
                  {"id":"m3","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}]}
        """)
        let s = HomeEngine.snapshot(d, today: today, raw: [:])
        XCTAssertGreaterThan(s.badCount, 0, "expected at least one bad finding")
        XCTAssertGreaterThan(s.noteCount, 0, "expected at least one warning")
    }

    func testDayHeadingIsArabic() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Africa/Cairo") ?? .current
        let heading = HomeEngine.dayHeading(today, calendar: cal)
        XCTAssertTrue(heading.hasPrefix("النهارده ·"), heading)
        XCTAssertTrue(heading.contains("ديسمبر"), heading)
    }
}
