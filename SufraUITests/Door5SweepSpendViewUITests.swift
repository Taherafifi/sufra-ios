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
        door5Record(app, .text, "مفيش موردين عليهم مستحقات. اختار «حد تاني» واكتب الاسم.", file: "SpendView.swift", line: 85)
        door5Record(app, .text, "اسم اللي استلم", file: "SpendView.swift", line: 90)
        door5Record(app, .button, "+ مورد جديد", file: "SpendView.swift", line: 94)
        door5Record(app, .contains, "التاريخ", file: "SpendView.swift", line: 99)
        door5Record(app, .button, "سجّل المصروف", file: "SpendView.swift", line: 103)
        door5Record(app, .text, "المصاريف المسجلة", file: "SpendView.swift", line: 111)
        door5Record(app, .text, "لسه مفيش مصاريف مسجلة.", file: "SpendView.swift", line: 123)
        door5Record(app, .text, "المصروف بيخرج من الخزنة على طول. لو اللي اتدفع له مورد بينقص دينه، ولو حد تاني (سباك، عامل، بتاع تلاجات) بيتسجل باسمه ومش بينقص دين حد. غاز مدفوع من غير أنبوبة يتسجل من هنا.", file: "SpendView.swift", line: 166)
        door5Record(app, .text, "مصروف", file: "SpendView.swift", line: 172)
        door5Record(app, .button, "إلغاء", file: "SpendView.swift", line: 196)
        door5Record(app, .text, "السطر بيروح للسلة، وتقدر ترجّعه من هناك.", file: "SpendView.swift", line: 198)
        door5Shot(app, "مصروف")
        door5Finish("مصروف")
    }
}
