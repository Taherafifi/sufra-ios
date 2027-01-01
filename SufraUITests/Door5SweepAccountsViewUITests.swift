import XCTest

/// باب ٥ — مسح شاشة «الحساب» (AccountsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM AccountsView.swift:<سطر> PASS|FAIL.
final class Door5SweepAccountsViewUITests: XCTestCase {

    func testTheAccountsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        door5Record(app, .text, "ضيف الضباط الأول من «الضباط».", file: "AccountsView.swift", line: 39)
        door5Record(app, .contains, "العرض", file: "AccountsView.swift", line: 48)
        door5Record(app, .text, "كروت", file: "AccountsView.swift", line: 49)
        door5Record(app, .text, "النثريات المستهلكة بتتقسم بالتساوي على كل الضباط. الغاز والهالك الموزّع بيتحسبوا على الوجبات، يعني على اللي أكل. وأكل الوجبة على اللي أكلها. وأساسي الميس اللي الضابط دفعه بيتحسب دفعة مقدّمة على اللي أكله: الصافي في التصفية = حسابه − اللي دفعه.", file: "AccountsView.swift", line: 99)
        door5Record(app, .text, "الضابط", file: "AccountsView.swift", line: 220)
        door5Record(app, .text, "أكل", file: "AccountsView.swift", line: 221)
        door5Record(app, .text, "نثريات+غاز", file: "AccountsView.swift", line: 222)
        door5Record(app, .text, "مدعوم", file: "AccountsView.swift", line: 223)
        door5Record(app, .text, "مرحّل", file: "AccountsView.swift", line: 224)
        door5Record(app, .text, "مدفوع", file: "AccountsView.swift", line: 225)
        door5Record(app, .text, "الصافي", file: "AccountsView.swift", line: 226)
        door5Record(app, .text, "آخر الدفعات", file: "AccountsView.swift", line: 276)
        door5Record(app, .text, "مفيش دفعات.", file: "AccountsView.swift", line: 283)
        door5Record(app, .text, "المبلغ", file: "AccountsView.swift", line: 328)
        door5Record(app, .text, "دفع", file: "AccountsView.swift", line: 343)
        door5Record(app, .button, "إلغاء", file: "AccountsView.swift", line: 346)
        door5Record(app, .text, "بيحفظ...", file: "AccountsView.swift", line: 348)
        door5Record(app, .text, "حفظ", file: "AccountsView.swift", line: 348)
        door5Record(app, .text, "وجباته", file: "AccountsView.swift", line: 407)
        door5Record(app, .text, "مفيش وجبات على حسابه.", file: "AccountsView.swift", line: 409)
        door5Record(app, .text, "مشاركة الكشف PDF", file: "AccountsView.swift", line: 429)
        door5Record(app, .text, "مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني.", file: "AccountsView.swift", line: 434)
        door5Record(app, .button, "تم", file: "AccountsView.swift", line: 445)
        door5Shot(app, "الحساب")
        door5Finish("الحساب")
    }
}
