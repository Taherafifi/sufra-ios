import XCTest

/// باب ٥ — مسح شاشة «الصرف» (IssuesView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM IssuesView.swift:<سطر> PASS|FAIL.
final class Door5SweepIssuesViewUITests: XCTestCase {

    func testTheIssuesViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الصرف", id: "more.issues") else {
            return XCTFail("«الصرف» مش في المزيد")
        }
        _ = app.navigationBars["الصرف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الصرف مبيتحسبش عليه فلوس ومبيدخلش في تكلفة الوجبة. الرصيد = اللي اتصرف − اللي استُخدم في وجبات مصدرها صرف.", file: "IssuesView.swift", line: 56)
        door5Record(app, .text, "الصرف", file: "IssuesView.swift", line: 71)
        door5Record(app, .text, "تسجيل صرف", file: "IssuesView.swift", line: 76)
        door5Record(app, .text, "التاريخ", file: "IssuesView.swift", line: 97)
        door5Skip(file: "IssuesView.swift", line: 126, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "مثال: أرز", file: "IssuesView.swift", line: 130)
        door5Record(app, .textfield, "اختياري", file: "IssuesView.swift", line: 200)
        door5Skip(file: "IssuesView.swift", line: 206, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "IssuesView.swift", line: 206, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "IssuesView.swift", line: 217, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "رصيد الصرف الحالي", file: "IssuesView.swift", line: 231)
        door5Record(app, .text, "لسه مفيش صرف.", file: "IssuesView.swift", line: 233)
        door5Skip(file: "IssuesView.swift", line: 241, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "لسه مفيش صرف.", file: "IssuesView.swift", line: 273)
        door5Skip(file: "IssuesView.swift", line: 284, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "الصرف")
        door5Finish("الصرف")
    }
}
