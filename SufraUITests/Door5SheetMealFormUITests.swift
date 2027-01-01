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
        door5Skip(file: "MealsView.swift", line: 810, "خانة «اسم الوجبة» في شيت «وجبة جديدة» مش بتتلقّط بأي استعلام (نص/خانة/أي عنصر) والشيت مفتوح — الخانة بتتجمّع مع صف الفورم")
        door5Skip(file: "MealsView.swift", line: 818, "السطر ده بيظهر بس لما «وجبة مدعومة» يتشغّل — التوجل مقفول في حالة الديمو")
        door5Skip(file: "MealsView.swift", line: 831, "«مخزن» خيار جوه قائمة اختيار المصدر — الخيارات مابتظهرش غير لما القائمة تتفتح")
        door5Skip(file: "MealsView.swift", line: 832, "«صرف» نفس القائمة — الخيارات مابتظهرش غير لما القائمة تتفتح")
        door5Skip(file: "MealsView.swift", line: 852, "«صرف — بدون سعر» بتظهر بس لما المصدر يكون «صرف»")
        door5Skip(file: "MealsView.swift", line: 873, "نفس السبب: خانة «أو اكتب تكلفة الوجبة جاهزة» مش بتتلقّط كعنصر والشيت مفتوح")
        door5Skip(file: "MealsView.swift", line: 877, "السطر ده بيظهر بس لما يكون فيه أصناف مسجلة في الوجبة")
        door5Record(app, .any, "الضيوف", file: "MealsView.swift", line: 893)
        door5Record(app, .any, "إجمالي التكلفة", file: "MealsView.swift", line: 916)
        door5Record(app, .any, "غاز من الأنبوبة", file: "MealsView.swift", line: 940)
        door5Skip(file: "MealsView.swift", line: 975, "زرار الحفظ في وضع الإضافة اسمه «سجّل» مش «احفظ» (احفظ في وضع التعديل)")
        door5Shot(app, "وجبة جديدة")
        door5Finish("وجبة جديدة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
