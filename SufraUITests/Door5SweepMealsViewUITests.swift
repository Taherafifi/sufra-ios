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
        door5Record(app, .text, "الوجبات", file: "MealsView.swift", line: 45)
        door5Record(app, .text, "تعديل", file: "MealsView.swift", line: 233)
        door5Record(app, .text, "جنيه", file: "MealsView.swift", line: 569)
        door5Record(app, .text, "مخزن", file: "MealsView.swift", line: 831)
        door5Record(app, .text, "صرف", file: "MealsView.swift", line: 832)
        door5Shot(app, "الوجبات")
        door5Finish("الوجبات")
    }
}
