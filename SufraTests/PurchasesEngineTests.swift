import XCTest
@testable import Sufra

/// Figures are cross-checked against the web app's own vp() over this fixture: prices are
/// converted to the item's first unit, then last / min / max / average and the
/// cheapest supplier by that supplier's own average.
final class PurchasesEngineTests: XCTestCase {

    private let fixture = """
    {
      "per": 3,
      "buys": [
        {"id":"b1","item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":800,"who":"مورد الأرز","p":3,"d":"2026-12-05"},
        {"id":"b2","item":"أرز","unit":"جرام","qty":500,"total":20,"paid":20,"who":"مورد تاني","p":3,"d":"2026-12-10"},
        {"id":"b3","item":"أرز","unit":"كيلو","qty":10,"total":350,"paid":350,"who":"مورد الأرز","p":3,"d":"2026-12-08"},
        {"id":"b4","item":"لحمة","unit":"كيلو","qty":10,"total":4300,"paid":2000,"who":"مورد اللحوم","p":3,"d":"2026-12-06"},
        {"id":"b5","item":"صابون","unit":"قطعه","qty":5,"total":100,"paid":100,"k":"m","cu":"محمود","p":3,"d":"2026-12-02","ph":["ph1","ph2"]}
      ],
      "cl": [
        {"k":"adv","who":"محمود","a":120,"d":"2026-12-15","p":3},
        {"k":"adv","who":"سيد","a":40,"d":"2026-12-14","p":3}
      ]
    }
    """

    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
    }

    private func row(_ rows: [PriceRow], _ item: String) throws -> PriceRow {
        try XCTUnwrap(rows.first { $0.item == item }, "no price row for \(item)")
    }

    func testPriceHistory() throws {
        let rows = PurchasesEngine.priceHistory(try doc())
        XCTAssertEqual(rows.count, 3)

        let rice = try row(rows, "أرز")
        XCTAssertEqual(rice.unit, "كيلو")
        XCTAssertEqual(rice.points.count, 3)
        // 500 جرام at 20 is half a kilo, so 40 a kilo
        XCTAssertEqual(rice.last, 40, accuracy: 0.001)
        XCTAssertEqual(rice.min, 32, accuracy: 0.001)
        XCTAssertEqual(rice.max, 40, accuracy: 0.001)
        XCTAssertEqual(rice.avg, 107.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(rice.cheapestWho, "مورد الأرز")
        XCTAssertEqual(rice.cheapestPrice, 33.5, accuracy: 0.001)

        let meat = try row(rows, "لحمة")
        XCTAssertEqual(meat.last, 430, accuracy: 0.001)
        XCTAssertEqual(meat.avg, 430, accuracy: 0.001)

        let soap = try row(rows, "صابون")
        XCTAssertEqual(soap.last, 20, accuracy: 0.001)
    }

    func testPurchasesGroupedByDayNewestFirst() throws {
        let days = PurchasesEngine.dayGroups(try doc())
        XCTAssertEqual(days.map { $0.d },
                       ["2026-12-10", "2026-12-08", "2026-12-06", "2026-12-05", "2026-12-02"])
        XCTAssertEqual(days[0].total, 20, accuracy: 0.001)
        XCTAssertEqual(days[2].total, 4300, accuracy: 0.001)
        XCTAssertEqual(days[4].rows.count, 1)
        XCTAssertEqual(days[4].rows[0].ph.count, 2)
    }

    /// Only the paid part comes out of the drawer, and nothing does when a
    /// custody paid it — the same rule cash() applies.
    func testWhatLeavesTheDrawer() throws {
        let d = try doc()
        let part = try XCTUnwrap(d.buys.first { $0.id == "b4" })
        let custody = try XCTUnwrap(d.buys.first { $0.id == "b5" })
        XCTAssertEqual(PurchasesEngine.drawerOut(part), 2000, accuracy: 0.001)
        XCTAssertEqual(PurchasesEngine.drawerOut(custody), 0, accuracy: 0.001)
        XCTAssertEqual(PurchasesEngine.label(part), "أكل")
        XCTAssertEqual(PurchasesEngine.label(custody), "نثريات")
    }

    func testSuppliersAndCustodyNames() throws {
        let d = try doc()
        XCTAssertEqual(PurchasesEngine.suppliers(d).first, "مورد اللحوم")
        XCTAssertEqual(PurchasesEngine.custodyNames(d), ["محمود", "سيد"])
    }

    /// The row the app writes has to decode back with every field the web app reads.
    func testWrittenRowReadsBack() throws {
        let json = """
        {"id":"x1","item":"سكر","unit":"كيلو","qty":2,"total":70,"cnt":null,"d":"2026-12-15",
         "k":"f","paid":70,"cu":"","p":3,"at":1766000000000,"who":"بقال","by":"مسؤول الميس","ph":[]}
        """
        let b = try JSONDecoder().decode(Buy.self, from: Data(json.utf8))
        XCTAssertEqual(b.id, "x1")
        XCTAssertEqual(b.item, "سكر")
        XCTAssertEqual(b.total, 70, accuracy: 0.001)
        XCTAssertEqual(b.k, "f")
        XCTAssertEqual(b.who, "بقال")
        XCTAssertEqual(b.by, "مسؤول الميس")
        XCTAssertEqual(b.per, 3, accuracy: 0.001)
        XCTAssertTrue(b.ph.isEmpty)
        XCTAssertNil(b.cnt)
    }

    /// بند ٤٣: الرفض بيتفرّق. صف بضاعته اتاكلت ليه جملته، وصف اتدفع عليه ليه جملة تانية، والصف
    /// السليم بيتسمح. المخزون هنا ١٠ كيلو أرز، والوجبة أكلت ٨، فالباقي ٢ أقل من الصف كله.
    func testDeleteRefusalTellsEatenFromPaid() throws {
        func make(paid: Double, eaten: Double) throws -> BattalionData {
            let json = """
            {"per":3,
             "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":1000,"paid":\(paid),"who":"مورد الأرز","p":3,"d":"2026-12-02"}],
             "meals":[{"date":"2026-12-14","name":"غدا","total":800,"eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":\(eaten)}]}]}
            """
            return try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        }
        let buy = Buy(id: "b1", item: "أرز", unit: "كيلو", qty: 10, total: 1000, cnt: nil,
                      d: "2026-12-02", k: nil, paid: 0, cu: "", per: 3, at: nil,
                      who: "مورد الأرز", by: "", ph: [])

        let eaten = try make(paid: 0, eaten: 8)
        let eatenReason = PurchaseDeleteGuard.refusal(doc: eaten, buyID: buy.id)
        XCTAssertNotNil(eatenReason)
        XCTAssertTrue(eatenReason?.contains("اتاكلت") == true, "the sentence says the row has been eaten")
        XCTAssertFalse(eatenReason?.contains("اتدفع") == true, "and it is not the money sentence")

        let paidDoc = try make(paid: 500, eaten: 0)
        let paidReason = PurchaseDeleteGuard.refusal(doc: paidDoc, buyID: buy.id)
        XCTAssertNotNil(paidReason)
        XCTAssertTrue(paidReason?.contains("اتدفع على المشتريات") == true, "the money sentence")
        XCTAssertFalse(paidReason?.contains("اتاكلت") == true, "and it is not the eaten sentence")

        let clean = try make(paid: 0, eaten: 0)
        XCTAssertNil(PurchaseDeleteGuard.refusal(doc: clean, buyID: buy.id))
    }

    /// نسخة قديمة من الصف مش بتفتح باب المسح: اللي الحراسة بتقراه هو صف المستند، فالصف اللي على
    /// الشاشة لو كان قبله ومكتوب فيه صفر، المشتريات اللي عليها فلوس بتفضل مرفوضة.
    func testStaleRowCopyCannotAllowDelete() throws {
        let json = """
        {"per":3,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":1000,"paid":500,"who":"مورد الأرز","p":3,"d":"2026-12-02"}]}
        """
        let d = try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        // الصف زي ما الشاشة فتحته قبل ما السداد يتسجل
        let stale = Buy(id: "b1", item: "أرز", unit: "كيلو", qty: 10, total: 1000, cnt: nil,
                        d: "2026-12-02", k: nil, paid: 0, cu: "", per: 3, at: nil,
                        who: "مورد الأرز", by: "", ph: [])
        XCTAssertEqual(stale.paid, 0)
        let reason = PurchaseDeleteGuard.refusal(doc: d, buyID: stale.id)
        XCTAssertNotNil(reason)
        XCTAssertTrue(reason?.contains("اتدفع على المشتريات") == true, "the money sentence")
    }
}
