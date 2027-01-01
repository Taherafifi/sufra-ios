import XCTest

/// باب ٥ — مسح شاشة «الوجبات» (MealsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MealsView.swift:<سطر> PASS|FAIL.
final class Door5SweepMealsViewUITests: XCTestCase {

    func testTheMealsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else {
            return XCTFail("تاب «الوجبات» مش في التاب بار")
        }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "احذف", file: "MealsView.swift", line: 228)
        door5Record(app, .text, "تعديل", file: "MealsView.swift", line: 233)
        door5Record(app, .text, "كقالب", file: "MealsView.swift", line: 239)
        door5Record(app, .text, "رجّع توزيع الغاز", file: "MealsView.swift", line: 246)
        door5Record(app, .button, "احذف", file: "MealsView.swift", line: 283)
        door5Record(app, .button, "إلغاء", file: "MealsView.swift", line: 285)
        door5Record(app, .text, "وجبات محفوظة", file: "MealsView.swift", line: 450)
        door5Record(app, .text, "دوس على وجبة محفوظة تفتح وجبة جديدة بنفس المكوّنات.", file: "MealsView.swift", line: 471)
        door5Record(app, .text, "جنيه", file: "MealsView.swift", line: 569)
        door5Record(app, .text, "للفرد", file: "MealsView.swift", line: 576)
        door5Record(app, .text, "صرف (من غير فلوس)", file: "MealsView.swift", line: 649)
        door5Record(app, .text, "مفيش أصناف في المخزن. سجّل المشتريات الأول.", file: "MealsView.swift", line: 659)
        door5Record(app, .text, "اختار الصنف", file: "MealsView.swift", line: 663)
        door5Record(app, .textfield, "اسم الوجبة", file: "MealsView.swift", line: 810)
        door5Record(app, .text, "وجبة مدعومة", file: "MealsView.swift", line: 816)
        door5Record(app, .text, "مجانية للي أكلها، وتكلفتها بتتقسم بالتساوي على كل الضباط — فاللي ماكلش بيدفع نصيب اللي أكل.", file: "MealsView.swift", line: 818)
        door5Record(app, .text, "المكونات", file: "MealsView.swift", line: 825)
        door5Record(app, .text, "مخزن", file: "MealsView.swift", line: 831)
        door5Record(app, .text, "صرف", file: "MealsView.swift", line: 832)
        door5Record(app, .text, "صرف — بدون سعر", file: "MealsView.swift", line: 852)
        door5Record(app, .text, "ضيف صنف", file: "MealsView.swift", line: 868)
        door5Record(app, .textfield, "أو اكتب تكلفة الوجبة جاهزة", file: "MealsView.swift", line: 873)
        door5Record(app, .text, "التكلفة الجاهزة بتُستخدم بس لو مفيش أصناف مسجلة.", file: "MealsView.swift", line: 877)
        door5Record(app, .text, "مين أكل", file: "MealsView.swift", line: 883)
        door5Record(app, .text, "الضيوف", file: "MealsView.swift", line: 893)
        door5Record(app, .textfield, "عدد الضيوف", file: "MealsView.swift", line: 894)
        door5Record(app, .contains, "الضيوف", file: "MealsView.swift", line: 897)
        door5Record(app, .contains, "المضيف", file: "MealsView.swift", line: 904)
        door5Record(app, .text, "اختار الضابط", file: "MealsView.swift", line: 905)
        door5Record(app, .textfield, "اسم الضيف (اختياري)", file: "MealsView.swift", line: 909)
        door5Record(app, .text, "إجمالي التكلفة", file: "MealsView.swift", line: 916)
        door5Record(app, .text, "غاز", file: "MealsView.swift", line: 937)
        door5Record(app, .text, "غاز من الأنبوبة", file: "MealsView.swift", line: 940)
        door5Record(app, .text, "مفيش أنبوبة غاز مفتوحة دلوقتي، فمفيش غاز يتحسب على الوجبة دي. سجّل الأنبوبة من المشتريات لو الوجبة استخدمت غاز.", file: "MealsView.swift", line: 958)
        door5Record(app, .text, "وجبة جديدة", file: "MealsView.swift", line: 968)
        door5Record(app, .text, "تعديل وجبة", file: "MealsView.swift", line: 968)
        door5Record(app, .text, "بيحفظ...", file: "MealsView.swift", line: 975)
        door5Record(app, .text, "احفظ", file: "MealsView.swift", line: 975)
        door5Record(app, .text, "(إجازة)", file: "MealsView.swift", line: 1035)
        door5Shot(app, "الوجبات")
        door5Finish("الوجبات")
    }
}
