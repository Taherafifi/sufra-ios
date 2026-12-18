import XCTest
@testable import Sufra

/// الصرف بعد القفل: the kitchen's balance is read the way the screens read it — every issue the
/// document holds, less what the meals took — and a real month close does not take it away.
///
/// The read used to be limited to the current period while the meals it subtracted were not, so the
/// balance disappeared from the screen the day the month closed, with the goods still in the
/// kitchen. The count had the second problem: the store's count (`adj`) was read here as well as in
/// `StockEngine`, so one shortage showed on both stores.
final class IssuedStoreCarryTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func decoded(_ raw: [String: Any]) throws -> BattalionData {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(BattalionData.self, from: data)
    }

    private let fixture = """
    {"per":3,"cash0":0,
     "officers":[{"id":"o1","name":"أحمد","from":"2026-12-01"}],
     "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3,"d":"2026-12-02"}],
     "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"i","use":3}]}]}
    """

    /// The whole way through: صرف ١٠، وجبة أكلت ٣، قفل حقيقي للشهر، والرصيد ٧ بعد القفل — مقروء
    /// من نفس `IssueEngine.rows` اللي شاشة الصرف بتقرا منه.
    func testBalanceIsSevenAfterARealClose() throws {
        let before = try doc(fixture)
        let beforeRice = try XCTUnwrap(IssueEngine.rows(before).first { $0.item == "أرز" })
        XCTAssertEqual(beforeRice.issued, 10, accuracy: 0.001)
        XCTAssertEqual(beforeRice.usedInMeals, 3, accuracy: 0.001)
        XCTAssertEqual(beforeRice.balance, 7, accuracy: 0.001)

        let folded = try XCTUnwrap(MonthCloseEngine.fold(try raw(fixture), doc: before,
                                                         today: "2026-12-31", label: "شهر 3"))
        let after = try decoded(folded)
        XCTAssertEqual(after.per, 4, "الشهر ما اتقفلش")

        let rice = try XCTUnwrap(IssueEngine.rows(after).first { $0.item == "أرز" },
                                 "الصنف اختفى من شاشة الصرف بعد القفل")
        XCTAssertEqual(rice.issued, 10, accuracy: 0.001)
        XCTAssertEqual(rice.usedInMeals, 3, accuracy: 0.001)
        XCTAssertEqual(rice.balance, 7, accuracy: 0.001)
        XCTAssertEqual(IssueEngine.balance(after, item: "أرز"), 7, accuracy: 0.001)
    }

    /// And a second month that eats more keeps subtracting from the same carried figure.
    func testASecondMonthKeepsSubtractingFromTheCarriedBalance() throws {
        let before = try doc(fixture)
        let once = try decoded(try XCTUnwrap(MonthCloseEngine.fold(try raw(fixture), doc: before,
                                                                   today: "2026-12-31", label: "شهر 3")))
        XCTAssertEqual(IssueEngine.balance(once, item: "أرز"), 7, accuracy: 0.001)

        // January: another two kilos eaten, nothing newly issued
        var january = try raw(fixture)
        january["per"] = 4
        january["iss"] = [["k": "f", "item": "أرز", "unit": "كيلو", "qty": 10, "p": 3, "d": "2026-12-02"]]
        january["meals"] = [["date": "2027-01-10", "name": "غدا", "total": 200, "eaters": ["o1"],
                             "ings": [["n": "أرز", "s": "i", "use": 2]]]]
        january["usedI"] = ["أرز": 3]
        let januaryDoc = try decoded(january)
        XCTAssertEqual(IssueEngine.balance(januaryDoc, item: "أرز"), 5, accuracy: 0.001)

        let twice = try decoded(try XCTUnwrap(MonthCloseEngine.fold(january, doc: januaryDoc,
                                                                    today: "2027-01-31", label: "شهر 4")))
        XCTAssertEqual(IssueEngine.balance(twice, item: "أرز"), 5, accuracy: 0.001)
        XCTAssertEqual(IssueEngine.rows(twice).first { $0.item == "أرز" }?.usedInMeals ?? -1,
                       5, accuracy: 0.001)
    }

    /// One count, one store: the store's own count belongs to `StockEngine` and does not reach the
    /// issued row.
    func testTheStoreCountDoesNotReachTheIssuedStore() throws {
        let d = try doc("""
        {"per":3,"iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3}],"adj":{"أرز":1.5}}
        """)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.counted, 0, accuracy: 0.001)
        XCTAssertEqual(rice.actual, 10, accuracy: 0.001)
    }

    /// The issued store's own count still shows on its own row.
    func testTheIssuedStoresOwnCountStillShows() throws {
        let d = try doc("""
        {"per":3,"iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3}],"adjI":{"أرز":2}}
        """)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.counted, 2, accuracy: 0.001)
        XCTAssertEqual(rice.actual, 12, accuracy: 0.001)
    }

    /// هالك مخزن الصرف: كمية بصفر فلوس، بتخصم من الرصيد مرة واحدة.
    func testIssuedWasteTakesQuantityAndNoMoney() throws {
        let d = try doc("""
        {"per":3,
         "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"i","use":3}]}],
         "waste":[{"item":"أرز","qty":1,"src":"i","v":0,"mode":"d","p":3}]}
        """)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.issued, 10, accuracy: 0.001)
        XCTAssertEqual(rice.usedInMeals, 3, accuracy: 0.001)
        XCTAssertEqual(rice.spoiled, 1, accuracy: 0.001)
        XCTAssertEqual(rice.balance, 6, accuracy: 0.001, "٧ ناقص هلك ١ = ٦")
        XCTAssertEqual(rice.counted, 0, accuracy: 0.001, "الهالك كمية بصفر فلوس — مفيش فلوس بتتحرك")
        XCTAssertEqual(rice.actual, 6, accuracy: 0.001)
    }

    /// Waste taken out of the store is the store's, not the kitchen's.
    func testStoreWasteDoesNotTouchTheIssuedBalance() throws {
        let d = try doc("""
        {"per":3,
         "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"i","use":3}]}],
         "waste":[{"item":"أرز","qty":1,"src":"b","v":32,"mode":"d","p":3}]}
        """)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.spoiled, 0, accuracy: 0.001)
        XCTAssertEqual(rice.balance, 7, accuracy: 0.001)
    }

    /// The waste row stays in the document and nothing folds it away, so the balance is still 6
    /// after a real close — the loss moves the goods once and does not come back.
    func testIssuedWasteSurvivesTheClose() throws {
        let json = """
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"أحمد"}],
         "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"i","use":3}]}],
         "waste":[{"item":"أرز","qty":1,"src":"i","v":0,"mode":"d","p":3}]}
        """
        let before = try doc(json)
        XCTAssertEqual(IssueEngine.balance(before, item: "أرز"), 6, accuracy: 0.001)
        let folded = try XCTUnwrap(MonthCloseEngine.fold(try raw(json), doc: before,
                                                         today: "2026-12-31", label: "شهر 3"))
        let after = try decoded(folded)
        XCTAssertEqual(after.per, 4)
        XCTAssertEqual(IssueEngine.balance(after, item: "أرز"), 6, accuracy: 0.001)
        XCTAssertEqual(IssueEngine.rows(after).first { $0.item == "أرز" }?.spoiled ?? -1,
                       1, accuracy: 0.001)
    }

    /// A carry that came from two closed months is still one figure, and this month keeps
    /// subtracting from it.
    func testACarryFromTwoMonthsKeepsSubtracting() throws {
        var raw2 = try raw(fixture)
        raw2["per"] = 5
        raw2["usedI"] = ["أرز": 6]
        raw2["meals"] = [["date": "2027-02-10", "name": "غدا", "total": 200, "eaters": ["o1"],
                          "ings": [["n": "أرز", "s": "i", "use": 2]]]]
        let doc2 = try decoded(raw2)
        XCTAssertEqual(IssueEngine.rows(doc2).first { $0.item == "أرز" }?.usedInMeals ?? -1,
                       8, accuracy: 0.001, "٦ مرحّلة + ٢ الشهر ده")
        XCTAssertEqual(IssueEngine.balance(doc2, item: "أرز"), 2, accuracy: 0.001)

        let folded = try decoded(try XCTUnwrap(MonthCloseEngine.fold(raw2, doc: doc2,
                                                                    today: "2027-02-28", label: "شهر 5")))
        XCTAssertEqual(IssueEngine.balance(folded, item: "أرز"), 2, accuracy: 0.001)
        XCTAssertEqual(IssueEngine.rows(folded).first { $0.item == "أرز" }?.usedInMeals ?? -1,
                       8, accuracy: 0.001)
    }

    /// A carry bigger than what was ever issued is not a negative shelf: the balance stops at zero,
    /// and the excess is kept and named instead of being swallowed.
    func testACarryBiggerThanTheIssueStopsAtZero() throws {
        var raw3 = try raw(fixture)
        raw3["per"] = 5
        raw3["usedI"] = ["أرز": 12]
        raw3["meals"] = []
        let doc3 = try decoded(raw3)
        let rice = try XCTUnwrap(IssueEngine.rows(doc3).first { $0.item == "أرز" })
        XCTAssertEqual(rice.balance, 0, accuracy: 0.001, "مخزن مابينزلش تحت الصفر")
        XCTAssertEqual(rice.overUsed, 2, accuracy: 0.001, "الزيادة بتتسجل ماتضيعش")
        XCTAssertTrue(rice.isEmpty)
    }
}
