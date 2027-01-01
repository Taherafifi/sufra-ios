import XCTest

/// باب ٥ — مسح شاشة «الضباط» (OfficersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OfficersView.swift:<سطر> PASS|FAIL.
final class Door5SweepOfficersViewUITests: XCTestCase {

    func testTheOfficersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الضباط", id: "more.officers") else {
            return XCTFail("«الضباط» مش في المزيد")
        }
        _ = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        door5Record(app, .text, "إجازة", file: "OfficersView.swift", line: 186)
        door5Record(app, .button, "رجّعه", file: "OfficersView.swift", line: 279)
        door5Record(app, .text, "أساسي الميس", file: "OfficersView.swift", line: 459)
        door5Record(app, .textfield, "اللي دفعه", file: "OfficersView.swift", line: 463)
        door5Shot(app, "الضباط")
        door5Finish("الضباط")
    }
}
