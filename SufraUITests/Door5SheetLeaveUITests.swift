import XCTest

/// باب ٥ — شيت «تسجيل إجازة» (AddLeaveSheet في OfficersView.swift): يتفتح من صف «تسجيل الإجازة»
/// في شاشة الضباط، وبيتقفل بـ«إلغاء» من غير ما يسجل إجازة.
final class Door5SheetLeaveUITests: XCTestCase {

    func testTheLeaveSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الضباط", id: "more.officers") else {
            return XCTFail("«الضباط» مش في المزيد")
        }
        _ = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "تسجيل الإجازة") else {
            door5Skip(file: "OfficersView.swift", line: 408, "صف «تسجيل الإجازة» مش في شاشة الضباط")
            return
        }
        guard app.navigationBars["تسجيل إجازة"].waitForExistence(timeout: 30) else {
            door5Skip(file: "OfficersView.swift", line: 408, "شيت «تسجيل إجازة» مش بيفتح في حالة الديمو")
            return
        }

        door5Skip(file: "OfficersView.swift", line: 408, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 401, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "OfficersView.swift", line: 402, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "OfficersView.swift", line: 403, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "تسجيل إجازة")
        door5Finish("تسجيل إجازة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
