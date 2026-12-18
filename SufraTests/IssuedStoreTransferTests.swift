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
}
