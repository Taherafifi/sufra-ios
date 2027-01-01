import XCTest

/// باب ٥ — مسح شاشة «المهمات» (TasksView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM TasksView.swift:<سطر> PASS|FAIL.
final class Door5SweepTasksViewUITests: XCTestCase {

    func testTheTasksViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "المهمات", id: "more.tasks") else {
            return XCTFail("«المهمات» مش في المزيد")
        }
        _ = app.navigationBars["المهمات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الفعلي", file: "TasksView.swift", line: 68)
        door5Record(app, .textfield, "الفعلي", file: "TasksView.swift", line: 69)
        door5Shot(app, "المهمات")
        door5Finish("المهمات")
    }
}
