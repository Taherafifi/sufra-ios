import XCTest
@testable import Sufra

/// باب ٢ — البند ٩: استرجاع شراء (آجل أو نقدي) ثم حذفه تاني.
///
/// السلة هي الآلية: الصف بيرجع لجدوله في نفس الكتابة اللي بتشيل صف السلة، والحذف التاني بيكتب صف
/// سلة واحد جديد — مش صفّين على نفس المشترى. والصور بتفضل محبوسة طول مهلة الـ٣٠ يوم، وبعدها بس
/// بتتاح للمسح.
final class PurchaseTrashCycleTests: XCTestCase {

    private var buy: [String: Any] {
        ["id": "b1", "item": "طماطم", "who": "مورد", "total": 100.0, "p": 3, "ph": ["ph1"]]
    }

    func testRestoringThenDeletingAgainLeavesOneBinRowAndHoldsThePhotos() throws {
        let first = PurchaseTrash.entry(buy, at: 1_000, id: "t1")

        // الاسترجاع: الصف بيرجع بكل حقوله وعلامة المسح بتتشال
        let returned = try XCTUnwrap(PurchaseTrash.returned(buy, into: []))
        XCTAssertEqual(returned.count, 1)
        XCTAssertNil(returned.first?["del"])
        XCTAssertEqual(returned.first?["ph"] as? [String], ["ph1"], "الصور راجعة مع الصف")

        // وبعدين اتحذف تاني: صف سلة واحد جديد، مش اتنين
        let second = PurchaseTrash.entry(returned[0], at: 2_000, id: "t2")
        let bin: [String: Any] = ["trash": [second]]
        let binRows = (bin["trash"] as? [[String: Any]]) ?? []
        XCTAssertEqual(binRows.count, 1, "صف سلة واحد للمشترى، مش اتنين")
        XCTAssertEqual(binRows.first?["id"] as? String, "t2", "بمعرّف الحذف الجديد")
        XCTAssertEqual(binRows.first?["kind"] as? String, PurchaseTrash.kind)
        XCTAssertEqual(binRows.first?["label"] as? String, "طماطم")

        let held = PurchaseTrash.heldPhotos(bin, now: 2_000 + 24 * 3600 * 1000)
        XCTAssertEqual(held, ["ph1"], "جوه المهلة الصور محبوسة، مش ممسوحة")

        let released = PurchaseTrash.expiredPhotos(bin, now: 2_000 + 31 * 24 * 3600 * 1000)
        XCTAssertEqual(released, ["ph1"], "وبعد ٣١ يوم بس بتتاح للمسح")

        let stillHeld = PurchaseTrash.heldPhotos(bin, now: 2_000 + 30 * 24 * 3600 * 1000)
        XCTAssertTrue(stillHeld.isEmpty, "٣٠ يوم بالظبط: المهلة خلصت")
    }
}
