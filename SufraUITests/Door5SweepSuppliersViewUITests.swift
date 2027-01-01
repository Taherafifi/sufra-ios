import XCTest

/// باب ٥ — مسح شاشة «الموردين والعهد» (SuppliersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SuppliersView.swift:<سطر> PASS|FAIL.
final class Door5SweepSuppliersViewUITests: XCTestCase {

    func testTheSuppliersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الموردين والعهد", id: "more.suppliers") else {
            return XCTFail("«الموردين والعهد» مش في المزيد")
        }
        _ = app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40)
        door5Record(app, .text, "إجمالي المستحق للموردين", file: "SuppliersView.swift", line: 61)
        door5Record(app, .text, "جنيه", file: "SuppliersView.swift", line: 69)
        door5Record(app, .text, "عهد مع المسؤولين", file: "SuppliersView.swift", line: 79)
        door5Record(app, .text, "عليهم", file: "SuppliersView.swift", line: 91)
        door5Record(app, .text, "مستحقة", file: "SuppliersView.swift", line: 183)
        door5Record(app, .button, "سداد", file: "SuppliersView.swift", line: 197)
        // شيت السداد (المبلغ/إلغاء/تاريخ السداد) مابيترسمش غير بعد دوس «سداد»
        door5Tap(app, .button, "سداد")
        door5Record(app, .textfield, "المبلغ", file: "SuppliersView.swift", line: 193)
        door5Record(app, .button, "إلغاء", file: "SuppliersView.swift", line: 202)
        door5Record(app, .text, "تاريخ السداد", file: "SuppliersView.swift", line: 211)
        door5Record(app, .text, "تاريخ السداد", file: "SuppliersView.swift", line: 224)
        door5Record(app, .button, "سداد", file: "SuppliersView.swift", line: 239)
        door5Record(app, .text, "حساب المورد وحركاته", file: "SuppliersView.swift", line: 254)
        door5Record(app, .text, "موردين ليهم فلوس", file: "SuppliersView.swift", line: 289)
        door5Record(app, .text, "مفيش مستحقات.", file: "SuppliersView.swift", line: 291)
        door5Record(app, .text, "موردين مسجلين", file: "SuppliersView.swift", line: 311)
        door5Record(app, .text, "مفيش مستحقات", file: "SuppliersView.swift", line: 328)
        door5Record(app, .text, "حركاته", file: "SuppliersView.swift", line: 332)
        door5Record(app, .text, "موردين دفعوا زيادة", file: "SuppliersView.swift", line: 353)
        door5Record(app, .text, "دفع زيادة", file: "SuppliersView.swift", line: 364)
        door5Record(app, .text, "موردين متأرشفين", file: "SuppliersView.swift", line: 381)
        door5Record(app, .text, "العهد مع المسؤولين", file: "SuppliersView.swift", line: 407)
        door5Record(app, .text, "مفيش مستحقات ولا عهد.", file: "SuppliersView.swift", line: 420)
        door5Record(app, .text, "سداد المورد بيخرج من الخزنة وبينقص اللي ليه. اللي ليه = ديون افتتاحية + اللي لسه على كل شراء − كل اللي اتدفع له من الخزنة. لو اتدفع له أكتر من اللي ليه بيظهر «دفع زيادة».", file: "SuppliersView.swift", line: 446)
        door5Skip(file: "SuppliersView.swift", line: 481, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Shot(app, "الموردين والعهد")
        door5Finish("الموردين والعهد")
    }
}
