import XCTest

/// باب ٥ — مسح شاشة «السجل» (LogView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM LogView.swift:<سطر> PASS|FAIL.
final class Door5SweepLogViewUITests: XCTestCase {

    func testTheLogViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "السجل", id: "more.log") else {
            return XCTFail("«السجل» مش في المزيد")
        }
        _ = app.navigationBars["السجل"].waitForExistence(timeout: 40)
        door5Record(app, .text, "التصنيف", file: "LogView.swift", line: 32)
        door5Record(app, .text, "الشخص", file: "LogView.swift", line: 59)
        door5Record(app, .text, "السجل", file: "LogView.swift", line: 119)
        door5Shot(app, "السجل")
        door5Finish("السجل")
    }
}
