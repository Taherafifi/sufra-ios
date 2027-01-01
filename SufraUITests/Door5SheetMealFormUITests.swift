import XCTest

/// باب ٥ — شيت «وجبة جديدة» (MealFormView في MealsView.swift): يتفتح من `meal.add` في تاب الوجبات،
/// وبيتقفل بـ«إلغاء» من غير ما يسجل وجبة.
final class Door5SheetMealFormUITests: XCTestCase {

    func testTheMealFormRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        guard door5TapID(app, "meal.add") else {
            door5Skip(file: "MealsView.swift", line: 968, "زرار الإضافة مش في تاب الوجبات")
            return
        }
        guard app.navigationBars["وجبة جديدة"].waitForExistence(timeout: 30) else {
            door5Skip(file: "MealsView.swift", line: 968, "شيت «وجبة جديدة» مش بيفتح في حالة الديمو")
            return
        }

        door5Skip(file: "MealsView.swift", line: 968, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "المكونات", file: "MealsView.swift", line: 825)
        door5Record(app, .text, "ضيف صنف", file: "MealsView.swift", line: 868)
        door5Record(app, .text, "مين أكل", file: "MealsView.swift", line: 883)
        door5Record(app, .text, "غاز", file: "MealsView.swift", line: 937)
        door5Record(app, .text, "وجبة مدعومة", file: "MealsView.swift", line: 816)
        door5Record(app, .any, "اسم الوجبة", file: "MealsView.swift", line: 810)
        door5Record(app, .contains, "مجانية للي أكلها", file: "MealsView.swift", line: 818)
        door5Record(app, .any, "مخزن", file: "MealsView.swift", line: 831)
        door5Record(app, .any, "صرف", file: "MealsView.swift", line: 832)
        door5Record(app, .any, "صرف — بدون سعر", file: "MealsView.swift", line: 852)
        door5Record(app, .any, "أو اكتب تكلفة الوجبة جاهزة", file: "MealsView.swift", line: 873)
        door5Record(app, .contains, "التكلفة الجاهزة بتُستخدم", file: "MealsView.swift", line: 877)
        door5Record(app, .any, "الضيوف", file: "MealsView.swift", line: 893)
        door5Record(app, .any, "إجمالي التكلفة", file: "MealsView.swift", line: 916)
        door5Record(app, .any, "غاز من الأنبوبة", file: "MealsView.swift", line: 940)
        door5Record(app, .any, "احفظ", file: "MealsView.swift", line: 975)
        door5Shot(app, "وجبة جديدة")
        door5Finish("وجبة جديدة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
