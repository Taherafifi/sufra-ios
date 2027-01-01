import XCTest

/// باب ٥ — مسح شاشة «النثريات» (MiscView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MiscView.swift:<سطر> PASS|FAIL.
final class Door5SweepMiscViewUITests: XCTestCase {

    func testTheMiscViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "النثريات", id: "more.misc") else {
            return XCTFail("«النثريات» مش في المزيد")
        }
        _ = app.navigationBars["النثريات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "غاز", file: "MiscView.swift", line: 39)
        door5Record(app, .text, "غاز الأنبوبة", file: "MiscView.swift", line: 44)
        door5Record(app, .text, "مفيش أنبوبة", file: "MiscView.swift", line: 46)
        door5Record(app, .textfield, "فاضي = اتستهلك كله", file: "MiscView.swift", line: 73)
        door5Record(app, .button, "حفظ", file: "MiscView.swift", line: 85)
        door5Record(app, .text, "النثريات", file: "MiscView.swift", line: 122)
        door5Record(app, .text, "جنيه", file: "MiscView.swift", line: 148)
        door5Shot(app, "النثريات")
        door5Finish("النثريات")
    }
}
