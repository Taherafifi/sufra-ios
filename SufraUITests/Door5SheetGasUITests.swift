import XCTest

/// باب ٥ — سؤال إقفال الأنبوبة وتوزيع الباقي (GasView.swift:276) من شاشة الغاز في «النثريات»:
/// بيتفتح وبيتقفل بـ«إلغاء» — مفيش توزيع بيتسجل.
final class Door5SheetGasUITests: XCTestCase {

    func testTheEmptyCylinderDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "النثريات", id: "more.misc") else {
            return XCTFail("«النثريات» مش في المزيد")
        }
        _ = app.navigationBars["النثريات"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "غاز الأنبوبة") else {
            door5Skip(file: "GasView.swift", line: 276, "صف «غاز الأنبوبة» مش ظاهر في النثريات")
            return
        }
        guard door5Shown(app, .button, "الأنبوبة خلصت — وزّع الباقي كله") else {
            door5Skip(file: "GasView.swift", line: 276, "شاشة الغاز مش بيفتح فيها توزيع في حالة الديمو")
            return
        }
        app.buttons.matching(identifier: "الأنبوبة خلصت — وزّع الباقي كله").firstMatch.tap()
        guard door5Shown(app, .contains, "تقفل الأنبوبة وتوزّع الباقي") else {
            door5Skip(file: "GasView.swift", line: 276, "سؤال إقفال الأنبوبة مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .contains, "تقفل الأنبوبة وتوزّع الباقي", file: "GasView.swift", line: 276)
        door5Record(app, .button, "وزّع", file: "GasView.swift", line: 277)
        door5Record(app, .button, "إلغاء", file: "GasView.swift", line: 278)
        door5Shot(app, "إقفال الأنبوبة")
        door5Finish("إقفال الأنبوبة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
