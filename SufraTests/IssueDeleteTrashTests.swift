import XCTest
@testable import Sufra

/// بند ٧٣ب: حذف الصرف من شاشة المراقبة كان بيشيل السطر من المستند نهائي — لا سطر في السلة ولا
/// طريق للرجوع — والزرار لابس أيقونة سلة، فاللي بيدوس بيقراها «رايح للسلة».
///
/// وبند ٢٥٨: الحذف ماكانش بيسجّل نسخة على ستاك «تراجع»، فكارت التراجع ما بيظهرش بعد الحذف.
///
/// التستات بتدوس على المسار الحقيقي (`deleteIssue` / `undoLast`) على مستند ديمو محمّل فعلًا.
@MainActor
final class IssueDeleteTrashTests: XCTestCase {

    private func loaded() -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        return m
    }

    /// سطر صرف في المستند، بنفس شكل `saveIssue` (نفس المفاتيح).
    @discardableResult
    private func seed(_ m: AppModel, id: String = "ix1", item: String = "رز") -> [String: Any] {
        let row: [String: Any] = ["id": id, "k": "f", "item": item, "unit": "كيس",
                                  // يوم الديمو نفسه: تواريخ الديمو بتتزح مع النهاردة (DemoData.shifted)،
                                  // فتاريخ ثابت بيقع بره الشهر الجاري بعد ما اليوم يتقدّم.
                                  "qty": 2.0, "d": DemoData.today, "p": m.doc.per]
        var iss = (m.rawDoc["iss"] as? [[String: Any]]) ?? []
        iss.append(row)
        m.rawDoc["iss"] = iss
        return row
    }

    private func issueIDs(_ m: AppModel) -> [String] {
        ((m.rawDoc["iss"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
    }

    // MARK: (أ) الحذف بيدخل السلة

    func testDeletingAnIssueWritesATrashRow() async throws {
        let m = loaded()
        seed(m)
        let before = m.rows("trash").count

        await m.deleteIssue(id: "ix1")

        XCTAssertNil(m.error, "الحذف اترفض: \(m.error ?? "")")
        XCTAssertFalse(issueIDs(m).contains("ix1"), "الصرف لسه في القايمة بعد الحذف")
        let trash = m.rows("trash")
        XCTAssertEqual(trash.count, before + 1, "الحذف ماكتبش سطر في السلة")
        let row = try XCTUnwrap(trash.last)
        XCTAssertEqual(row["kind"] as? String, "issue")
        let kept = try XCTUnwrap(row["row"] as? [String: Any], "السطر المحفوظ مش نسخة من الصرف")
        XCTAssertEqual(kept["id"] as? String, "ix1")
        XCTAssertEqual(kept["item"] as? String, "رز")
        XCTAssertEqual(kept["qty"] as? Double, 2)
        XCTAssertTrue((row["label"] as? String ?? "").contains("رز"))
        XCTAssertGreaterThan(row["at"] as? Double ?? 0, 0, "السطر مالوش وقت حذف")
    }

    // MARK: (ب) الكارت بيظهر

    func testTheUndoCardAppearsAfterDeletingAnIssue() async throws {
        let m = loaded()
        seed(m)

        await m.deleteIssue(id: "ix1")

        XCTAssertTrue(m.canUndo, "الحذف ما سجّلش نسخة على ستاك «تراجع»")
        XCTAssertTrue(m.lastUndoLabel.contains("حذف صرف"), "عنوان التراجع: \(m.lastUndoLabel)")
    }

    // MARK: (ج) التراجع بيرجّع الصرف

    func testUndoBringsTheDeletedIssueBack() async throws {
        let m = loaded()
        seed(m)
        await m.deleteIssue(id: "ix1")
        XCTAssertFalse(issueIDs(m).contains("ix1"))

        await m.undoLast()

        XCTAssertNil(m.error, "التراجع اترفض: \(m.error ?? "")")
        XCTAssertTrue(issueIDs(m).contains("ix1"), "التراجع مارجّعش الصرف")
        let back = ((m.rawDoc["iss"] as? [[String: Any]]) ?? []).first { ($0["id"] as? String) == "ix1" }
        XCTAssertEqual(back?["item"] as? String, "رز")
        XCTAssertEqual(back?["qty"] as? Double, 2)
    }
}
