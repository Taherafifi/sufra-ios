import XCTest
@testable import Sufra

/// بند ٢: «تراجع» بيخزّن المستند جوه المستند — السقف **٥ نسخ** (`UndoStack.depth`)، فالحجم
/// بيقف عند ٦× المستند ومبيكبرش مع كل حفظ للأبد.
///
/// بند ٣: التراجع بيرجّع نسخة قديمة ويمسح اللي بعدها — الضياع الصامت ممنوع على السيرفر
/// (`2026-12-24_289_290_version_guard.sql`)، والامتحان هنا بيثبت إن الستاك نفسه بيمشي بترتيب
/// صح: آخر نسخة هي اللي بترجع، والنسخة القديمة بتشيل نفسها من الستاك.
final class UndoStackTests: XCTestCase {

    private func doc(_ n: Int) -> [String: Any] { ["per": 3, "n": n] }

    private func int(_ value: Any?) -> Int? { (value as? NSNumber)?.intValue }

    func testTheStackKeepsFiveSnapshotsAndDropsTheOldest() throws {
        var current = doc(0)
        for i in 1...7 {
            current["n"] = i
            current = try XCTUnwrap(UndoStack.push(current, label: "عملية \(i)", at: Double(i)))
        }
        XCTAssertEqual(UndoStack.labels(current),
                       ["عملية 3", "عملية 4", "عملية 5", "عملية 6", "عملية 7"],
                       "السقف ٥: أول عمليتين وقعوا")
        XCTAssertEqual(UndoStack.labels(current).count, UndoStack.depth)
    }

    func testPopReturnsTheNewestSnapshotAndTheShorterStack() throws {
        var current = doc(0)
        current = try XCTUnwrap(UndoStack.push(current, label: "أ", at: 1))
        current["n"] = 5
        current = try XCTUnwrap(UndoStack.push(current, label: "ب", at: 2))
        current["n"] = 9

        let popped = try XCTUnwrap(UndoStack.pop(current))
        XCTAssertEqual(popped.label, "ب")
        XCTAssertEqual(int(popped.restored["n"]), 5, "النسخة اللي رجعت هي اللي قبل آخر عملية")
        XCTAssertEqual(UndoStack.labels(popped.restored), ["أ"], "النسخة المستعملة بتشيل نفسها")
        XCTAssertEqual(int(popped.restored["per"]), 3, "باقي المستند زي ما هو")
    }

    /// ستاك فيه سطر مش مقروء ما بيتكتبش فوقه: النسخة اللي تحته كانت هتضيع.
    func testAnUnreadableStackIsNotWrittenOver() {
        let broken: [String: Any] = ["per": 3, "undo": "مش قايمة"]
        XCTAssertNil(UndoStack.push(broken, label: "x", at: 1))
    }

    func testAnEmptyStackHasNothingToUndo() {
        XCTAssertTrue(UndoStack.isEmpty(doc(1)))
        XCTAssertNil(UndoStack.pop(doc(1)))
        XCTAssertEqual(UndoStack.labels(doc(1)), [])
    }
}
