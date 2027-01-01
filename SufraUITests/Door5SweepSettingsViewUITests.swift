import XCTest

/// باب ٥ — مسح شاشة «الإعدادات» (SettingsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SettingsView.swift:<سطر> PASS|FAIL.
final class Door5SweepSettingsViewUITests: XCTestCase {

    func testTheSettingsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الإعدادات", id: "more.settings") else {
            return XCTFail("«الإعدادات» مش في المزيد")
        }
        _ = app.navigationBars["الإعدادات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "طريقة العرض", file: "SettingsView.swift", line: 44)
        door5Record(app, .text, "الوضع المبسّط", file: "SettingsView.swift", line: 46)
        door5Record(app, .text, "البيانات الأساسية", file: "SettingsView.swift", line: 57)
        door5Record(app, .text, "اسم اللي ماسك الميس", file: "SettingsView.swift", line: 58)
        door5Record(app, .text, "رقم واتساب المسؤول", file: "SettingsView.swift", line: 60)
        door5Record(app, .text, "أساسي الميس الافتراضي", file: "SettingsView.swift", line: 62)
        door5Record(app, .text, "رصيد الخزنة الافتتاحي", file: "SettingsView.swift", line: 65)
        door5Record(app, .text, "النثريات", file: "SettingsView.swift", line: 71)
        door5Record(app, .text, "مفيش خانة للغاز: الغاز بيتوزّع من الأنبوبة على الوجبات اللي استخدمته. ولو دفعت غاز من غير أنبوبة، سجّله من شاشة «مصروف» في المزيد.", file: "SettingsView.swift", line: 72)
        door5Record(app, .button, "حفظ", file: "SettingsView.swift", line: 79)
        door5Record(app, .text, "التنبيهات", file: "SettingsView.swift", line: 85)
        door5Record(app, .text, "التنبيهات", file: "SettingsView.swift", line: 87)
        door5Record(app, .text, "تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول.", file: "SettingsView.swift", line: 90)
        door5Record(app, .text, "النسخة والصيانة", file: "SettingsView.swift", line: 100)
        door5Record(app, .text, "فكّرني بالنسخة كل (أيام)", file: "SettingsView.swift", line: 101)
        door5Record(app, .text, "النسخة الاحتياطية", file: "SettingsView.swift", line: 105)
        door5Record(app, .text, "السلة والسجل ودليل الاستخدام ومعالج القفل في «المزيد»، عشان كل حاجة ليها باب واحد.", file: "SettingsView.swift", line: 108)
        door5Skip(file: "SettingsView.swift", line: 116, "تنبيه «الخانات دي لازم تكون أرقام» بيظهر بعد إدخال رقم غلط في خانة — مش حالة الديمو")
        door5Record(app, .text, "تغيير أساسي الميس مش بيغيّر اللي دفعوه، بس بيحدد المطلوب من كل ضابط ليه رقمه الخاص.", file: "SettingsView.swift", line: 131)
        door5Record(app, .text, "الإعدادات", file: "SettingsView.swift", line: 137)
        // قسم النسخة والاسترجاع في شاشة BackupView، بتتفتح من صف «النسخة الاحتياطية»
        door5Tap(app, .text, "النسخة الاحتياطية")
        door5Record(app, .text, "النسخة الحالية", file: "SettingsView.swift", line: 306, swipes: 40)
        door5Skip(file: "SettingsView.swift", line: 307, "السطر بيقول «مفيش نسخة» بس لما المستند فاضي — الديمو عنده مستند فالسطر بيبقى عدد الحروف", itemText: "مفيش نسخة.")
        door5Record(app, .button, "مشاركة النسخة", file: "SettingsView.swift", line: 313, swipes: 40)
        door5Record(app, .text, "استرجاع", file: "SettingsView.swift", line: 322, swipes: 40)
        door5Record(app, .button, "استرجاع من النص", file: "SettingsView.swift", line: 332, swipes: 40)
        door5Shot(app, "الإعدادات")
        door5Finish("الإعدادات")
    }
}
