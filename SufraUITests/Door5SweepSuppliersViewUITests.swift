import XCTest

/// باب ٥ — مسح شاشة «الموردين والعهد» (SuppliersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SuppliersView.swift:<سطر> PASS|FAIL.
final class Door5SweepSuppliersViewUITests: XCTestCase {

    func testTheSuppliersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الموردين والعهد", id: "more.suppliers") else {
            return XCTFail("«الموردين والعهد» مش في المزيد")
        }
        _ = app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40)
        door5Record(app, .text, "جنيه", file: "SuppliersView.swift", line: 69)
        door5Record(app, .text, "عليهم", file: "SuppliersView.swift", line: 91)
        door5Record(app, .textfield, "المبلغ", file: "SuppliersView.swift", line: 193)
        door5Record(app, .button, "سداد", file: "SuppliersView.swift", line: 197)
        door5Record(app, .button, "إلغاء", file: "SuppliersView.swift", line: 202)
        door5Record(app, .button, "سداد", file: "SuppliersView.swift", line: 239)
        door5Record(app, .text, "حساب المورد وحركاته", file: "SuppliersView.swift", line: 254)
        door5Record(app, .text, "موردين مسجلين", file: "SuppliersView.swift", line: 311)
        door5Record(app, .text, "مفيش مستحقات", file: "SuppliersView.swift", line: 328)
        door5Record(app, .text, "حركاته", file: "SuppliersView.swift", line: 332)
        door5Shot(app, "الموردين والعهد")
        door5Finish("الموردين والعهد")
    }
}
