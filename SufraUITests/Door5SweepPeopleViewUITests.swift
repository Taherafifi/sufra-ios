import XCTest

/// باب ٥ — مسح شاشة «حساب الأشخاص» (PeopleView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PeopleView.swift:<سطر> PASS|FAIL.
final class Door5SweepPeopleViewUITests: XCTestCase {

    func testThePeopleViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "حساب الأشخاص", id: "more.people") else {
            return XCTFail("«حساب الأشخاص» مش في المزيد")
        }
        _ = app.navigationBars["حساب الأشخاص"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الأشخاص", file: "PeopleView.swift", line: 40)
        door5Skip(file: "PeopleView.swift", line: 55, "بيانات الديمو مافيهاش أشخاص، فخيارات التسوية (عهدة/بضاعة/عجز كاش والمبلغ) مش بتظهر")
        door5Skip(file: "PeopleView.swift", line: 56, "بيانات الديمو مافيهاش أشخاص، فخيارات التسوية (عهدة/بضاعة/عجز كاش والمبلغ) مش بتظهر")
        door5Skip(file: "PeopleView.swift", line: 57, "بيانات الديمو مافيهاش أشخاص، فخيارات التسوية (عهدة/بضاعة/عجز كاش والمبلغ) مش بتظهر")
        door5Skip(file: "PeopleView.swift", line: 61, "بيانات الديمو مافيهاش أشخاص، فخيارات التسوية (عهدة/بضاعة/عجز كاش والمبلغ) مش بتظهر")
        door5Record(app, .button, "سدّد", file: "PeopleView.swift", line: 64)
        door5Record(app, .button, "سدّد", file: "PeopleView.swift", line: 80)
        door5Record(app, .text, "معاه = العهدة اللي استلمها − اللي رجّعه، والعجز الكاش داخل فيها لأنه مسجّل باسمه. بضاعة = نقص الجرد المسجل باسمه. حسابه = أكله ونثرياته ومرحّله − اللي دفعه.", file: "PeopleView.swift", line: 92)
        door5Record(app, .text, "حساب الأشخاص", file: "PeopleView.swift", line: 98)
        door5Shot(app, "حساب الأشخاص")
        door5Finish("حساب الأشخاص")
    }
}
