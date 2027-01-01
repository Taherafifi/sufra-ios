import XCTest

/// باب ٥ — مسح شاشة «رصيد البداية» (OpeningBalanceView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpeningBalanceView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepOpeningBalanceViewUITests: XCTestCase {

    func testTheOpeningBalanceViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "رصيد البداية", id: "more.opening") else {
            return XCTFail("«رصيد البداية» مش في المزيد")
        }
        _ = app.navigationBars["رصيد البداية"].waitForExistence(timeout: 40)
        door5Record(app, .button, "إضافة بضاعة", file: "OpeningBalanceView.swift", line: 213)
        door5Record(app, .button, "إضافة", file: "OpeningBalanceView.swift", line: 227)
        door5Record(app, .contains, "الضابط", file: "OpeningBalanceView.swift", line: 280)
        door5Record(app, .text, "اختار", file: "OpeningBalanceView.swift", line: 281)
        door5Record(app, .text, "رصيد البداية", file: "OpeningBalanceView.swift", line: 295)
        door5Shot(app, "رصيد البداية")
        door5Finish("رصيد البداية")
    }
}
