import XCTest
@testable import Sufra

/// ١٥٦ — كارت «سجّل فطار» بيفتح فورم غداء.
///
/// السيناريو (اتكتب قبل الكود): على الرئيسية، أول وجبة مش مسجلة النهاردة فطار → الكارت بيقول
/// «سجّل فطار»، والدوسة بتفتح الفورم وفطار مختار. نفس الحاجة للعشاء. العيب: الكارت كان بيحسب النوع
/// الصح في النص بس، والزرار كان بيفتح الفورم بلا نوع، فالفورم بيفضل على غداء.
final class P6MealCardTests: XCTestCase {

    func testTheCardAndTheFormNameTheSameMeal() {
        for type in MealEngine.types {
            guard let target = MealNudgeTarget.target(open: type) else {
                return XCTFail("«\(type)» لسه ما اتسجلش، فلازم يبقى فيه كارت")
            }
            XCTAssertEqual(target.type, type, "الفورم لازم يفتح على اللي الكارت قاله")
            XCTAssertEqual(target.button, "سجّل " + MealEngine.typeLabel(type))
            XCTAssertTrue(target.title.hasPrefix(MealEngine.typeLabel(type)))
        }
    }

    func testBreakfastIsBreakfastAndNotLunch() {
        XCTAssertEqual(MealNudgeTarget.target(open: "b")?.type, "b")
        XCTAssertEqual(MealNudgeTarget.target(open: "b")?.button, "سجّل فطار")
        XCTAssertEqual(MealNudgeTarget.target(open: "d")?.button, "سجّل عشاء")
    }

    func testNoOpenMealMeansNoCard() {
        XCTAssertNil(MealNudgeTarget.target(open: nil), "كل الوجبات مسجلة، مفيش كارت")
        XCTAssertNil(MealNudgeTarget.target(open: ""))
    }
}
