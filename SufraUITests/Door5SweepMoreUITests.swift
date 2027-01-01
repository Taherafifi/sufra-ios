import XCTest

/// باب ٥ — شاشة «المزيد» (MoreView.swift): بند «الكتيبة» في الهيدر.
final class Door5SweepMoreUITests: XCTestCase {

    func testTheMoreScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            return XCTFail("الرئيسية مافتحتش")
        }
        guard app.tapTab("المزيد"), app.navigationBars["المزيد"].waitForExistence(timeout: 30) else {
            return XCTFail("تاب «المزيد» مش في التاب بار")
        }
        door5Record(app, .contains, "الكتيبة", file: "MoreView.swift", line: 249)
        door5Shot(app, "المزيد")
        door5Finish("المزيد")
    }
}
