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
            return XCTFail("صف «غاز الأنبوبة» مش في النثريات")
        }
        guard door5Shown(app, .button, "الأنبوبة خلصت — وزّع الباقي كله") else {
            return XCTFail("زرار «الأنبوبة خلصت — وزّع الباقي كله» مش ظاهر")
        }
        door5Record(app, .button, "الأنبوبة خلصت — وزّع الباقي كله", file: "GasView.swift", line: 139)
        app.buttons.matching(identifier: "الأنبوبة خلصت — وزّع الباقي كله").firstMatch.tap()
        guard door5Shown(app, .contains, "تقفل الأنبوبة وتوزّع الباقي") else {
            return XCTFail("حوار «تقفل الأنبوبة وتوزّع الباقي؟» مافتحش")
        }

        door5Record(app, .contains, "تقفل الأنبوبة وتوزّع الباقي؟", file: "GasView.swift", line: 276)
        door5Record(app, .button, "وزّع", file: "GasView.swift", line: 277)
        // «إلغاء» جوّه `confirmationDialog` (sheet مش alert) — البحث بـ`.any` زي بند ١٢٤.
        door5Record(app, .any, "إلغاء", file: "GasView.swift", line: 278)
        door5Shot(app, "إقفال الأنبوبة")
        door5Finish("إقفال الأنبوبة")

        let cancelAny = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "إلغاء")).firstMatch
        if cancelAny.exists { cancelAny.tap() }
    }
}
