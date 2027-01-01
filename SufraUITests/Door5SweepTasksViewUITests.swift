import XCTest

/// باب ٥ — مسح شاشة «المهمات» (TasksView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM TasksView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepTasksViewUITests: XCTestCase {

    func testTheTasksViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "المهمات", id: "more.tasks") else {
            return XCTFail("«المهمات» مش في المزيد")
        }
        _ = app.navigationBars["المهمات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "حذف", file: "TasksView.swift", line: 91)
        door5Record(app, .text, "الصنف", file: "TasksView.swift", line: 99)
        door5Record(app, .text, "العدد", file: "TasksView.swift", line: 101)
        door5Record(app, .contains, "الحالة", file: "TasksView.swift", line: 103)
        door5Record(app, .text, "ملاحظة", file: "TasksView.swift", line: 108)
        door5Record(app, .button, "إضافة", file: "TasksView.swift", line: 110)
        door5Shot(app, "المهمات")
        door5Finish("المهمات")
    }
}
