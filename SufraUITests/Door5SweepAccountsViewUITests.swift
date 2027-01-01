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
        door5Skip(file: "AccountsView.swift", line: 39, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "AccountsView.swift", line: 48, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "AccountsView.swift", line: 49, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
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
        door5Record(app, .text, "مفيش وجبات على حسابه.", file: "AccountsView.swift", line: 409)
        door5Record(app, .text, "مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني.", file: "AccountsView.swift", line: 434)
        door5Shot(app, "الحساب")
        door5Finish("الحساب")
    }
}
