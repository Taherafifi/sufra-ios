import XCTest
@testable import Sufra

/// الصرف نقل حقيقي: اللي بيخرج من المخزون بيدخل الصرف، والمجموع مايتغيّرش.
/// بند ٢٤ — كوميت النقل.
final class IssuedStoreTransferTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let store = """
    {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}]}
    """

    func testAnIssueMovesTheGoodsInsteadOfCopyingThem() throws {
        let before = try doc(store)
        let movement = IssueEngine.stockOut(before, item: "أرز", unit: "كيلو", qty: 3, kind: "s")
        XCTAssertNil(movement.problem)
        let out = try XCTUnwrap(movement.used)
        XCTAssertEqual(out.qty, 3, accuracy: 1e-9)

        let after = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "used":{"أرز":3},
         "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}]}
        """)
        let inStore = try XCTUnwrap(StockEngine.compute(after).lines.first { $0.name == "أرز" }).qty
        let inKitchen = try XCTUnwrap(StockEngine.computeIssued(after).lines.first { $0.name == "أرز" }).qty
        XCTAssertEqual(inStore, 7, accuracy: 1e-9)
        XCTAssertEqual(inKitchen, 3, accuracy: 1e-9)
        XCTAssertEqual(inStore + inKitchen, 10, accuracy: 1e-9, "neither lost nor counted twice")
    }

    func testAnIncidentalIssueTakesNothingFromTheStore() throws {
        let before = try doc(store)
        let movement = IssueEngine.stockOut(before, item: "أرز", unit: "كيلو", qty: 3, kind: "m")
        XCTAssertNil(movement.used)
        XCTAssertNil(movement.problem)
    }

    func testAnIssueInAUnitThatDoesNotConvertIsRefused() throws {
        let before = try doc(store)
        let movement = IssueEngine.stockOut(before, item: "أرز", unit: "شيكارة", qty: 1, kind: "s")
        XCTAssertNil(movement.used)
        XCTAssertNotNil(movement.problem)
    }

    func testAnIssueOfSomethingTheStoreDoesNotHoldIsRefused() throws {
        let before = try doc(store)
        let movement = IssueEngine.stockOut(before, item: "سكر", unit: "كيلو", qty: 1, kind: "s")
        XCTAssertNil(movement.used)
        XCTAssertNotNil(movement.problem)
    }

    /// قرار طاهر (`#vu5b79`): صرف أكبر من المتاح بيترفض قبل الكتابة — واللي في حدود المتاح بيعدي.
    /// المخزن ١٠، اتصرف منهم ٣ (سجّلهم `used`)، فالباقي ٧.
    func testIssuingMoreThanTheShelfHoldsIsRefusedAndWhatFitsIsNot() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "used":{"أرز":3},
         "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}]}
        """)
        let over = IssueEngine.stockOut(d, item: "أرز", unit: "كيلو", qty: 8, kind: "s")
        XCTAssertNil(over.used, "nothing moves: the shelf does not hold 8")
        let problem = try XCTUnwrap(over.problem)
        XCTAssertTrue(problem.contains("أرز"), problem)
        XCTAssertTrue(problem.contains(NumberText.plain(8)), problem)
        XCTAssertTrue(problem.contains(NumberText.plain(7)), problem)

        // والمتاح بالظبط بيعدي: ٧ من ٧
        let fits = IssueEngine.stockOut(d, item: "أرز", unit: "كيلو", qty: 7, kind: "s")
        XCTAssertNil(fits.problem)
        XCTAssertEqual(fits.used?.qty ?? -1, 7, accuracy: 1e-9)
    }

    /// الصرف المجاني لصندوق النثريات مالوش مخزون بيتخصم، فمايتحسبش على حد.
    func testTheQuantityCheckDoesNotApplyToTheIncidentalStore() throws {
        let d = try doc(store)
        let movement = IssueEngine.stockOut(d, item: "أرز", unit: "كيلو", qty: 99, kind: "m")
        XCTAssertNil(movement.problem, "the incidental store has its own inventory")
        XCTAssertNil(movement.used)
    }
}
