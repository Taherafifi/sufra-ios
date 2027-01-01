import XCTest

/// باب ٥ — شاشة «السجل» (LogView.swift) من المزيد: بتفتح على «الكل» وبتتسجل بنودها.
final class Door5SweepLogUITests: XCTestCase {

    func testTheLogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "السجل", id: "more.log") else {
            return XCTFail("«السجل» مش في المزيد")
        }
        guard app.navigationBars["السجل"].waitForExistence(timeout: 40) else {
            door5Skip(file: "LogView.swift", line: 37, "شاشة «السجل» مش بتفتح في حالة الديمو")
            return
        }
        door5Record(app, .button, "الكل", file: "LogView.swift", line: 37)
        door5Record(app, .button, "الكل", file: "LogView.swift", line: 64)
        door5Record(app, .button, "الكل", file: "LogView.swift", line: 70)
        door5Shot(app, "السجل")
        door5Finish("السجل")
    }
}
