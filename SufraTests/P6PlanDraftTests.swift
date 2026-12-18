import XCTest
@testable import Sufra

/// ١٤٢ — خطة جديدة بتمسح خطة مكتوبة بإيد من غير تحذير. و١٤٣ — نص الخطة بيضيع لو سبت الشاشة قبل «سجّل».
///
/// السيناريو (اتكتب قبل الكود): اكتب خطة في خانة فاضية، اطلع من الشاشة وارجع → النص لسه موجود
/// (١٤٣). وفي خانة فيها خطة مكتوبة قبل كده، اكتب غيرها ودوس «سجّل» → الشاشة تسأل الأول، ومتحلّش
/// محل القديمة غير لما يقول استبدل (١٤٢).
final class P6PlanDraftTests: XCTestCase {

    private let key = "2026-12-18|l"

    func testTypedTextSurvivesLeavingTheScreen() {
        var draft = PlanDraft()
        draft.set("كفتة", for: key)
        // leaving the screen does not touch the model's draft, so coming back reads the same words
        XCTAssertEqual(draft.text(for: key, saved: ""), "كفتة")
    }

    func testAnUntouchedSlotShowsWhatIsAlreadySaved() {
        let draft = PlanDraft()
        XCTAssertEqual(draft.text(for: key, saved: "ملوخية"), "ملوخية")
    }

    func testSavingOverAHandWrittenPlanAsksFirst() {
        let draft = PlanDraft()
        XCTAssertEqual(draft.replaced(key: key, saved: "ملوخية", with: "كفتة"), "ملوخية",
                       "الخطة المكتوبة لازم تترجع عشان الشاشة تسأل")
    }

    func testNothingIsReplacedWhenThereWasNothingThere() {
        let draft = PlanDraft()
        XCTAssertNil(draft.replaced(key: key, saved: "", with: "كفتة"), "خانة فاضية مفيش حاجة تتستبدل")
        XCTAssertNil(draft.replaced(key: key, saved: "ملوخية", with: "ملوخية"), "نفس الكلام مش استبدال")
        XCTAssertNil(draft.replaced(key: key, saved: "ملوخية", with: "  "), "خانة فاضية مابتكتبش")
    }

    func testSavingClearsTheDraft() {
        var draft = PlanDraft()
        draft.set("كفتة", for: key)
        draft.clear(key)
        XCTAssertEqual(draft.text(for: key, saved: "ملوخية"), "ملوخية", "بعد الحفظ الخانة بقت من المستند")
    }
}
