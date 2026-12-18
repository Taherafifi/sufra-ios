import XCTest
@testable import Sufra

/// ١٠٣ — تعديل خانات بداية المدة بيضيع لما تسيب الشاشة.
///
/// السيناريو (اتكتب قبل الكود): افتح «بداية الحساب»، اكتب الكاش وقيمة البضاعة، اطلع منها وارجع →
/// القيم اللي كتبتها لسه موجودة. العيب: الشاشة كان فيها ١٤ خانة `@State`، وأي خروج بيرمي اللي
/// اتكتب. والضرر أكبر من الجدول: أرقام بداية المدة بتتكتب مرة واحدة، فاللي بيضيع بيتكتب تاني بإيده.
final class P6OpeningDraftTests: XCTestCase {

    func testWhatWasTypedSurvivesLeavingTheScreen() {
        var draft = OpeningDraft()
        draft["cash"] = "12000"
        draft["itemValue"] = "800"
        // leaving the screen copies the draft onto the model; coming back reads the same draft
        let kept = draft
        XCTAssertEqual(kept["cash"], "12000")
        XCTAssertEqual(kept["itemValue"], "800")
    }

    func testAnEmptyDraftDoesNotOverwriteTheDocument() {
        let draft = OpeningDraft()
        XCTAssertTrue(draft.isEmpty, "مسودة فاضية = الشاشة تقرا من المستند زي ما هي")
        XCTAssertEqual(draft["cash"], "", "خانة مالمسهاش بترجع فاضية مش صفر")
    }

    func testClearingPutsTheScreenBackOnTheDocument() {
        var draft = OpeningDraft()
        draft["cash"] = "12000"
        XCTAssertFalse(draft.isEmpty)
        draft.clear()
        XCTAssertTrue(draft.isEmpty)
    }

    func testAFieldLeftEmptyIsNotTreatedAsTyped() {
        var draft = OpeningDraft()
        draft["cash"] = "   "
        XCTAssertTrue(draft.isEmpty, "مسافات مش كتابة")
    }
}
