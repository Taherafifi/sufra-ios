import XCTest

/// باب ٥ — مسح شاشة «الأرشيف» (ArchivedMealsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM ArchivedMealsView.swift:<سطر> PASS|FAIL.
final class Door5SweepArchivedMealsViewUITests: XCTestCase {

    func testTheArchivedMealsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الأرشيف", id: "more.archive") else {
            return XCTFail("«الأرشيف» مش في المزيد")
        }
        _ = app.navigationBars["الأرشيف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "مفيش وجبات محفوظة للشهر ده.", file: "ArchivedMealsView.swift", line: 22)
        door5Record(app, .text, "الشهر مقفول — بتتقرا بس", file: "ArchivedMealsView.swift", line: 30)
        door5Record(app, .text, "جنيه", file: "ArchivedMealsView.swift", line: 39)
        door5Record(app, .text, "الوجبات", file: "ArchivedMealsView.swift", line: 48)
        door5Record(app, .text, "وجبات", file: "ArchivedMealsView.swift", line: 57)
        door5Record(app, .text, "مدعومة", file: "ArchivedMealsView.swift", line: 68)
        door5Shot(app, "الأرشيف")
        door5Finish("الأرشيف")
    }
}
