import XCTest
@testable import Sufra

/// بند ٦٦: تعديل الصرف لازم يحرّك المخزون بنفس الفرق.
///
/// المخزون بينزل بـ`used`، و`used` بيتكتب مرة واحدة وقت تسجيل الصرف. التعديل كان بيغيّر الصف
/// بس: صرف اتعدّل من ٣ لـ١٠ والمخزون لسه ناقص ٣، واتعدّل لـ١ لسه ناقص ٣ برضه.
final class IssueEditTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// ١٠ كيلو أرز، منهم ٣ اتصرفوا (الصف في `iss` والكمية في `used`)، فالباقي على الرف ٧.
    private func recorded() throws -> BattalionData {
        try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "used":{"أرز":3},
         "iss":[{"id":"x1","k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}],
         "ost2":[]}
        """)
    }

    private func issue(_ d: BattalionData) throws -> Issue {
        try XCTUnwrap(d.issues.first)
    }

    // MARK: لفوق

    func testEditingUpMovesTheShelfByTheDifference() throws {
        let d = try recorded()
        XCTAssertEqual(StockEngine.storeLines(d).lines.first { $0.name == "أرز" }?.qty ?? -1, 7,
                       accuracy: 1e-9)
        let outcome = IssueEngine.editedUsed(d, old: try issue(d), item: "أرز", unit: "كيلو",
                                             qty: 10, kind: "s")
        XCTAssertNil(outcome.problem, "10 out of 10 is a full shelf, and it is allowed")
        let used = try XCTUnwrap(outcome.used)
        XCTAssertEqual(used["أرز"] ?? -1, 10, accuracy: 1e-9,
                       "the store now carries the new figure, not the old one on top of it")
    }

    // MARK: لتحت

    func testEditingDownGivesTheShelfBack() throws {
        let d = try recorded()
        let outcome = IssueEngine.editedUsed(d, old: try issue(d), item: "أرز", unit: "كيلو",
                                             qty: 1, kind: "s")
        XCTAssertNil(outcome.problem)
        let used = try XCTUnwrap(outcome.used)
        XCTAssertEqual(used["أرز"] ?? -1, 1, accuracy: 1e-9, "9 kilos are back on the shelf")
    }

    // MARK: الرفض

    func testEditingAboveWhatTheShelfHoldsIsRefused() throws {
        let d = try recorded()
        let outcome = IssueEngine.editedUsed(d, old: try issue(d), item: "أرز", unit: "كيلو",
                                             qty: 12, kind: "s")
        XCTAssertNil(outcome.used, "nothing moves")
        let problem = try XCTUnwrap(outcome.problem)
        XCTAssertTrue(problem.contains(NumberText.plain(12)), problem)
        // the shelf with the old issue given back is what the refusal names
        XCTAssertTrue(problem.contains(NumberText.plain(10)), problem)
    }

    // MARK: تغيير الصنف

    /// التعديل لصنف تاني: الصنف القديم بيرجع للرف، والجديد بيتخصم من رفّه هو.
    func testEditingToAnotherItemGivesTheOldOneBack() throws {
        let d = try doc("""
        {"per":3,
         "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"},
                {"n":"سكر","u":"كيلو","q":5,"uv":20,"d":"2026-12-01"}],
         "used":{"أرز":3},
         "iss":[{"id":"x1","k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}]}
        """)
        let outcome = IssueEngine.editedUsed(d, old: try issue(d), item: "سكر", unit: "كيلو",
                                             qty: 4, kind: "s")
        XCTAssertNil(outcome.problem)
        let used = try XCTUnwrap(outcome.used)
        XCTAssertEqual(used["أرز"] ?? -1, 0, accuracy: 1e-9, "the rice is back on its shelf")
        XCTAssertEqual(used["سكر"] ?? -1, 4, accuracy: 1e-9, "and the sugar came off its own")
    }

    /// صندوق النثريات مالوش مخزون بيتخصم: تعديله ما بيلمسش `used`.
    func testEditingAnIncidentalIssueLeavesTheStoreAlone() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "used":{"أرز":3},
         "iss":[{"id":"x1","k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}]}
        """)
        let outcome = IssueEngine.editedUsed(d, old: try issue(d), item: "صابون", unit: "قطعة",
                                             qty: 2, kind: "m")
        XCTAssertNil(outcome.problem)
        let used = try XCTUnwrap(outcome.used)
        XCTAssertEqual(used["أرز"] ?? -1, 0, accuracy: 1e-9,
                       "the old rice issue is given back, since the row is no longer a rice issue")
        XCTAssertNil(used["صابون"], "and the incidental store takes nothing from the shelf")
    }
}
