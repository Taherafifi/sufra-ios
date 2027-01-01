import XCTest

/// باب ٥ — مسح شاشة «الدعوات والأعضاء» (MembersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MembersView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepMembersViewUITests: XCTestCase {

    func testTheMembersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدعوات والأعضاء", id: "more.members") else {
            return XCTFail("«الدعوات والأعضاء» مش في المزيد")
        }
        _ = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        door5Record(app, .text, "المسؤولون", file: "MembersView.swift", line: 144)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 175)
        door5Record(app, .button, "+ دعوة نائب مسؤول ميس", file: "MembersView.swift", line: 194)
        door5Record(app, .contains, "العضو", file: "MembersView.swift", line: 209)
        door5Record(app, .text, "الدعوات والأعضاء", file: "MembersView.swift", line: 264)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 321)
        door5Record(app, .button, "دعوة", file: "MembersView.swift", line: 556)
        door5Record(app, .button, "فصل", file: "MembersView.swift", line: 607)
        door5Shot(app, "الدعوات والأعضاء")
        door5Finish("الدعوات والأعضاء")
    }
}
