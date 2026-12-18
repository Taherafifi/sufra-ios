import XCTest
@testable import Sufra

/// م٧ — الصفوف اللي بتبقى في المستند بعد ما نافذتها تخلص.
///
/// كل تست هنا بيبني مستند من نفس الشكل اللي التطبيق بيكتبه (نفس المفاتيح ونفس الوحدات)،
/// وبيسأل الدالة اللي `writeDoc` بتنادي، مش الشاشة: الشاشة كانت أصلاً بتحجب القديم،
/// والعيب كان إن المستند بيفضل شايله.
final class P7DocPruneTests: XCTestCase {

    private let now: Double = 1_800_000_000_000
    private let day: Double = 24 * 3600 * 1000

    private func trash(_ id: String, ageDays: Double) -> [String: Any] {
        ["id": id, "kind": "meal", "label": id, "at": now - ageDays * day,
         "row": ["id": id, "date": "2026-12-01", "t": "l"]]
    }

    // MARK: - ١٩٨ — صفوف السلة الأقدم من ٣٠ يوم بتفضل في المستند للأبد

    /// ٣١ يوم يتمسح، ٢٩ يوم يفضل، والصف اللي مالوش وقت صالح يتمسح.
    func test198TrashRowsOutsideTheWindowAreDropped() {
        let doc: [String: Any] = ["trash": [trash("old", ageDays: 31),
                                            trash("live", ageDays: 29),
                                            ["id": "noat", "kind": "meal", "label": "noat"]]]
        let out = DocPrune.applied(doc, now: now)
        let ids = ((out["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids, ["live"], "السلة بتحتفظ باللي في النافذة وبس")
    }

    /// النافذة بتتحسب من وقت الحذف: صف عمره ٣٠ يوم بالظبط خلص، وصف عمره ٣٠ يوم إلا ساعة لسه.
    func test198WindowIsThirtyDaysFromTheDelete() {
        let doc: [String: Any] = ["trash": [trash("exact", ageDays: 30),
                                            trash("almost", ageDays: 30 - 1.0 / 24)]]
        let out = DocPrune.applied(doc, now: now)
        let ids = ((out["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
        XCTAssertEqual(ids, ["almost"])
    }

    /// السلة بتحتفظ بآخر ٢٠٠ صف، والباقي بيتشال، والترتيب بيتحفظ.
    func test198TheBinKeepsTheNewestTwoHundred() {
        let rows = (0..<250).map { trash("t\($0)", ageDays: Double(250 - $0) / 24) }
        let out = DocPrune.applied(["trash": rows], now: now)
        let kept = (out["trash"] as? [[String: Any]]) ?? []
        XCTAssertEqual(kept.count, DocPrune.trashKeep)
        XCTAssertEqual(kept.first?["id"] as? String, "t50")
        XCTAssertEqual(kept.last?["id"] as? String, "t249")
    }

    /// السلة اللي في النافذة كلها بتفضل زي ما هي: التنضيف مابيلمسش صف لسه بيرجع.
    func test198ARowInsideTheWindowSurvivesIntact() {
        let row = trash("live", ageDays: 3)
        let out = DocPrune.applied(["trash": [row]], now: now)
        let kept = ((out["trash"] as? [[String: Any]]) ?? []).first
        XCTAssertEqual(kept?["kind"] as? String, "meal")
        XCTAssertEqual(kept?["label"] as? String, "live")
        XCTAssertNotNil(kept?["row"] as? [String: Any])
    }

    /// مستند مالوش سلة بيتساب زي ما هو، وما بيتضافش له مفتاح فاضي.
    func test198ADocumentWithoutATrashIsUntouched() {
        let doc: [String: Any] = ["per": 1.0, "officers": [[String: Any]]()]
        let out = DocPrune.applied(doc, now: now)
        XCTAssertNil(out["trash"])
        XCTAssertEqual((out["per"] as? Double) ?? 0, 1.0)
    }
}
