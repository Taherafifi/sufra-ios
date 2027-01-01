import XCTest

/// باب ٥ — مسح شاشة «التقفيل» (ClosingView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM ClosingView.swift:<سطر> PASS|FAIL.
final class Door5SweepClosingViewUITests: XCTestCase {

    func testTheClosingViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "التقفيل", id: "more.closing") else {
            return XCTFail("«التقفيل» مش في المزيد")
        }
        _ = app.navigationBars["التقفيل"].waitForExistence(timeout: 40)
        door5Record(app, .text, "عدّ الخزنة", file: "ClosingView.swift", line: 56)
        door5Record(app, .text, "ليّا", file: "ClosingView.swift", line: 89)
        door5Record(app, .text, "عليّا", file: "ClosingView.swift", line: 112)
        door5Record(app, .button, "سجّل عجز الجرد لو في فرق", file: "ClosingView.swift", line: 155)
        door5Record(app, .text, "التقفيل", file: "ClosingView.swift", line: 171)
        door5Shot(app, "التقفيل")
        door5Finish("التقفيل")
    }
}
