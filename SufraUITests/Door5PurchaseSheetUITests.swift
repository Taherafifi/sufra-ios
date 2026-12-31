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

        XCTAssertTrue(app.textFields["الصنف"].waitForExistence(timeout: 20),
                      "حقل «الصنف» مش في شيت الشراء (PurchasesView.swift:877)")
        XCTAssertTrue(app.staticTexts["الدفع"].waitForExistence(timeout: 10),
                      "قسم «الدفع» مش في شيت الشراء (PurchasesView.swift:931)")
        XCTAssertTrue(app.staticTexts["الخزنة"].waitForExistence(timeout: 10),
                      "«الخزنة» مش في اختيار مصدر الدفع (PurchasesView.swift:951)")
        // «النوع» عنوان Picker — اللابل ممكن يبقى «النوع، <قيمة>»، فبنطابق بالاحتواء.
        let kind = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "النوع")).firstMatch
        XCTAssertTrue(kind.waitForExistence(timeout: 10),
                      "عنوان «النوع» مش في شيت الشراء (PurchasesView.swift:966)")
        XCTAssertTrue(app.staticTexts["صورة الفاتورة"].waitForExistence(timeout: 10),
                      "قسم «صورة الفاتورة» مش في شيت الشراء (PurchasesView.swift:984)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في شيت الشراء (PurchasesView.swift:1034)")
        XCTAssertTrue(app.buttons["سجّل"].waitForExistence(timeout: 10),
                      "«سجّل» مش في شيت الشراء (PurchasesView.swift:1037)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
