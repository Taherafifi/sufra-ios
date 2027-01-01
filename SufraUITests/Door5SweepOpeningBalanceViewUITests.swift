import XCTest

/// باب ٥ — مسح شاشة «رصيد البداية» (OpeningBalanceView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpeningBalanceView.swift:<سطر> PASS|FAIL.
final class Door5SweepOpeningBalanceViewUITests: XCTestCase {

    func testTheOpeningBalanceViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "رصيد البداية", id: "more.opening") else {
            return XCTFail("«رصيد البداية» مش في المزيد")
        }
        _ = app.navigationBars["رصيد البداية"].waitForExistence(timeout: 40)
        door5Record(app, .text, "اختار", file: "OpeningBalanceView.swift", line: 281)
        door5Shot(app, "رصيد البداية")
        door5Finish("رصيد البداية")
    }
}
