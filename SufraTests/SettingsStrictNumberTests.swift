import XCTest
@testable import Sufra

/// خطر ٣ من #i3ha1g: «1,5» كانت بتتحفظ 15، وشاشة الإعدادات كانت بتقول «اتحفظ» قبل ما تتأكد
/// إن الكتابة رجعت بنجاح.
final class SettingsStrictNumberTests: XCTestCase {

    private func edit(typed: String) -> SettingsEdit {
        SettingsEdit(fields: [
            SettingsEdit.Field(key: "fee", label: "أساسي الميس الافتراضي", numeric: true,
                               loaded: "100", typed: typed)
        ], current: ["fee": "100"])
    }

    /// «1,5» مش رقم: الفاصلة هنا مش علامة آلاف (مابعدهاش تلات أرقام)، فالقارئ بيرفضها بدل ما
    /// يقراها 15. الفاصلة علامة آلاف بس لما بعدها تلات أرقام وآخر النص أو فاصل.
    func testACommaWithOneDigitIsNotAFigure() {
        XCTAssertNil(NumberField.number("1,5"), "«1,5» كانت بتتقرا 15 — ده رقم ماتكتبش")
        XCTAssertEqual(NumberField.number("1,500"), 1500, "التلات أرقام علامة آلاف، ودي بتتقرا")
        XCTAssertFalse(SettingsEdit.isNumber("1,5"))
        XCTAssertTrue(SettingsEdit.isNumber("1,500"))
        XCTAssertTrue(SettingsEdit.isNumber("1.5"))
        let e = edit(typed: "1,5")
        XCTAssertEqual(e.invalid.map { $0.key }, ["fee"], "الخانة دي مش رقم، فالحفظ يرفضها")
        XCTAssertTrue(e.writable.isEmpty, "مفيش كتابة لخانة مش رقم")
    }

    /// الشاشة مابتقولش «اتحفظ» غير لما الكتابة ترجع بنجاح.
    func testAFailedWriteNeverSaysSaved() {
        XCTAssertNotEqual(SettingsEdit.saveLine(ok: false), "اتحفظ.",
                          "الكتابة اللي فشلت مابتدّعيش إن المستند اتغيّر")
        XCTAssertTrue(SettingsEdit.saveLine(ok: false).contains("متحفظش"))
        XCTAssertEqual(SettingsEdit.saveLine(ok: true), "اتحفظ.")
    }

    /// Strictness must not swallow a negative: the meal screen names a negative line in its own
    /// sentence, so the sign is readable — but «-1,5» is still not a figure.
    func testTheSignedReaderKeepsNegativesAndStillRefusesTheStrayComma() {
        XCTAssertEqual(NumberField.signed("-32"), -32)
        XCTAssertEqual(NumberField.signed("32"), 32)
        XCTAssertNil(NumberField.signed("-1,5"))
        XCTAssertNil(NumberField.number("-32"), "القارئ العام لسه بيرفض الإشارة")
    }
}
