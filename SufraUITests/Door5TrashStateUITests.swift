import XCTest

/// باب ٥ — شاشة «السلة» وفيها صف.
///
/// السلة فاضية في الديمو العادي، والزرارين اللي على الصف («استرجاع» و«حذف نهائي») جوّه فرع
/// `if item.canRestore` / `ForEach(trash)`. `AppModel.enterDemo` بياخد `SUFRA_DEMO_TRASH=1`
/// وبيحط صف واحد على النسخة اللي فتحت بس — `DemoData` نفسه ما بيتغيّرش.
///
/// الوصول: تاب «المخزون» ← منيو أدوات المخزون (`inventory.more`) ← «السلة» (الرابط في
/// `InventoryView.swift:125`، والمسار `.trash` في :149).
///
/// البنود اللي بيتثبتها (أرقام السطور من `Sufra/TrashView.swift`):
/// :106 «استرجاع» · :111 «حذف نهائي» · :139 «احذف نهائي» (تنبيه الحذف) · :145 «إلغاء» (نفس التنبيه)
final class Door5TrashStateUITests: XCTestCase {

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_TRASH"] = "1"
        app.launch()
        return app
    }

    func testTheTrashWithARowRecordsRestorePurgeAndThePurgeDialog() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية مافتحتش")
        guard app.tapTab("المخزون") else { return XCTFail("تاب «المخزون» مش في الشريط") }

        let more = app.buttons["inventory.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 40), "منيو أدوات المخزون مش ظاهر")
        more.tap()
        let bin = app.buttons["السلة"]
        XCTAssertTrue(bin.waitForExistence(timeout: 20), "«السلة» مش في منيو أدوات المخزون")
        bin.tap()
        XCTAssertTrue(app.navigationBars["السلة"].waitForExistence(timeout: 40),
                      "شاشة «السلة» مافتحتش — `SUFRA_DEMO_TRASH` مش واصل")

        door5Record(app, .button, "استرجاع", file: "TrashView.swift", line: 106)
        door5Record(app, .button, "حذف نهائي", file: "TrashView.swift", line: 111)

        // تنبيه «حذف نهائي» لصف واحد: بيتفتح من زرار الصف، وبيتقفل بـ«إلغاء» — مفيش حذف بيتنفذ.
        let purge = app.buttons["trash.purge"].firstMatch
        XCTAssertTrue(purge.exists, "زرار «حذف نهائي» مش في صف السلة")
        purge.tap()
        XCTAssertTrue(app.buttons["trash.purgeConfirm"].waitForExistence(timeout: 20),
                      "تنبيه الحذف النهائي مافتحش")
        door5Record(app, .button, "احذف نهائي", file: "TrashView.swift", line: 139)
        door5Record(app, .button, "إلغاء", file: "TrashView.swift", line: 145)

        app.buttons["إلغاء"].firstMatch.tap()
        XCTAssertTrue(app.buttons["trash.purge"].waitForExistence(timeout: 20),
                      "التنبيه ما اتقفلش بـ«إلغاء»")
        door5Finish("السلة")
    }
}
