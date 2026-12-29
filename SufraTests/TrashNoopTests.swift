import XCTest
@testable import Sufra

/// باب ٢ — البند ٨: حذف نهائي من سلة فاضية = لا كراش ولا سجل وهمي.
///
/// القرارين بقوا دوال نقيّة في `TrashRestore`، والشاشة بتقراهم قبل أي كتابة: سلة فاضية ما بتتكتبش
/// وما بتسجّلش سطر، وصف مش في السلة بيترفض بالاسم بدل ما يكتب «حذف نهائي» على حاجة ما اتمسحتش.
final class TrashNoopTests: XCTestCase {

    private func row(_ id: String) -> [String: Any] {
        ["id": id, "kind": "buy", "label": "طماطم", "at": 1.0, "row": ["id": "b1", "item": "طماطم"]]
    }

    func testAnEmptyBinIsEmpty() {
        XCTAssertTrue(TrashRestore.isEmpty(["trash": [[String: Any]]()]))
        XCTAssertTrue(TrashRestore.isEmpty([:]), "مفيش قايمة سلة أصلاً = سلة فاضية")
    }

    func testABinWithARowIsNotEmpty() {
        XCTAssertFalse(TrashRestore.isEmpty(["trash": [row("t1")]]))
    }

    func testPurgingARowThatIsNotThereIsRefusedByName() {
        let why = TrashRestore.purgeProblem(["trash": [[String: Any]]()], key: "t1")
        XCTAssertNotNil(why)
        XCTAssertTrue((why ?? "").contains("مش في السلة"))
    }

    func testPurgingARowThatIsThereHasNoProblem() {
        XCTAssertNil(TrashRestore.purgeProblem(["trash": [row("t1")]], key: "t1"))
    }

    func testAnUnreadableBinIsLeftToTheScreen() {
        // قايمة فيها سطر مش مقروء: مفيش قرار من هنا، والشاشة عندها جملتها (`refuseRowsWrite`)
        XCTAssertNil(TrashRestore.purgeProblem(["trash": ["مش صف"]], key: "t1"))
    }
}
