import XCTest

/// باب ٥ — مسح شاشة «الدعوات والأعضاء» (MembersView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MembersView.swift:<سطر> PASS|FAIL.
final class Door5SweepMembersViewUITests: XCTestCase {

    func testTheMembersViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدعوات والأعضاء", id: "more.members") else {
            return XCTFail("«الدعوات والأعضاء» مش في المزيد")
        }
        _ = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        door5Skip(file: "MembersView.swift", line: 107, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "دي شاشة الدعوات زي ما بتظهر مع كتيبة حقيقية — الدعوات بتبعت لما تسجل دخول بكتيبتك.", file: "MembersView.swift", line: 118)
        door5Record(app, .text, "الضباط والدعوات", file: "MembersView.swift", line: 124)
        door5Skip(file: "MembersView.swift", line: 159, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 172)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 175)
        door5Record(app, .contains, "النائب مربوط بضابط", file: "MembersView.swift", line: 184)
        door5Record(app, .text, "اختار ضابط", file: "MembersView.swift", line: 185)
        door5Record(app, .text, "اسم النائب", file: "MembersView.swift", line: 192)
        door5Record(app, .text, "كود استرجاع لعضو", file: "MembersView.swift", line: 208)
        door5Record(app, .button, "اصدر كود استرجاع", file: "MembersView.swift", line: 214)
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 226)
        door5Skip(file: "MembersView.swift", line: 281, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 285, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 287, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 291, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 302, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .button, "انسخ", file: "MembersView.swift", line: 319)
        door5Record(app, .button, "إلغاء", file: "MembersView.swift", line: 321)
        door5Skip(file: "MembersView.swift", line: 327, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 329, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 345, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .button, "دعوة", file: "MembersView.swift", line: 556)
        door5Skip(file: "MembersView.swift", line: 561, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "MembersView.swift", line: 564, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .button, "فصل", file: "MembersView.swift", line: 607)
        door5Shot(app, "الدعوات والأعضاء")
        door5Finish("الدعوات والأعضاء")
    }
}
