import XCTest

/// باب ٥ — مسح شاشة «فحص الجهاز» (DeviceCheckView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM DeviceCheckView.swift:<سطر> PASS|FAIL.
final class Door5SweepDeviceCheckViewUITests: XCTestCase {

    func testTheDeviceCheckViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "فحص الجهاز", id: "more.devicecheck") else {
            return XCTFail("«فحص الجهاز» مش في المزيد")
        }
        _ = app.navigationBars["فحص الجهاز"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الفحص", file: "DeviceCheckView.swift", line: 22)
        door5Skip(file: "DeviceCheckView.swift", line: 26, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "ابدأ الفحص: بيجرّب على الجهاز ده الاتصال بالسيرفر، والجلسة، والملف اللي محمّل، وصلاحية الكتابة، والتخزين، والمشاركة، والأرقام بالعربي.", file: "DeviceCheckView.swift", line: 39)
        door5Record(app, .button, "ابدأ الفحص", file: "DeviceCheckView.swift", line: 55)
        door5Record(app, .button, "أعد الفحص", file: "DeviceCheckView.swift", line: 55)
        door5Record(app, .text, "التقرير", file: "DeviceCheckView.swift", line: 64)
        door5Record(app, .text, "شارك التقرير", file: "DeviceCheckView.swift", line: 66)
        door5Record(app, .text, "فحص الجهاز", file: "DeviceCheckView.swift", line: 73)
        door5Shot(app, "فحص الجهاز")
        door5Finish("فحص الجهاز")
    }
}
