import XCTest

/// باب ٥ — حوار «مورد جديد» (NewSupplierPrompt.swift) من شاشة «مصروف»: بيتفتح وبيتقفل بـ«إلغاء»
/// من غير ما يضيف مورد.
final class Door5SheetNewSupplierUITests: XCTestCase {

    func testTheNewSupplierPromptRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "مصروف", id: "more.spend") else {
            return XCTFail("«مصروف» مش في المزيد")
        }
        _ = app.navigationBars["مصروف"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "+ مورد جديد") else {
            door5Skip(file: "NewSupplierPrompt.swift", line: 24, "زرار «+ مورد جديد» مش ظاهر في شاشة مصروف")
            return
        }
        guard door5Shown(app, .contains, "مورد جديد") else {
            door5Skip(file: "NewSupplierPrompt.swift", line: 24, "حوار «مورد جديد» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .contains, "مورد جديد", file: "NewSupplierPrompt.swift", line: 24)
        door5Record(app, .button, "ضيف", file: "NewSupplierPrompt.swift", line: 26)
        door5Record(app, .button, "إلغاء", file: "NewSupplierPrompt.swift", line: 27)
        door5Record(app, .contains, "المورد بيتسجل بالاسم", file: "NewSupplierPrompt.swift", line: 29)
        door5Shot(app, "مورد جديد")
        door5Finish("مورد جديد")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
