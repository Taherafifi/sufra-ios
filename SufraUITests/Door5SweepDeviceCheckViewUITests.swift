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
        door5Record(app, .text, "التقرير", file: "DeviceCheckView.swift", line: 64)
        door5Record(app, .text, "فحص الجهاز", file: "DeviceCheckView.swift", line: 73)
        door5Shot(app, "فحص الجهاز")
        door5Finish("فحص الجهاز")
    }
}
