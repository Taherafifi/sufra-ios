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
        door5Skip(file: "PurchasesView.swift", line: 492, "قسم «صور على وشك المسح» بيظهر بس لما يكون فيه صور عدّت ٣٠ يوم — مفيش صور كده في الديمو")
        door5Skip(file: "PurchasesView.swift", line: 531, "نفس القسم (شرح الصور اللي عدّت ٣٠ يوم) — مفيش صور كده في الديمو")
        door5Skip(file: "PurchasesView.swift", line: 540, "زرار تنزيل الصورة جوه نفس القسم — مفيش صور كده في الديمو")
        door5Record(app, .text, "جنيه", file: "PurchasesView.swift", line: 663)
        // بنود شيت «مشترى جديد» بتظهر بعد دوس زرار الإضافة
        door5TapID(app, "buy.add")
        door5Skip(file: "PurchasesView.swift", line: 700, "الشرطة «•» في شريط المستحق تحت مشترى لسه ما اتدفعش كله — مفيش مشترى كده في الديمو")
        door5Skip(file: "PurchasesView.swift", line: 727, "خانة «الوحدة» بتظهر بس لما الوحدة تكون جديدة أو بتكتبها؛ غير كده بتظهر كقائمة وحدات")
        door5Record(app, .textfield, "اشتريت خمسة كيلو طماطم بخمسين جنيه", file: "PurchasesView.swift", line: 850)
        door5Record(app, .button, "حلّل الجملة", file: "PurchasesView.swift", line: 853)
        door5Record(app, .textfield, "عدد القطع (اختياري)", file: "PurchasesView.swift", line: 904)
        door5Record(app, .text, "الدفع", file: "PurchasesView.swift", line: 916)
        door5Record(app, .text, "التصنيف", file: "PurchasesView.swift", line: 965)
        door5Record(app, .text, "افتح شاشة الغاز", file: "PurchasesView.swift", line: 974)
        door5Record(app, .text, "التوزيع على الوجبات بيتم من شاشة الغاز: هي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل.", file: "PurchasesView.swift", line: 978)
        door5Record(app, .text, "صوّر الفاتورة", file: "PurchasesView.swift", line: 992)
        door5Record(app, .button, "افتح إعدادات الجهاز", file: "PurchasesView.swift", line: 1000)
        door5Record(app, .text, "الحد 3 صور للفاتورة، وبتتخزن على الموبايل زي ما الويب بيخزنها في المتصفح.", file: "PurchasesView.swift", line: 1021)
        door5Record(app, .text, "بيحفظ...", file: "PurchasesView.swift", line: 1037)
        door5Record(app, .text, "الصورة مش موجودة على الجهاز ده", file: "PurchasesView.swift", line: 1193)
        door5Skip(file: "PurchasesView.swift", line: 1233, "نص بديل في تاريخ الأسعار لما مفيش مشتريات — الديمو فيه مشتريات")
        door5Shot(app, "المشتريات")
        door5Finish("المشتريات")
    }
}
