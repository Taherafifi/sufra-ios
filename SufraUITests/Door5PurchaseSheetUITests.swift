import XCTest

/// باب ٥: شيت إضافة مشتريات — الحقول والأقسام والأزرار اللي كانت «غير مغطى» في سجل الـ١١٨٥.
/// التست بيفتح الشيت وبيقفله بـ«إلغاء» — مفيش شراء بيتسجل.
final class Door5PurchaseSheetUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// PurchasesView.swift:877 «الصنف» · :931 «الدفع» · :951 «الخزنة» · :966 «النوع» · :984 «صورة الفاتورة»
    /// · :1034 «إلغاء» · :1037 «سجّل».
    func testTheAddPurchaseSheetShowsItsFieldsAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(app.tapTab("المشتريات"), "تاب المشتريات مش في التاب بار")
        let add = app.buttons["buy.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "زرار + مش في شاشة المشتريات")
        add.tap()

        let door5_1142 = app.textFields["الصنف"].waitForExistence(timeout: 20)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 877, text: "الصنف", ok: door5_1142)
        XCTAssertTrue(door5_1142,
        "حقل «الصنف» مش في شيت الشراء (PurchasesView.swift:877)")
        let door5_102 = app.staticTexts["الدفع"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 931, text: "الدفع", ok: door5_102)
        XCTAssertTrue(door5_102,
        "قسم «الدفع» مش في شيت الشراء (PurchasesView.swift:931)")
        let door5_103 = app.staticTexts["الخزنة"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 951, text: "الخزنة", ok: door5_103)
        XCTAssertTrue(door5_103,
        "«الخزنة» مش في اختيار مصدر الدفع (PurchasesView.swift:951)")
        // «النوع» عنوان Picker — اللابل ممكن يبقى «النوع، <قيمة>»، فبنطابق بالاحتواء.
        let kind = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "النوع")).firstMatch
        let door5_1149 = kind.waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 966, text: "النوع", ok: door5_1149)
        XCTAssertTrue(door5_1149,
        "عنوان «النوع» مش في شيت الشراء (PurchasesView.swift:966)")
        let door5_966 = app.staticTexts["صورة الفاتورة"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 984, text: "صورة الفاتورة", ok: door5_966)
        XCTAssertTrue(door5_966,
        "قسم «صورة الفاتورة» مش في شيت الشراء (PurchasesView.swift:984)")
        let door5_112 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 1034, text: "إلغاء", ok: door5_112)
        XCTAssertTrue(door5_112,
        "«إلغاء» مش في شيت الشراء (PurchasesView.swift:1034)")
        let door5_788 = app.buttons["سجّل"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 1037, text: "سجّل", ok: door5_788)
        XCTAssertTrue(door5_788,
        "«سجّل» مش في شيت الشراء (PurchasesView.swift:1037)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
