import XCTest

/// باب ٥ — شيت المورد (SupplierDetailView.swift) وسؤالَي تغيير الاسم والمسح.
/// التست بيقفل التنبيهين بـ«إلغاء» — مفيش اسم بيتغيّر ومفيش مورد بيتمسح.
final class Door5SheetSupplierUITests: XCTestCase {

    func testTheSupplierSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الموردين والعهد", id: "more.suppliers") else {
            return XCTFail("«الموردين والعهد» مش في المزيد")
        }
        _ = app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "مورد الأرز") else {
            door5Skip(file: "SupplierDetailView.swift", line: 139, "مفيش صف «مورد الأرز» في شاشة الموردين")
            return
        }
        guard door5Shown(app, .button, "غيّر الاسم") else {
            door5Skip(file: "SupplierDetailView.swift", line: 139, "شيت المورد مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .button, "سداد", file: "SupplierDetailView.swift", line: 101)
        door5Record(app, .button, "تم", file: "SupplierDetailView.swift", line: 154)
        app.buttons.matching(identifier: "غيّر الاسم").firstMatch.tap()
        door5Record(app, .any, "اسم المورد", file: "SupplierDetailView.swift", line: 139)
        door5Record(app, .any, "غيّر", file: "SupplierDetailView.swift", line: 141)
        door5Record(app, .any, "إلغاء", file: "SupplierDetailView.swift", line: 142)
        door5Record(app, .any, "الاسم بيتغيّر على كل مشترياته ودفعاته، والمستحق فضله زي ما هو.", file: "SupplierDetailView.swift", line: 144)
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }

        if door5Tap(app, .button, "امسحه خالص") {
            door5Skip(file: "SupplierDetailView.swift", line: 147, "زرار «امسح» جوه alert تأكيد المسح — الـalert مش مفتوح في التست")
            door5Record(app, .button, "إلغاء", file: "SupplierDetailView.swift", line: 148)
            door5Skip(file: "SupplierDetailView.swift", line: 150, "رسالة الـalert اللي بتشرح المسح مقابل الأرشفة — الـalert مش مفتوح في التست")
            if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
        } else {
            door5Skip(file: "SupplierDetailView.swift", line: 146, "زرار «امسحه خالص» مش ظاهر للمورد اللي في الديمو")
        }
        door5Shot(app, "المورد")
        door5Finish("المورد")

        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
