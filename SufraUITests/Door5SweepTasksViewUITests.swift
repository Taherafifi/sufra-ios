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
        door5Record(app, .text, "لسه مفيش مهمات.", file: "TasksView.swift", line: 52)
        door5Skip(file: "TasksView.swift", line: 68, "سطر «الفعلي» بيظهر جوه مهمة مستنية اعتماد الفعلي — مفيش مهمة كده في الديمو")
        door5Skip(file: "TasksView.swift", line: 69, "خانة «الفعلي» جوه نفس المهمة المستنية — مفيش مهمة كده في الديمو")
        door5Skip(file: "TasksView.swift", line: 76, "زرار «اعتمد الفعلي» بيظهر لما يكون فيه مهمة مستنية — مفيش مهمة كده في الديمو")
        door5Record(app, .text, "العدد", file: "TasksView.swift", line: 101)
        door5Record(app, .contains, "الحالة", file: "TasksView.swift", line: 103)
        door5Record(app, .text, "ملاحظة", file: "TasksView.swift", line: 108)
        door5Record(app, .button, "إضافة", file: "TasksView.swift", line: 110)
        door5Record(app, .text, "المهمات", file: "TasksView.swift", line: 119)
        door5Shot(app, "المهمات")
        door5Finish("المهمات")
    }
}
