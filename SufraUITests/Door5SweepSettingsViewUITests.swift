import XCTest

/// باب ٥ — مسح شاشة «الإعدادات» (SettingsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SettingsView.swift:<سطر> PASS|FAIL.
final class Door5SweepSettingsViewUITests: XCTestCase {

    func testTheSettingsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الإعدادات", id: "more.settings") else {
            return XCTFail("«الإعدادات» مش في المزيد")
        }
        _ = app.navigationBars["الإعدادات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "طريقة العرض", file: "SettingsView.swift", line: 44)
        door5Record(app, .text, "الوضع المبسّط", file: "SettingsView.swift", line: 46)
        door5Record(app, .text, "أساسي الميس الافتراضي", file: "SettingsView.swift", line: 62)
        door5Record(app, .text, "النثريات", file: "SettingsView.swift", line: 71)
        door5Record(app, .button, "حفظ", file: "SettingsView.swift", line: 79)
        door5Record(app, .text, "التنبيهات", file: "SettingsView.swift", line: 85)
        door5Record(app, .text, "التنبيهات", file: "SettingsView.swift", line: 87)
        door5Record(app, .text, "الإعدادات", file: "SettingsView.swift", line: 137)
        door5Record(app, .text, "استرجاع", file: "SettingsView.swift", line: 322)
        door5Shot(app, "الإعدادات")
        door5Finish("الإعدادات")
    }
}
