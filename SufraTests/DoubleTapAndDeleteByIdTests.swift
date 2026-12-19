import XCTest
@testable import Sufra

/// item30A: الدوس مرتين على التحصيل ما يكتبش مرتين.
/// item40: حذف سداد المورد بالهوية — الصف اللي مالوش رقم ما يتمسحش برقم حد تاني.
final class DoubleTapAndDeleteByIdTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    // MARK: 30A — التحصيل مرة واحدة

    /// نفس الدفعة مرتين: الصفوف اللي بتتكتب مرة، والدرج بيتحرك مرة.
    func testTheSameCollectionPressedTwiceWritesOnce() throws {
        let start = try raw("""
        {"per":3,"cash0":1000,"officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}]}
        """)
        let rows = [(officer: "o1", name: "محمود", amount: 300.0),
                    (officer: "o2", name: "سيد", amount: 200.0)]

        let first = PaymentsEngine.collected(start, batch: "b1", rows: rows,
                                             day: "2026-12-10", receiver: "الخزنة")
        XCTAssertEqual(first.written, 2)
        let cashOnce = FinanceEngine.cash(try doc(first.doc))

        // the same form, pressed again before the key changes
        let second = PaymentsEngine.collected(first.doc, batch: "b1", rows: rows,
                                              day: "2026-12-10", receiver: "الخزنة")
        XCTAssertEqual(second.written, 0, "nothing new: the rows are already there")
        XCTAssertEqual(try XCTUnwrap(second.doc["pays"] as? [[String: Any]]).count, 2,
                       "two rows, not four")
        XCTAssertEqual(FinanceEngine.cash(try doc(second.doc)), cashOnce, accuracy: 0.001,
                       "and the drawer moved once")

        // a genuinely new collection gets its own key and does write
        let third = PaymentsEngine.collected(second.doc, batch: "b2", rows: rows,
                                             day: "2026-12-11", receiver: "الخزنة")
        XCTAssertEqual(third.written, 2, "a second, different collection is a second collection")
    }

    // MARK: item40 — الحذف بالهوية

    /// صف بلا رقم ما يتمسحش: البحث بـ«» بيلاقي أول صف بلا رقم، وهو سداد تاني.
    func testARowWithoutAnIdIsNotDeletedByIdentity() throws {
        let fixture = """
        {"per":3,"cash0":0,
         "sp":[{"who":"مورد أ","a":100,"d":"2026-12-02","p":3},
               {"who":"مورد ب","a":200,"d":"2026-12-03","p":3},
               {"id":"x9","who":"مورد ج","a":300,"d":"2026-12-04","p":3}]}
        """
        let start = try raw(fixture)
        let d = try doc(start)
        let legacy = try XCTUnwrap(d.spends.first)
        XCTAssertTrue(legacy.id.isEmpty)
        XCTAssertNotNil(SpendEngine.removeProblem(legacy), "a row with no id cannot be named")

        let attempt = SpendEngine.removal(start, id: legacy.id, label: "سداد", at: 1000)
        XCTAssertFalse(attempt.removed, "nothing is deleted")
        XCTAssertEqual(try XCTUnwrap(attempt.doc["sp"] as? [[String: Any]]).count, 3,
                       "the other supplier's payment is still there")
    }

    /// والصف اللي ليه رقم بيتمسح هو بالظبط، ومش جاره.
    func testTheRowWithAnIdIsTheOneDeleted() throws {
        let start = try raw("""
        {"per":3,"cash0":0,
         "sp":[{"id":"x1","who":"مورد أ","a":100,"d":"2026-12-02","p":3},
               {"id":"x2","who":"مورد ب","a":200,"d":"2026-12-03","p":3}]}
        """)
        let out = SpendEngine.removal(start, id: "x2", label: "سداد مورد ب", at: 1000)
        XCTAssertTrue(out.removed)
        let left = try XCTUnwrap(out.doc["sp"] as? [[String: Any]])
        XCTAssertEqual(left.count, 1)
        XCTAssertEqual(left.first?["id"] as? String, "x1", "the neighbour stays")
        XCTAssertEqual(try XCTUnwrap(out.doc["trash"] as? [[String: Any]]).count, 1,
                       "and the deleted row is in the trash, not gone")
    }
}

/// الدفعة نفسها على قايمة مدفوعات مقروءة من مكان تاني (شاشة بتقرا `pays` بقارئ محروس قبل ما
/// تكتب): نفس القرار، نفس المنع.
final class CollectedRowsTests: XCTestCase {

    func testTheSameBatchOnAReadListWritesOnce() {
        let rows = [(officer: "o1", name: "محمود", amount: 300.0)]
        let first = PaymentsEngine.collectedRows([], batch: "b1", rows: rows,
                                                 day: "2026-12-10", receiver: "الخزنة")
        XCTAssertEqual(first.written, 1)
        let second = PaymentsEngine.collectedRows(first.rows, batch: "b1", rows: rows,
                                                  day: "2026-12-10", receiver: "الخزنة")
        XCTAssertEqual(second.written, 0)
        XCTAssertEqual(second.rows.count, 1)
    }
}
