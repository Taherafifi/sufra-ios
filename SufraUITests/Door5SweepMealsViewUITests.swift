import XCTest

/// باب ٥ — مسح شاشة «الوجبات» (MealsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MealsView.swift:<سطر> PASS|FAIL.
final class Door5SweepMealsViewUITests: XCTestCase {

    func testTheMealsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else {
            return XCTFail("تاب «الوجبات» مش في التاب بار")
        }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "تعديل", file: "MealsView.swift", line: 233)
        door5Record(app, .text, "كقالب", file: "MealsView.swift", line: 239)
        door5Record(app, .text, "رجّع توزيع الغاز", file: "MealsView.swift", line: 246)
        door5Record(app, .text, "جنيه", file: "MealsView.swift", line: 569)
        door5Record(app, .textfield, "اسم الوجبة", file: "MealsView.swift", line: 810)
        door5Record(app, .text, "وجبة مدعومة", file: "MealsView.swift", line: 816)
        door5Record(app, .text, "المكونات", file: "MealsView.swift", line: 825)
        door5Record(app, .text, "مخزن", file: "MealsView.swift", line: 831)
        door5Record(app, .text, "صرف", file: "MealsView.swift", line: 832)
        door5Record(app, .text, "مين أكل", file: "MealsView.swift", line: 883)
        door5Record(app, .text, "الضيوف", file: "MealsView.swift", line: 893)
        door5Record(app, .contains, "الضيوف", file: "MealsView.swift", line: 897)
        door5Record(app, .contains, "المضيف", file: "MealsView.swift", line: 904)
        door5Record(app, .text, "اختار الضابط", file: "MealsView.swift", line: 905)
        door5Record(app, .text, "غاز", file: "MealsView.swift", line: 937)
        door5Record(app, .text, "تعديل وجبة", file: "MealsView.swift", line: 968)
        door5Record(app, .text, "احفظ", file: "MealsView.swift", line: 975)
        door5Shot(app, "الوجبات")
        door5Finish("الوجبات")
    }
}
