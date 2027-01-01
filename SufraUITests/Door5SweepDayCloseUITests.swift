import XCTest

/// باب ٥ — شاشة «تقفيل اليوم» (DailyCloseView.swift) من صف `home.dayclose` في الرئيسية.
/// الشاشة مابتكتبش حاجة: التست بيسجل بنودها بس.
final class Door5SweepDayCloseUITests: XCTestCase {

    func testTheDayCloseRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else { return XCTFail("تاب «الرئيسية» مش في التاب بار") }
        guard door5TapID(app, "home.dayclose") else {
            door5Skip(file: "DailyCloseView.swift", line: 116, "صف «تقفيل اليوم» مش ظاهر في الرئيسية")
            return
        }
        guard door5Shown(app, .text, "الميزان") else {
            door5Skip(file: "DailyCloseView.swift", line: 116, "شاشة «تقفيل اليوم» مش بيفتح فيها الميزان في حالة الديمو")
            return
        }

        door5Record(app, .text, "تقفيل اليوم", file: "DailyCloseView.swift", line: 116)
        door5Record(app, .button, "تم", file: "DailyCloseView.swift", line: 124)
        door5Record(app, .text, "الميزان", file: "DailyCloseView.swift", line: 200)
        door5Record(app, .text, "الأصول", file: "DailyCloseView.swift", line: 209)
        door5Record(app, .text, "المصادر", file: "DailyCloseView.swift", line: 219)
        door5Record(app, .text, "التقفيل", file: "DailyCloseView.swift", line: 365)
        door5Record(app, .text, "تفاصيل الميزان", file: "DailyCloseView.swift", line: 204)
        door5Record(app, .text, "الأصول والمصادر متساويين", file: "DailyCloseView.swift", line: 268)
        door5Record(app, .button, "حدّث تقفيل اليوم", file: "DailyCloseView.swift", line: 403)
        door5Record(app, .text, "أيام مقفولة", file: "DailyCloseView.swift", line: 483)
        door5Shot(app, "تقفيل اليوم")
        door5Finish("تقفيل اليوم")
    }
}
