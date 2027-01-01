import XCTest

/// باب ٥ — مسح شاشة «حسابي» (AccountView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM AccountView.swift:<سطر> PASS|FAIL.
final class Door5SweepAccountViewUITests: XCTestCase {

    func testTheAccountViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "حسابي", id: "more.account") else {
            return XCTFail("«حسابي» مش في المزيد")
        }
        _ = app.navigationBars["حسابي"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الكتيبة", file: "AccountView.swift", line: 49)
        door5Record(app, .text, "سؤال الأمان", file: "AccountView.swift", line: 72)
        door5Record(app, .text, "تغيير إيميل الدخول", file: "AccountView.swift", line: 89)
        door5Record(app, .text, "كشف حسابي", file: "AccountView.swift", line: 109)
        door5Record(app, .text, "كشف حسابي", file: "AccountView.swift", line: 120)
        door5Record(app, .text, "خروج من الحساب", file: "AccountView.swift", line: 140)
        door5Record(app, .text, "حسابي", file: "AccountView.swift", line: 186)
        door5Record(app, .text, "الإيميل الجديد", file: "AccountView.swift", line: 233)
        door5Record(app, .textfield, "الإيميل الجديد", file: "AccountView.swift", line: 234)
        door5Record(app, .button, "غيّر الإيميل", file: "AccountView.swift", line: 246)
        door5Record(app, .text, "تغيير الإيميل", file: "AccountView.swift", line: 262)
        door5Shot(app, "حسابي")
        door5Finish("حسابي")
    }
}
