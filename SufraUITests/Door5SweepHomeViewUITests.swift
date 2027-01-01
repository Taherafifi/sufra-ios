import XCTest

/// باب ٥ — مسح شاشة «الرئيسية» (HomeView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM HomeView.swift:<سطر> PASS|FAIL.
final class Door5SweepHomeViewUITests: XCTestCase {

    func testTheHomeViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else {
            return XCTFail("تاب «الرئيسية» مش في التاب بار")
        }
        _ = app.staticTexts["home.cash"].waitForExistence(timeout: 120)
        door5Record(app, .text, "جولة سريعة", file: "HomeView.swift", line: 313)
        door5Record(app, .text, "الموجودين", file: "HomeView.swift", line: 395)
        door5Record(app, .text, "تاريخ الأسعار", file: "HomeView.swift", line: 626)
        door5Shot(app, "الرئيسية")
        door5Finish("الرئيسية")
    }
}
