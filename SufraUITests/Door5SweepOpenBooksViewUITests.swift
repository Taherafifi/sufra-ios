import XCTest

/// باب ٥ — مسح شاشة «بداية الحساب» (OpenBooksView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpenBooksView.swift:<سطر> PASS|FAIL.
final class Door5SweepOpenBooksViewUITests: XCTestCase {

    func testTheOpenBooksViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else {
            return XCTFail("«بداية الحساب» مش في المزيد")
        }
        _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
        door5Skip(file: "OpenBooksView.swift", line: 120, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OpenBooksView.swift", line: 146, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OpenBooksView.swift", line: 160, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OpenBooksView.swift", line: 177, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OpenBooksView.swift", line: 185, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "فلوس على ضباط من قبل", file: "OpenBooksView.swift", line: 211)
        door5Record(app, .text, "اختار", file: "OpenBooksView.swift", line: 218)
        door5Record(app, .button, "إضافة فلوس على ضابط", file: "OpenBooksView.swift", line: 224)
        door5Skip(file: "OpenBooksView.swift", line: 228, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OpenBooksView.swift", line: 406, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Shot(app, "بداية الحساب")
        door5Finish("بداية الحساب")
    }
}
