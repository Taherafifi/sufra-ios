import XCTest

/// باب ٥ — مسح «شريط التابات». كل بند بيطبع سطره: DOOR5-ITEM <ملف>:<سطر> PASS|FAIL.
final class Door5SweepRootViewUITests: XCTestCase {

    func testRootViewRecordsItsNamedItems() {
        let app = door5DemoOwner()
        _ = app.staticTexts["home.cash"].waitForExistence(timeout: 120)
        door5RecordTab(app, "الرئيسية", file: "RootView.swift", line: 153)
        door5RecordTab(app, "المشتريات", file: "RootView.swift", line: 167)
        door5RecordTab(app, "الوجبات", file: "DesignedTabBar.swift", line: 24)
        door5RecordTab(app, "المخزون", file: "RootView.swift", line: 190)
        door5RecordTab(app, "المزيد", file: "RootView.swift", line: 208)
        door5Shot(app, "شريط التابات")
        door5Finish("شريط التابات")
    }
}
