import XCTest
@testable import Sufra

/// The numbers an officer sees on his own page. They come from the web app's
/// acc() rows, which the statement snapshot publishes as bal and bd
/// (o / n / op / pd), and from phOf() for each meal he ate.
final class OfficerEngineTests: XCTestCase {

    private let fixture = """
    {
      "per": 3, "perStart": "2026-12-01", "cash0": 12000, "fee": 100, "gas": 150,
      "open": {"o1": 25, "o2": -10},
      "officers": [{"id":"o1","name":"محمود","dep":100,"req":100},
                   {"id":"o2","name":"سيد","req":100},
                   {"id":"o3","name":"كريم","req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
      "offGone": [{"dep":40,"how":"debt","a":75,"per":3}],
      "pays": [{"o":"o1","a":100,"d":"2026-12-10","r":"الخزنة"},
               {"o":"o2","a":40,"d":"2026-12-15"}],
      "cl": [{"k":"adv","who":"محمود","a":40,"d":"2026-12-15","p":3,"sg":"2026-12-15","by":"مسؤول الميس","note":"عجز عدّ الخزنة"},
             {"k":"adv","who":"محمود","a":120,"d":"2026-12-14","p":3}],
      "buys": [{"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":80,"paid":80,"k":"m","p":3,"d":"2026-12-02"}],
      "meals": [
        {"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,"eaters":["o1","o2","o3"],
         "g":{"n":2,"mode":"c","who":"ضيوف الميس"}},
        {"id":"m2","date":"2026-12-14","t":"d","name":"عشا","total":400,"sub":true,"eaters":["o1","o2"]},
        {"id":"m3","date":"2026-12-13","t":"b","name":"فطار ضيوف","total":300,"eaters":["o1"],"g":{"n":3,"mode":"f"}},
        {"id":"m4","date":"2026-12-12","t":"l","name":"عزومة","total":200,"eaters":["o2"],"g":{"n":1,"mode":"o","host":"o2"}}
      ]
    }
    """

