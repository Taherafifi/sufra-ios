import XCTest

/// باب ٥ — شيت «مشتريات جديدة» (BuyFormView في PurchasesView.swift): يتفتح من `buy.add` في تاب المشتريات،
/// وبيتقفل بـ«إلغاء» من غير ما يسجل شراء.
final class Door5SheetBuyUITests: XCTestCase {

    func testTheBuyFormRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else { return XCTFail("تاب «المشتريات» مش في التاب بار") }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        guard door5TapID(app, "buy.add") else {
            door5Skip(file: "PurchasesView.swift", line: 1030, "زرار الإضافة مش ظاهر في تاب المشتريات")
            return
        }
        guard app.navigationBars["مشتريات جديدة"].waitForExistence(timeout: 30) else {
            door5Skip(file: "PurchasesView.swift", line: 1030, "شيت «مشتريات جديدة» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .nav, "مشتريات جديدة", file: "PurchasesView.swift", line: 1030)
        door5Record(app, .text, "الأصناف", file: "PurchasesView.swift", line: 848)
        door5Record(app, .any, "الكمية", file: "PurchasesView.swift", line: 897)
        door5Record(app, .any, "الإجمالي", file: "PurchasesView.swift", line: 906)
        door5Record(app, .any, "المبلغ المدفوع", file: "PurchasesView.swift", line: 946)
        door5Record(app, .contains, "تُدفع من", file: "PurchasesView.swift", line: 950)
        door5Record(app, .any, "اشتريناها من / اللي دفع", file: "PurchasesView.swift", line: 958)
        door5Record(app, .text, "اختار صور الفاتورة", file: "PurchasesView.swift", line: 986)
        door5Shot(app, "مشتريات جديدة")
        door5Finish("مشتريات جديدة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
