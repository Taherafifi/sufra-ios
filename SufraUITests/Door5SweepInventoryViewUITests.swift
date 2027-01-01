import XCTest

/// باب ٥ — مسح شاشة «المخزون» (InventoryView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM InventoryView.swift:<سطر> PASS|FAIL.
final class Door5SweepInventoryViewUITests: XCTestCase {

    func testTheInventoryViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else {
            return XCTFail("تاب «المخزون» مش في التاب بار")
        }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        door5Record(app, .button, "جرّب تاني", file: "InventoryView.swift", line: 68)
        door5Record(app, .text, "جرد موجّه", file: "InventoryView.swift", line: 203)
        door5Record(app, .text, "محتاج انتباه", file: "InventoryView.swift", line: 239)
        door5Shot(app, "المخزون")
        door5Finish("المخزون")
    }
}
