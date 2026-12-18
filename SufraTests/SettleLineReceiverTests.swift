import XCTest
@testable import Sufra

/// بندان اتأكدوا بالتست مش بالتعديل: ٤٩ (سطر التصفية ممنوع يتمسح من المصروف)
/// و٣١ (اسم اللي استلم الفلوس بيوصل لدفتر الخزنة). التست هنا بيثبّت السلوك اللي المفروض يفضل.
final class SettleLineReceiverTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    // MARK: ٤٩ — سطر التصفية ممنوع يتمسح من المصروف

    /// المسح من شاشة المصروف بيمسح الصف من `sp`، وسطر التصفية نصّه التاني في `settle`: مسحه
    /// بيسيب تصفية مدفوعة بلا فلوس ورا. الرفض لازم يكون على سطر التصفية، والسطر العادي لازم يعدي.
    func testASettleLineCannotBeDeletedButAnOrdinarySpendCan() throws {
        let fixture = """
        {"per":3,"cash0":5000,
         "sp":[{"id":"x1","who":"محمود","a":100,"d":"2026-12-10","p":3,"k":"settle","why":"تصفية"},
               {"id":"x2","who":"مورد","a":50,"d":"2026-12-11","p":3}]}
        """
        let d = try doc(try raw(fixture))
        XCTAssertEqual(d.spends.count, 2)
        let settleLine = try XCTUnwrap(d.spends.first { $0.k == "settle" })
        let ordinary = try XCTUnwrap(d.spends.first { $0.k != "settle" })
        XCTAssertNotNil(SpendEngine.deleteProblem(settleLine, currentPeriod: 3),
                        "a settle's own line is not a spend to delete")
        XCTAssertNil(SpendEngine.deleteProblem(ordinary, currentPeriod: 3),
                     "and the refusal is about the settle, not about every line")
    }

    // MARK: ٣١ — اسم اللي استلم بيوصل لدفتر الخزنة

    /// الشاشة بتسأل «الفلوس استلمها مين؟» وتكتب الاسم على الصف. الدفتر لازم يقوله، وإلا السؤال
    /// مالوش لازمة. والخزنة هي الافتراضي، فمايتكتبش كأنه خبر.
    func testTheLedgerSaysWhoReceivedTheMoney() throws {
        let fixture = """
        {"per":3,"cash0":5000,
         "pays":[{"id":"c1","o":"o1","n":"محمود","a":300,"d":"2026-12-10","r":"سيد"},
                 {"id":"c2","o":"o1","n":"محمود","a":200,"d":"2026-12-11","r":"الخزنة"}]}
        """
        let d = try doc(try raw(fixture))
        let lines = FinanceEngine.ledgerRows(d, today: "2026-12-31").map { $0.t }
        XCTAssertTrue(lines.contains { $0.contains("استلمها سيد") },
                      "the name he typed reaches the till's own line")
        XCTAssertFalse(lines.contains { $0.contains("استلمها الخزنة") },
                       "the drawer is the default, not news")
        XCTAssertEqual(try XCTUnwrap(d.pays.first { $0.id == "c1" }).receivedBy, "سيد",
                       "what is written is what is read")
    }
}
