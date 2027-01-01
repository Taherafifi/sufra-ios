import XCTest

/// باب ٥ — مسح شاشة «الدعوات والأعضاء» (MembersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MembersView.swift:<سطر> PASS|FAIL.
final class Door5SweepMembersViewUITests: XCTestCase {

    func testTheMembersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدعوات والأعضاء", id: "more.members") else {
            return XCTFail("«الدعوات والأعضاء» مش في المزيد")
        }
        _ = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        door5Record(app, .text, "دعوة نائب:", file: "MembersView.swift", line: 159)
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 172)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 175)
        door5Record(app, .text, "اسم النائب", file: "MembersView.swift", line: 192)
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 226)
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 319)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 321)
        door5Record(app, .button, "دعوة", file: "MembersView.swift", line: 556)
        door5Record(app, .button, "فصل", file: "MembersView.swift", line: 607)
        door5Shot(app, "الدعوات والأعضاء")
        door5Finish("الدعوات والأعضاء")
    }
}
