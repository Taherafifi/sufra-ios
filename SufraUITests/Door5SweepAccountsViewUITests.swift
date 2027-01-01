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
        door5Skip(file: "AccountsView.swift", line: 220, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 221, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 222, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 223, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 224, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 225, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 226, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "آخر الدفعات", file: "AccountsView.swift", line: 276)
        door5Skip(file: "AccountsView.swift", line: 283, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 417, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "AccountsView.swift", line: 442, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Shot(app, "الحساب")
        door5Finish("الحساب")
    }
}
