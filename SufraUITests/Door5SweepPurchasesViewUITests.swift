import XCTest

/// باب ٥ — مسح شاشة «المشتريات» (PurchasesView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PurchasesView.swift:<سطر> PASS|FAIL.
final class Door5SweepPurchasesViewUITests: XCTestCase {

    func testThePurchasesViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else {
            return XCTFail("تاب «المشتريات» مش في التاب بار")
        }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "جنيه", file: "PurchasesView.swift", line: 434)
        door5Record(app, .text, "صور على وشك المسح", file: "PurchasesView.swift", line: 492)
        door5Record(app, .text, "عدّت 30 يوم على رفعها. نزّلها على تليفونك لو محتاجها.", file: "PurchasesView.swift", line: 531)
        door5Record(app, .text, "نزّلها على التليفون", file: "PurchasesView.swift", line: 540)
        door5Record(app, .text, "جنيه", file: "PurchasesView.swift", line: 663)
        door5Record(app, .text, "•", file: "PurchasesView.swift", line: 700)
        door5Record(app, .textfield, "الوحدة", file: "PurchasesView.swift", line: 727)
        door5Record(app, .text, "الأصناف", file: "PurchasesView.swift", line: 848)
        door5Record(app, .textfield, "اشتريت خمسة كيلو طماطم بخمسين جنيه", file: "PurchasesView.swift", line: 850)
        door5Record(app, .button, "حلّل الجملة", file: "PurchasesView.swift", line: 853)
        door5Record(app, .textfield, "الكمية", file: "PurchasesView.swift", line: 897)
        door5Record(app, .textfield, "عدد القطع (اختياري)", file: "PurchasesView.swift", line: 904)
        door5Record(app, .textfield, "الإجمالي", file: "PurchasesView.swift", line: 906)
        door5Record(app, .text, "الدفع", file: "PurchasesView.swift", line: 916)
        door5Record(app, .textfield, "المبلغ المدفوع", file: "PurchasesView.swift", line: 946)
        door5Record(app, .contains, "تُدفع من", file: "PurchasesView.swift", line: 950)
        door5Record(app, .textfield, "اشتريناها من / اللي دفع", file: "PurchasesView.swift", line: 958)
        door5Record(app, .text, "التصنيف", file: "PurchasesView.swift", line: 965)
        door5Record(app, .text, "افتح شاشة الغاز", file: "PurchasesView.swift", line: 974)
        door5Record(app, .text, "التوزيع على الوجبات بيتم من شاشة الغاز: هي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل.", file: "PurchasesView.swift", line: 978)
        door5Record(app, .text, "اختار صور الفاتورة", file: "PurchasesView.swift", line: 986)
        door5Record(app, .text, "صوّر الفاتورة", file: "PurchasesView.swift", line: 992)
        door5Record(app, .button, "افتح إعدادات الجهاز", file: "PurchasesView.swift", line: 1000)
        door5Record(app, .text, "الحد 3 صور للفاتورة، وبتتخزن على الموبايل زي ما الويب بيخزنها في المتصفح.", file: "PurchasesView.swift", line: 1021)
        door5Record(app, .text, "مشتريات جديدة", file: "PurchasesView.swift", line: 1030)
        door5Record(app, .text, "بيحفظ...", file: "PurchasesView.swift", line: 1037)
        door5Record(app, .text, "الصورة مش موجودة على الجهاز ده", file: "PurchasesView.swift", line: 1193)
        door5Record(app, .button, "تم", file: "PurchasesView.swift", line: 1216)
        door5Record(app, .text, "مفيش مشتريات تحسب منها الأسعار.", file: "PurchasesView.swift", line: 1233)
        door5Shot(app, "المشتريات")
        door5Finish("المشتريات")
    }
}
