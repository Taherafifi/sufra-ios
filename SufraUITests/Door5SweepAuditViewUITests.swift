import XCTest

/// باب ٥ — مسح شاشة «مراجعة الأرقام» (AuditView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM AuditView.swift:<سطر> PASS|FAIL.
final class Door5SweepAuditViewUITests: XCTestCase {

    func testTheAuditViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "مراجعة الأرقام", id: "more.audit") else {
            return XCTFail("«مراجعة الأرقام» مش في المزيد")
        }
        _ = app.navigationBars["مراجعة الأرقام"].waitForExistence(timeout: 40)
        door5Record(app, .text, "آخر فحص", file: "AuditView.swift", line: 76)
        door5Record(app, .text, "الفحوص السبعة", file: "AuditView.swift", line: 103)
        door5Record(app, .text, "مراجعة الأرقام", file: "AuditView.swift", line: 122)
        door5Record(app, .text, "جمّعها بالقسم", file: "AuditView.swift", line: 294)
        door5Record(app, .text, "المراجع", file: "AuditView.swift", line: 342)
        door5Shot(app, "مراجعة الأرقام")
        door5Finish("مراجعة الأرقام")
    }
}
