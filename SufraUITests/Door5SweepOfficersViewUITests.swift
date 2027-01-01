import XCTest

/// باب ٥ — مسح شاشة «الضباط» (OfficersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OfficersView.swift:<سطر> PASS|FAIL.
final class Door5SweepOfficersViewUITests: XCTestCase {

    func testTheOfficersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الضباط", id: "more.officers") else {
            return XCTFail("«الضباط» مش في المزيد")
        }
        _ = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        door5Record(app, .text, "مفيش ضباط لسه. ضيف الأسماء من + فوق، وبعدها الشاشات التانية هتشتغل.", file: "OfficersView.swift", line: 62)
        door5Record(app, .text, "اللي على الضابط = صافي حسابه + اللي ناقص من أساسي الميس. أقل من 0.5 جنيه مسدّد.", file: "OfficersView.swift", line: 81)
        door5Record(app, .text, "إجازة", file: "OfficersView.swift", line: 186)
        door5Record(app, .text, "بياكل ومش دافع أساسي الميس", file: "OfficersView.swift", line: 207)
        door5Record(app, .text, "افتح السجل", file: "OfficersView.swift", line: 238)
        door5Record(app, .text, "رصيد متبقّي:", file: "OfficersView.swift", line: 269)
        door5Record(app, .button, "رجّعه", file: "OfficersView.swift", line: 279)
        door5Record(app, .text, "الإجازات", file: "OfficersView.swift", line: 305)
        door5Record(app, .text, "مفيش إجازات مسجلة.", file: "OfficersView.swift", line: 307)
        door5Record(app, .text, "تسجيل الإجازة", file: "OfficersView.swift", line: 329)
        door5Record(app, .text, "اكتب الأسماء، كل اسم في سطر (ولو عايز رقم التليفون اكتبه بعد الاسم بفاصلة)", file: "OfficersView.swift", line: 347)
        door5Record(app, .text, "إضافة ضباط", file: "OfficersView.swift", line: 362)
        door5Record(app, .textfield, "من (2026-12-15)", file: "OfficersView.swift", line: 401)
        door5Record(app, .textfield, "إلى (2026-12-20)", file: "OfficersView.swift", line: 402)
        door5Record(app, .textfield, "ملاحظة (اختياري)", file: "OfficersView.swift", line: 403)
        door5Record(app, .text, "تسجيل إجازة", file: "OfficersView.swift", line: 408)
        door5Record(app, .text, "بياناته", file: "OfficersView.swift", line: 448)
        door5Record(app, .textfield, "التليفون (01...)", file: "OfficersView.swift", line: 450)
        door5Record(app, .text, "داخل الميس من يوم (2026-12-15)", file: "OfficersView.swift", line: 452)
        door5Record(app, .text, "سيبها فاضية لو كان معانا من أول الشهر. اللي دخل في نص الشهر نصيبه من النثريات والأكل المدعوم بنسبة أيامه، ووجباته من يوم ما دخل.", file: "OfficersView.swift", line: 456)
        door5Record(app, .text, "أساسي الميس", file: "OfficersView.swift", line: 459)
        door5Record(app, .textfield, "المطلوب منه", file: "OfficersView.swift", line: 460)
        door5Record(app, .textfield, "اللي دفعه", file: "OfficersView.swift", line: 463)
        door5Record(app, .text, "حذف الضابط", file: "OfficersView.swift", line: 483)
        door5Record(app, .text, "•", file: "OfficersView.swift", line: 498)
        door5Shot(app, "الضباط")
        door5Finish("الضباط")
    }
}
