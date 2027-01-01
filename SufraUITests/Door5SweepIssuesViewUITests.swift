import XCTest

/// باب ٥ — مسح شاشة «الصرف» (IssuesView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM IssuesView.swift:<سطر> PASS|FAIL.
final class Door5SweepIssuesViewUITests: XCTestCase {

    func testTheIssuesViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الصرف", id: "more.issues") else {
            return XCTFail("«الصرف» مش في المزيد")
        }
        _ = app.navigationBars["الصرف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الصرف", file: "IssuesView.swift", line: 71)
        door5Record(app, .text, "تسجيل صرف", file: "IssuesView.swift", line: 76)
        door5Record(app, .text, "التاريخ", file: "IssuesView.swift", line: 97)
        door5Record(app, .text, "فاضي", file: "IssuesView.swift", line: 241)
        door5Record(app, .text, "من غير تاريخ", file: "IssuesView.swift", line: 284)
        door5Shot(app, "الصرف")
        door5Finish("الصرف")
    }
}