    /// Deleting an officer is checked before it is offered, and the block carries the money: the
    /// sheet shows every reason at once, each with its figure, instead of refusing after the press.
    func testDeletingAnOfficerNamesEverythingThatBlocksIt() throws {
        let d = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":300}],
         "deps":[{"o":"o1","a":300,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":100,"eaters":["o1"]}]}
        """.utf8))
        let problems = OfficerEngine.deleteProblems(d, officerID: "o1")
        XCTAssertEqual(problems.count, 2, "the meal and the money, both: \(problems)")
        XCTAssertTrue(problems[0].contains("وجبة"), problems[0])
        let money = problems[1]
        XCTAssertTrue(money.contains("300"), "the fee he paid is named: \(money)")
        XCTAssertTrue(money.contains("التصفية"), "and where it is settled: \(money)")

        let clean = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o9","name":"جديد","req":100}]}
        """.utf8))
        // فجوة الخروج الأولى (٢١ ديسمبر): «مفيش حاجة بينه وبين الميس» مش كفاية — لازم سطر تصفية
        // مدفوع، ولو أرقامه كلها صفر. من غير السطر ده الحذف كان بيعدي والمستند ماكانش فيه أثر.
        let withoutSettle = OfficerEngine.deleteProblems(clean, officerID: "o9")
        XCTAssertFalse(withoutSettle.isEmpty, "خرج من غير تصفية")
        XCTAssertTrue(withoutSettle.joined(separator: "\n").contains("تصفية"), withoutSettle.joined(separator: "\n"))

        let settled = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o9","name":"جديد","req":100}],
         "settles":[{"id":"s1","o":"o9","n":"جديد","net":0,"feePaid":0,"paid":true,
                     "d":"2026-12-15","why":"تصفية خروج"}]}
        """.utf8))
        XCTAssertTrue(OfficerEngine.deleteProblems(settled, officerID: "o9").isEmpty,
                      "a man with a paid settle and nothing else between him and the mess can go")
    }

    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
    }

    private func member(_ json: String) throws -> Member {
        try JSONDecoder().decode(Member.self, from: Data(json.utf8))
    }

    func testBalanceAndBreakdown() throws {
        let page = try XCTUnwrap(OfficerEngine.page(try doc(), officerID: "o1"))
        XCTAssertEqual(page.name, "محمود")
        // acc() over this exact fixture, with the equal share split over the three officers on
        // the roll and handed out in whole piastres: bal 339.99, own 255, nc 26.66
        // his standing figure: 339.99 of consumption less the 100 of أساسي he paid
        XCTAssertEqual(page.balance, 239.99, accuracy: 0.01)
        XCTAssertEqual(page.own, 255, accuracy: 0.01)
        XCTAssertEqual(page.indirect, 26.66, accuracy: 0.01)   // 80 of incidentals over the three on the roll, no gas: the typed gas figure is gone
        XCTAssertEqual(page.gas, 0, accuracy: 0.01, "no cylinder gas on his meals in this fixture")
        XCTAssertEqual(page.subsidy, 133.33, accuracy: 0.01)   // 400 of supported meals over the same three
        XCTAssertEqual(page.opening, 25, accuracy: 0.01)
        XCTAssertEqual(page.paid, 100, accuracy: 0.01)
        // every part of the breakdown, the subsidised share and the fee included, so the line
        // reaches the figure printed above it: 255 + 26.66 + 133.33 + 25 − 100 − 100
        XCTAssertEqual(OfficerEngine.breakdownTotal(page), 239.99, accuracy: 0.01)
        XCTAssertEqual(OfficerEngine.breakdownTotal(page), page.balance, accuracy: 0.01,
                       "the breakdown and the number it sits under are the same figure")
        XCTAssertEqual(OfficerEngine.balanceLabel(page.balance), "المتبقي عليك")
    }

    func testHisMealsCarryHisOwnShare() throws {
        let page = try XCTUnwrap(OfficerEngine.page(try doc(), officerID: "o1"))
        XCTAssertEqual(page.meals.count, 3)
        XCTAssertEqual(page.meals.map { $0.d }, ["2026-12-13", "2026-12-14", "2026-12-15"])
        XCTAssertEqual(page.meals[0].amount, 75, accuracy: 0.01)   // 300 / 4 with 3 guests
        XCTAssertEqual(page.meals[1].amount, 0, accuracy: 0.01)    // supported meal
        XCTAssertEqual(page.meals[2].amount, 180, accuracy: 0.01)  // 900 / 5 with 2 guests
        XCTAssertEqual(page.meals[2].typeLabel, "غداء")
        XCTAssertFalse(page.meals.contains { $0.isGuest })
    }

    /// A guest he hosted is his own line, charged on top of his share.
    func testHostedGuestsAreHisOwnLine() throws {
        let page = try XCTUnwrap(OfficerEngine.page(try doc(), officerID: "o2"))
        let guest = page.meals.filter { $0.isGuest }
        XCTAssertEqual(guest.count, 1)
        XCTAssertEqual(guest[0].amount, 100, accuracy: 0.01)       // 200 / 2 for one guest
        XCTAssertEqual(guest[0].typeLabel, "ضيوف")
        // 380 own + 133.33 of subsidy + 26.66 of incidentals − the 10 he was owed − the 40 he paid
        XCTAssertEqual(page.balance, 489.99, accuracy: 0.01)
    }

    func testPaymentsAndShortages() throws {
        let page = try XCTUnwrap(OfficerEngine.page(try doc(), officerID: "o1"))
        XCTAssertEqual(page.payments.count, 1)
        XCTAssertEqual(page.payments[0].amount, 100, accuracy: 0.01)
        XCTAssertEqual(page.lastPayment?.d, "2026-12-10")
        // only the count-deficit row carries sg; the older custody row is not his page's business
        XCTAssertEqual(page.custodies.count, 1)
        XCTAssertEqual(page.custodies[0].amount, 40, accuracy: 0.01)
        XCTAssertTrue(page.custodies[0].isShort)
        XCTAssertEqual(page.custodies[0].note, "عجز عدّ الخزنة")
    }

    func testWhichOfficerRowBelongsToTheAccount() throws {
        let d = try doc()
        let linked = try member(#"{"role":"officer","display_name":"مراد","officer_ref":"o1"}"#)
        XCTAssertEqual(OfficerEngine.officerID(d, member: linked), "o1")

        // الاسم لوحده مابيربطش (قرار طاهر ٢٠ ديسمبر): الربط برقم الضابط، والاسم عرض بس
        let byName = try member(#"{"role":"officer","display_name":"سيد"}"#)
        XCTAssertNil(OfficerEngine.officerID(d, member: byName),
                     "اسم من غير رقم مابيربطش — التخمين بيدفع لراجل غلط")

        let stranger = try member(#"{"role":"officer","display_name":"حد تاني"}"#)
        XCTAssertNil(OfficerEngine.officerID(d, member: stranger))

        let owner = try member(#"{"role":"owner","display_name":"طاهر"}"#)
        XCTAssertNil(OfficerEngine.officerID(d, member: owner))
    }

    func testBalanceLabels() {
        XCTAssertEqual(OfficerEngine.balanceLabel(0), "حسابك خالص")
        XCTAssertEqual(OfficerEngine.balanceLabel(-50), "ليك عند الميس")
        XCTAssertEqual(OfficerEngine.balanceLabel(50), "المتبقي عليك")
    }
}
