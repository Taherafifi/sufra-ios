import XCTest
@testable import Sufra

/// رصيد الصرف عند القفل: مايختفيش. بند ٢٤ — الكوميت ٢.
final class IssuedStoreCloseTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self,
                                 from: try JSONSerialization.data(withJSONObject: raw))
    }

    private let book = """
    {"per":3,"perStart":"2026-12-01","cash0":1000,
     "officers":[{"id":"o1","name":"محمد"}],
     "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
     "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}],
     "used":{"أرز":3}}
    """

    /// صرف ٣ قبل القفل → بعد القفل الصرف لسه ٣، والمجموع مع المخزون لسه ١٠.
    func testTheIssuedBalanceSurvivesTheClose() throws {
        let before = try raw(book)
        let folded = try XCTUnwrap(MonthCloseEngine.fold(before, doc: try doc(before),
                                                         today: "2026-12-31", label: "قفل ديسمبر"))
        let after = try doc(folded)
        let kitchen = StockEngine.computeIssued(after).lines.first { $0.name == "أرز" }
        XCTAssertEqual(kitchen?.qty ?? -1, 3, accuracy: 1e-9, "الصرف بيترحّل كرصيد، مايختفيش")
        let store = StockEngine.compute(after).lines.first { $0.name == "أرز" }
        XCTAssertEqual(store?.qty ?? -1, 7, accuracy: 1e-9)
        XCTAssertEqual((store?.qty ?? 0) + (kitchen?.qty ?? 0), 10, accuracy: 1e-9,
                       "المجموع لسه ١٠ بعد القفل: مفيش بضاعة ظهرت ولا ضاعت")
    }
}
