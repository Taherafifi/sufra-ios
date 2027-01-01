import XCTest

/// باب ٥ — مسح شاشة «النثريات» (MiscView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MiscView.swift:<سطر> PASS|FAIL.
final class Door5SweepMiscViewUITests: XCTestCase {

    func testTheMiscViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "النثريات", id: "more.misc") else {
            return XCTFail("«النثريات» مش في المزيد")
        }
        _ = app.navigationBars["النثريات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "غاز", file: "MiscView.swift", line: 39)
        door5Record(app, .text, "غاز الأنبوبة", file: "MiscView.swift", line: 44)
        door5Skip(file: "MiscView.swift", line: 46, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "أصناف النثريات", file: "MiscView.swift", line: 55)
        door5Record(app, .text, "لسه مفيش نثريات مسجلة.", file: "MiscView.swift", line: 57)
        door5Record(app, .text, "المتبقي آخر الشهر", file: "MiscView.swift", line: 70)
        door5Record(app, .textfield, "فاضي = اتستهلك كله", file: "MiscView.swift", line: 73)
        door5Record(app, .button, "حفظ", file: "MiscView.swift", line: 85)
        door5Record(app, .text, "توزيعها على الضباط", file: "MiscView.swift", line: 96)
        door5Record(app, .text, "لسه مفيش ضباط في الكتيبة.", file: "MiscView.swift", line: 102)
        door5Record(app, .text, "نثرياته = حصته من النثريات المستهلكة بالتساوي على كل الضباط + حصته من الهالك الموزّع، بعدد الوجبات اللي أكلها. غازه رقم لوحده: اللي وجباته سحبته من الأنبوبة، بيتحسب على اللي أكل. وسعر الوجبة اللي فوق رقم تاني بيوصف الشهر، مش حصة أحد.", file: "MiscView.swift", line: 116)
        door5Record(app, .text, "النثريات", file: "MiscView.swift", line: 122)
        door5Record(app, .text, "سعر الوجبة من النثريات", file: "MiscView.swift", line: 140)
        door5Record(app, .text, "جنيه", file: "MiscView.swift", line: 148)
        door5Shot(app, "النثريات")
        door5Finish("النثريات")
    }
}
