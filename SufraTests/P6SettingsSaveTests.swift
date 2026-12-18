import XCTest
@testable import Sufra

/// ٥٧ — الإعدادات بتكتب فوق شغل غيرها، وبلا تحقق ولا ردّ.
///
/// السيناريو (اتكتب قبل الكود): (١) سيب «أساسي الميس» فاضي أو اكتب حروف → الحفظ يرفض، ومفيش كتابة.
/// (٢) غيّر خانة واحفظ → بتتكتب لوحدها، والشاشة تقول «اتحفظ». (٣) حد تاني غيّر «الكاش الافتتاحي»
/// وأنت ماغيّرتهاش → الحفظ مايكتبهاش (مايرجّعهاش للرقم القديم). (٤) غيّرتها أنت كمان → يسأل قبل
/// ما يكتب فوقها.
final class P6SettingsSaveTests: XCTestCase {

    private func edit(loaded: [String: String], typed: [String: String],
                      current: [String: String]) -> SettingsEdit {
        let keys = ["maisName", "wa", "fee", "cash0", "backupDays"]
        let fields = keys.map { key in
            SettingsEdit.Field(key: key, label: key,
                               numeric: ["fee", "cash0", "backupDays"].contains(key),
                               loaded: loaded[key] ?? "", typed: typed[key] ?? "")
        }
        return SettingsEdit(fields: fields, current: current)
    }

    func testAnUntouchedFieldIsNeverWritten() {
        // the other manager changed cash0 after this screen opened; he touched nothing
        let e = edit(loaded: ["fee": "100", "cash0": "12000"],
                     typed: ["fee": "100", "cash0": "12000"],
                     current: ["fee": "100", "cash0": "15000"])
        XCTAssertFalse(e.hasWork)
        XCTAssertTrue(e.writable.isEmpty, "مافيش حاجة اتغيرت من ناحيته، فمافيش حاجة تتكتب")
        XCTAssertTrue(e.conflicts.isEmpty, "خانة مالمسهاش مايتبلّغش عنها تعارض")
    }

    func testOnlyTheChangedFieldIsWritten() {
        let e = edit(loaded: ["fee": "100", "cash0": "12000"],
                     typed: ["fee": "250", "cash0": "12000"],
                     current: ["fee": "100", "cash0": "15000"])
        XCTAssertEqual(e.changed.map { $0.key }, ["fee"])
        XCTAssertEqual(e.writable.map { $0.key }, ["fee"])
        XCTAssertTrue(e.conflicts.isEmpty, "cash0 اتغيرت بره، بس هو مالمسهاش فمش تعارض")
    }

    func testAFieldThatIsNotANumberIsRefused() {
        let e = edit(loaded: ["fee": "100"], typed: ["fee": "مية"], current: ["fee": "100"])
        XCTAssertEqual(e.invalid.map { $0.key }, ["fee"])
        XCTAssertTrue(e.writable.isEmpty, "رقم مش مقروء مايتكتبش بصفر")
    }

    func testAFieldChangedInBothPlacesIsAConflict() {
        let e = edit(loaded: ["cash0": "12000"], typed: ["cash0": "14000"],
                     current: ["cash0": "15000"])
        XCTAssertEqual(e.conflicts.map { $0.key }, ["cash0"])
        XCTAssertTrue(e.writable.isEmpty, "مايتكتبش غير لما يقول إنه عايز يكتب فوق اللي حد تاني كتبه")
    }

    func testNumbersAreReadTheWayTheFieldWritesThem() {
        XCTAssertTrue(SettingsEdit.isNumber("12,000"))
        XCTAssertTrue(SettingsEdit.isNumber("0"))
        XCTAssertFalse(SettingsEdit.isNumber(""))
        XCTAssertFalse(SettingsEdit.isNumber("-5"), "رقم سالب مش رقم في الخانات دي")
        XCTAssertFalse(SettingsEdit.isNumber("12a"))
    }
}
