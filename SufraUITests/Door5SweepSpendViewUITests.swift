import XCTest

/// باب ٥ — مسح شاشة «مصروف» (SpendView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SpendView.swift:<سطر> PASS|FAIL.
final class Door5SweepSpendViewUITests: XCTestCase {

    func testTheSpendViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "مصروف", id: "more.spend") else {
            return XCTFail("«مصروف» مش في المزيد")
        }
        _ = app.navigationBars["مصروف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "مصروف جديد", file: "SpendView.swift", line: 72)
        door5Record(app, .text, "المبلغ", file: "SpendView.swift", line: 73)
        door5Record(app, .contains, "اتدفع لمين", file: "SpendView.swift", line: 76)
        door5Record(app, .text, "اختار", file: "SpendView.swift", line: 77)
        door5Skip(file: "SpendView.swift", line: 85, "نص بديل بيظهر بس لما مفيش موردين عليهم مستحقات — الديمو فيه موردين")
        door5Skip(file: "SpendView.swift", line: 90, "خانة «اسم اللي استلم» بتظهر بعد اختيار «حد تاني» من القائمة")
        door5Record(app, .button, "+ مورد جديد", file: "SpendView.swift", line: 94)
        door5Record(app, .contains, "التاريخ", file: "SpendView.swift", line: 99)
        door5Record(app, .button, "سجّل المصروف", file: "SpendView.swift", line: 103)
        door5Record(app, .text, "المصاريف المسجلة", file: "SpendView.swift", line: 111)
        door5Skip(file: "SpendView.swift", line: 123, "نص الحالة الفاضية للمصاريف — الديمو فيه مصاريف مسجلة")
        door5Record(app, .text, "المصروف بيخرج من الخزنة على طول. لو اللي اتدفع له مورد بينقص دينه، ولو حد تاني (سباك، عامل، بتاع تلاجات) بيتسجل باسمه ومش بينقص دين حد. غاز مدفوع من غير أنبوبة يتسجل من هنا.", file: "SpendView.swift", line: 166)
        door5Record(app, .text, "مصروف", file: "SpendView.swift", line: 172)
        door5Shot(app, "مصروف")
        door5Finish("مصروف")
    }
}
