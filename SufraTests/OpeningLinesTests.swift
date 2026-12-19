import XCTest
@testable import Sufra

/// بند ٥٥: «بداية الحساب» كانت بتكتب في `books.*` — مكان مفيش محرك بيقراه.
///
/// الثلاث سطور (عهدة، عجز، دين مورد) كانت بتتكتب في `books.custody` و`books.shortage` و
/// `books.supplier`. الرقم كان بيظهر على الشاشة ومايدخلش أي إجمالي، فكل حساب بيقرا الميس كأنه
/// ماحطش حاجة.
final class OpeningLinesTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    private let empty = """
    {"per":3,"cash0":0,"books":{"open":false}}
    """

    func testACustodyLineLandsWhereTheAccountsReadIt() throws {
        let next = try XCTUnwrap(OpeningEngine.added(try raw(empty), kind: "custody", name: "محمود",
                                                     amount: 100, today: "2026-12-01", period: 3))
        let d = try doc(next)
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "محمود"), 100, accuracy: 0.001,
                       "the money is in his hands on every screen that reads custody")
        XCTAssertEqual(try XCTUnwrap(next["cl"] as? [[String: Any]]).count, 1)
        XCTAssertNil((next["books"] as? [String: Any])?["custody"],
                     "and nothing was written beside the books")
    }

    func testASupplierLineBecomesADebtTheCardCounts() throws {
        let next = try XCTUnwrap(OpeningEngine.added(try raw(empty), kind: "supplier", name: "مورد الأرز",
                                                     amount: 250, today: "2026-12-01", period: 3))
        let d = try doc(next)
        XCTAssertEqual(BalanceEngine.debts(d)["مورد الأرز"] ?? 0, 250, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.recon(d, stockValue: 0).supplierDebt, 250, accuracy: 0.001,
                       "and it reaches the card as money the mess owes")
    }

    func testAShortageLineIsCountedAsOwed() throws {
        let next = try XCTUnwrap(OpeningEngine.added(try raw(empty), kind: "shortage", name: "سيد",
                                                     amount: 40, today: "2026-12-01", period: 3))
        let d = try doc(next)
        XCTAssertEqual(BalanceEngine.shortagesOwed(d), 40, accuracy: 0.001)
    }

    /// سطر بلا اسم أو بلا مبلغ ما بيتكتبش: الصفر مش دين.
    func testAnEmptyLineWritesNothing() throws {
        XCTAssertNil(OpeningEngine.added(try raw(empty), kind: "custody", name: "  ",
                                         amount: 100, today: "2026-12-01", period: 3))
        XCTAssertNil(OpeningEngine.added(try raw(empty), kind: "custody", name: "محمود",
                                         amount: 0, today: "2026-12-01", period: 3))
        XCTAssertNil(OpeningEngine.added(try raw(empty), kind: "nonsense", name: "محمود",
                                         amount: 10, today: "2026-12-01", period: 3))
    }
}
