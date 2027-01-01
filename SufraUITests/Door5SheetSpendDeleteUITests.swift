import XCTest

/// باب ٥ — سؤال حذف سطر المصروف (SpendView.swift): بيتفتح من `spend.delete` في الصف،
/// وبيتقفل بـ«إلغاء» من غير ما يمسح السطر.
final class Door5SheetSpendDeleteUITests: XCTestCase {

    func testTheSpendDeleteDialogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "مصروف", id: "more.spend") else {
            return XCTFail("«مصروف» مش في المزيد")
        }
        _ = app.navigationBars["مصروف"].waitForExistence(timeout: 40)
        guard door5TapID(app, "spend.delete") else {
            door5Skip(file: "SpendView.swift", line: 184, "مفيش سطر مصروف في حالة الديمو، فزرار الحذف مش ظاهر")
            return
        }

        door5Record(app, .contains, "تمسح السطر ده", file: "SpendView.swift", line: 184)
        door5Record(app, .button, "امسح", file: "SpendView.swift", line: 191)
        door5Record(app, .button, "إلغاء", file: "SpendView.swift", line: 196)
        door5Record(app, .contains, "السطر بيروح للسلة", file: "SpendView.swift", line: 198)
        door5Shot(app, "حذف مصروف")
        door5Finish("حذف مصروف")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
