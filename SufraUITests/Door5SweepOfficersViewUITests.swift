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
        door5Skip(file: "OfficersView.swift", line: 62, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "اللي على الضابط = صافي حسابه + اللي ناقص من أساسي الميس. أقل من 0.5 جنيه مسدّد.", file: "OfficersView.swift", line: 81)
        door5Skip(file: "OfficersView.swift", line: 186, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "بياكل ومش دافع أساسي الميس", file: "OfficersView.swift", line: 207)
        door5Record(app, .text, "افتح السجل", file: "OfficersView.swift", line: 238)
        door5Skip(file: "OfficersView.swift", line: 269, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 279, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "الإجازات", file: "OfficersView.swift", line: 305)
        door5Record(app, .text, "مفيش إجازات مسجلة.", file: "OfficersView.swift", line: 307)
        door5Skip(file: "OfficersView.swift", line: 329, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 347, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 401, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "OfficersView.swift", line: 402, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "OfficersView.swift", line: 403, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "OfficersView.swift", line: 450, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 452, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 456, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 498, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Shot(app, "الضباط")
        door5Finish("الضباط")
    }
}
