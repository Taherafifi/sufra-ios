import XCTest
@testable import Sufra

/// نافذة الفقد الصامت (BRK-CON-12): النسخة والمستند بيتغيّروا مع بعض أو ما بيتغيّروش.
///
/// التست هنا بيحكم على الخطوة نفسها اللي `push` بتستعملها بعد الحفظ الناجح: لو حد رجّع الترتيب
/// القديم (نسخة الأول، مستند بعدين) التست الأول بيقع، لأن المستند هيفضل على المحتوى القديم.
final class SaveAdoptionTests: XCTestCase {

    func testTheVersionAndTheDocumentMoveTogether() {
        var raw: [String: Any] = ["per": 3, "meals": []]
        var version = 7
        let payload: [String: Any] = ["per": 3, "meals": [["id": "m1"]]]

        SaveAdoption.adopt(payload, version: 8, into: &raw, version: &version)

        XCTAssertEqual(version, 8)
        XCTAssertEqual((raw["meals"] as? [Any])?.count, 1,
                       "المستند لازم يبقى محتوى النسخة ٨، مش محتوى النسخة ٧")
    }

    /// المستند بعد الحفظ هو **اللي اتبعت** بالحرف: مفيش صف قديم بيفضل من المستند اللي قبله.
    func testTheAdoptedDocumentIsExactlyWhatWasSent() {
        var raw: [String: Any] = ["per": 3, "old": "لسه موجود"]
        var version = 1
        let payload: [String: Any] = ["per": 3]

        SaveAdoption.adopt(payload, version: 2, into: &raw, version: &version)

        XCTAssertNil(raw["old"], "مفيش دمج: اللي اتبعت هو اللي بيتحط")
        XCTAssertEqual(raw["per"] as? Int, 3)
        XCTAssertEqual(version, 2)
    }

    /// الشكل اللي كان بيكسر: النسخة بتتحدث لوحدها. التست بيثبّت إن ده **مش** اللي بيحصل في
    /// `adopt` — لو حد غيّر `adopt` لسطر واحد، التستات اللي فوق بتقع.
    func testTheVersionAloneIsNotTheStateAfterASave() {
        var raw: [String: Any] = ["per": 3, "meals": []]
        var version = 7
        SaveAdoption.adopt(["per": 3, "meals": [["id": "m1"]]], version: 8,
                           into: &raw, version: &version)
        let staleShape = (raw["meals"] as? [Any])?.count == 0 && version == 8
        XCTAssertFalse(staleShape, "نسخة ٨ على محتوى ٧ هي بالظبط النافذة اللي بنقفلها")
    }
}
