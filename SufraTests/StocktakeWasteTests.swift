import XCTest
@testable import Sufra

/// جرد موجّه: النقص بيتكتب هالك بسعره وبيخصم مرة واحدة، والزيادة تعديل من غير فلوس.
/// بنود: ٢٦، ٢٧، ٢٨.
final class StocktakeWasteTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// ١٠ كيلو بسعر ٣٢، اتعدّوا ٨: سطر هالك واحد بـ٦٤ جنيه، ومفيش تعديل معاه.
    func testAShortageIsOneWasteRowAtWhatItWasBoughtFor() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32,
                                                            counted: 8, period: 3))
        XCTAssertEqual(outcome.adj, 0, "no adjustment as well: that moved the stock twice")
        let waste = try XCTUnwrap(outcome.waste)
        XCTAssertEqual(waste["item"] as? String, "أرز")
        XCTAssertEqual(waste["src"] as? String, "b", "it came out of the store")
        XCTAssertEqual(waste["qty"] as? Double, 2, "how much was lost, as the store records it")
        XCTAssertEqual(waste["v"] as? Double, 64, "the loss is what it was bought for")
        XCTAssertEqual(waste["mode"] as? String, "d")
        XCTAssertEqual(outcome.loss, 64, accuracy: 1e-9)
        XCTAssertTrue(outcome.message.contains(NumberText.plain(64)), outcome.message)
    }

    /// والخصم مرة واحدة فعلًا: المخزون بعد الكتابة هو اللي اتعدّ بالظبط.
    func testTheStoreLandsOnTheCountedFigure() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "waste":[{"item":"أرز","qty":2,"src":"b","v":64,"mode":"d","p":3}]}
        """)
        let line = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(line.qty, 8, accuracy: 1e-9)
        // the money is written once, on the row the close distributes (BalanceEngine.wasteDistributed
        // reads exactly this figure, and it is the only waste row)
        let waste = try XCTUnwrap(d.waste.first)
        XCTAssertEqual(waste.value, 64, accuracy: 1e-9)
        XCTAssertEqual(d.waste.count, 1, "one row, so one charge")
    }

    /// زيادة: تعديل بس، مفيش فلوس.
    func testASurplusIsAnAdjustmentWithNoMoney() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32,
                                                            counted: 12, period: 3))
        XCTAssertEqual(outcome.adj, 2, accuracy: 1e-9)
        XCTAssertNil(outcome.waste, "a surplus is not a loss")
        XCTAssertEqual(outcome.loss, 0, accuracy: 1e-9)
    }

    /// عدّ مطابق: مفيش أي كتابة.
    func testACountThatMatchesTheBookWritesNothing() {
        XCTAssertNil(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32, counted: 10, period: 3))
    }

    /// ٢٦: التأكيد بيقول الصنف والفرق والفلوس قبل أي كتابة — والعملية نفسها مابتكتبش لوحدها.
    func testTheConfirmationNamesTheItemTheDifferenceAndTheMoney() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32,
                                                            counted: 8, period: 3))
        XCTAssertTrue(outcome.message.contains("أرز"), outcome.message)
        XCTAssertTrue(outcome.message.contains(NumberText.plain(8)), outcome.message)
        XCTAssertTrue(outcome.message.contains(NumberText.plain(2)), outcome.message)
        XCTAssertTrue(outcome.message.contains("جنيه"), outcome.message)
    }

    // MARK: - الجرد بالمصدر (٢٤، الكوميت ٣)

    /// نقص في صنف صرفه مجاني (مالوش سعر في المخزن): كمية بلا فلوس، على `adjI` مش `adj`، والهالك مصدره "i".
    func testAShortageOfAFreeIssueIsAQuantityWithNoMoney() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 3, unitCost: 0,
                                                            counted: 2, period: 3, source: .issued))
        XCTAssertEqual(outcome.key, "adjI", "the kitchen keeps its own count")
        XCTAssertEqual(outcome.adj, 0, "the waste row is the movement, not an adjustment as well")
        XCTAssertEqual(outcome.loss, 0, "a free issue has no price, so its waste has no money in it")
        let waste = try XCTUnwrap(outcome.waste)
        XCTAssertEqual(waste["src"] as? String, "i")
        XCTAssertEqual(waste["v"] as? Double, 0)
        XCTAssertEqual(waste["qty"] as? Double, 1)
    }

    /// وقرار طاهر: الرز اللي اتشرى بفلوس قيمته معاه في أي مخزن، وهلاكه بيتحمّل بتكلفته —
    /// في المطبخ زي المخزن بالظبط. ٣ كيلو بـ١٠، اتعدّوا ٢ ← الهالك جنيه واحد قيمته ١٠.
    func testAShortageOfBoughtGoodsInTheKitchenCarriesTheirValue() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 3, unitCost: 10,
                                                            counted: 2, period: 3, source: .issued))
        XCTAssertEqual(outcome.key, "adjI", "still the kitchen's own count")
        XCTAssertEqual(outcome.loss, 10, accuracy: 1e-9,
                       "a kilo of bought rice does not become free by moving to the kitchen")
        let waste = try XCTUnwrap(outcome.waste)
        XCTAssertEqual(waste["src"] as? String, "i")
        XCTAssertEqual(waste["v"] as? Double, 10)
        XCTAssertEqual(waste["qty"] as? Double, 1)
        XCTAssertTrue(outcome.message.contains(NumberText.plain(10)), outcome.message)
    }

    /// زيادة في الصرف: تعديل على `adjI`، ومفيش هالك.
    func testASurplusInTheKitchenAdjustsItsOwnCount() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 3, unitCost: 0,
                                                            counted: 4, period: 3, source: .issued))
        XCTAssertEqual(outcome.key, "adjI")
        XCTAssertEqual(outcome.adj, 1, accuracy: 1e-9)
        XCTAssertNil(outcome.waste)
    }

    /// ونفس العدّ في المخزون لسه على `adj` وبفلوس — المصدرين مابيتلخبطوش.
    func testTheStoreStillCountsOnItsOwnKeyWithMoney() throws {
        let outcome = try XCTUnwrap(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32,
                                                            counted: 8, period: 3, source: .store))
        XCTAssertEqual(outcome.key, "adj")
        XCTAssertEqual(outcome.loss, 64, accuracy: 1e-9)
    }
}
