import XCTest

/// باب ٥ — مسح شاشة «بداية الحساب» (OpenBooksView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpenBooksView.swift:<سطر> PASS|FAIL.
final class Door5SweepOpenBooksViewUITests: XCTestCase {

    func testTheOpenBooksViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else {
            return XCTFail("«بداية الحساب» مش في المزيد")
        }
        _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
        door5Record(app, .text, "فرق لسه", file: "OpenBooksView.swift", line: 120)
        door5Record(app, .text, "اختار", file: "OpenBooksView.swift", line: 218)
        door5Record(app, .contains, "الخانة", file: "OpenBooksView.swift", line: 406)
        door5Shot(app, "بداية الحساب")
        door5Finish("بداية الحساب")
    }
}
