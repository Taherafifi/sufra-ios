import XCTest

/// باب ٥ — مسح «المزيد». كل بند بيطبع سطره: DOOR5-ITEM <ملف>:<سطر> PASS|FAIL.
final class Door5SweepMoreViewUITests: XCTestCase {

    func testMoreViewRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المزيد") else { return XCTFail("تاب «المزيد» مش في التاب بار") }
        _ = app.navigationBars["المزيد"].waitForExistence(timeout: 40)
        door5Record(app, .navid, "المزيد", file: "MoreView.swift", line: 77)
        door5Shot(app, "المزيد")
        door5Finish("المزيد")
    }
}
