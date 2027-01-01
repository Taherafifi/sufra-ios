import XCTest

/// باب ٥ — مسح شاشة «دفتر الخزنة» (CashBookView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM CashBookView.swift:<سطر> PASS|FAIL.
final class Door5SweepCashBookViewUITests: XCTestCase {

    func testTheCashBookViewScreenRecordsItsNamedItems() {
        // #820 «العدّ الفعلي» بيظهر لما يكون فيه عدّ مسجّل لليوم. `SUFRA_DEMO_SHORT_COUNT` بيحط
        // عدّ ٧٠٠٠ على يوم النهاردة (والدرج ٧١١٤)، فالسطرين بيظهروا مع فرق العجز.
        let app = door5DemoOwner(env: ["SUFRA_DEMO_SHORT_COUNT": "7000"])
        guard door5OpenMore(app, "دفتر الخزنة", id: "more.cashbook") else {
            return XCTFail("«دفتر الخزنة» مش في المزيد")
        }
        _ = app.navigationBars["دفتر الخزنة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الرصيد الحالي (دفتر)", file: "CashBookView.swift", line: 41)
        door5Record(app, .text, "الدفتر ده للقراءة — مفيش حركة بتتكتب منه. كل سطر جايب من الشاشة اللي حصلت فيها: التحصيل (دفعة من ضابط)، إيداع أساسي الميس وتكملته، كاش ضيف، عهدة ورجوع عهدة، شراء بضاعة، المصروف وسداد المورد، تصفية ضابط، وتحصيل عجز استلام. الرصيد الافتتاحي من رصيد البداية.", file: "CashBookView.swift", line: 52)
        door5Record(app, .text, "العدّ اللي بتكتبه تحت بيتسجل للمقارنة بس، ومش بيحرّك الدفتر ولا بيضيف سطر في الدفتر.", file: "CashBookView.swift", line: 55)
        door5Record(app, .text, "مقارنة بالعدّ", file: "CashBookView.swift", line: 61)
        door5Record(app, .text, "العدّ الفعلي (اختياري)", file: "CashBookView.swift", line: 62)
        door5Record(app, .button, "سجّل العدّ", file: "CashBookView.swift", line: 65)
        door5Record(app, .text, "من غير تاريخ", file: "CashBookView.swift", line: 79)
        door5Record(app, .text, "دفتر الخزنة", file: "CashBookView.swift", line: 104)
        door5Record(app, .text, "العدّ الفعلي", file: "CashBookView.swift", line: 143)
        door5Shot(app, "دفتر الخزنة")
        door5Finish("دفتر الخزنة")
    }
}
