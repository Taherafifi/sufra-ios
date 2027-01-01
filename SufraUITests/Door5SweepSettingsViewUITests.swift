import XCTest

/// باب ٥ — مسح شاشة «الإعدادات» (SettingsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SettingsView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepSettingsViewUITests: XCTestCase {

    func testTheSettingsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الإعدادات", id: "more.settings") else {
            return XCTFail("«الإعدادات» مش في المزيد")
        }
        _ = app.navigationBars["الإعدادات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "النثريات", file: "SettingsView.swift", line: 71)
        door5Record(app, .button, "حفظ", file: "SettingsView.swift", line: 79)
        door5Record(app, .text, "استرجاع", file: "SettingsView.swift", line: 322)
        door5Shot(app, "الإعدادات")
        door5Finish("الإعدادات")
    }
}
