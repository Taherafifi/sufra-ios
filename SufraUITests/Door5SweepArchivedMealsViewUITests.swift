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
        door5Skip(file: "ArchivedMealsView.swift", line: 22, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "ArchivedMealsView.swift", line: 30, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "ArchivedMealsView.swift", line: 39, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "الوجبات", file: "ArchivedMealsView.swift", line: 48)
        door5Skip(file: "ArchivedMealsView.swift", line: 57, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "ArchivedMealsView.swift", line: 68, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "الأرشيف")
        door5Finish("الأرشيف")
    }
}
