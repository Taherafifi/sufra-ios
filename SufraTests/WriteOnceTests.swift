import XCTest
@testable import Sufra

/// باب ٢ — البند ٣: دوسة الحفظ خمس مرات = كتابة واحدة.
///
/// البوّابة اللي `push` بياخدها قبل أي نداء: أول دوسة بتاخدها، والأربعة بعدها بترجع من غير شغل
/// وبجملة تقول إن الحفظ شغال. التحرير في `defer` معناه إن أي رجوع من نص الكتابة بيفضّيها، وإلا
/// الشاشة كانت هتقفل الحفظ على صاحبها.
final class WriteOnceTests: XCTestCase {

    func testFiveTapsAreOneWrite() {
        var gate = WriteOnce()
        var taken = 0
        for _ in 1...5 {
            if gate.take() { taken += 1 }
        }
        XCTAssertEqual(taken, 1, "خمس دوسات = كتابة واحدة")
        XCTAssertTrue(gate.busy)
    }

    func testReleasingLetsTheNextWriteThrough() {
        var gate = WriteOnce()
        XCTAssertTrue(gate.take())
        XCTAssertFalse(gate.take(), "الدوسة التانية ما بتكتبش")
        gate.release()
        XCTAssertTrue(gate.take(), "بعد ما الحفظ يخلص، الدوسة اللي بعده بتشتغل عادي")
    }

    /// التوصيل مش البوّابة لوحدها: النداء بيمرّ من `AppModel.push` نفسه — الباب اللي كل كتابة
    /// بتعدّي عليه (`writeDoc` وغيره بينادوه) — والبوّابة مقفولة يعني المستند ما اتلمسش والجملة
    /// وصلت للشاشة. (ملاحظة المراجعة ٣: التست القديم كان بيقيس `WriteOnce` لوحدها.)
    ///
    /// ليه مش خمس دوسات متزامنة: كتابة الديمو مابتنامش على شبكة، فالتسكات بتخلص ورا بعضها — التست
    /// كان هيثبت إن الشغل متسلسل مش إن البوّابة شغالة. القفل بيتقاس عند الباب: كتابة شغالة = اللي
    /// بعدها مرفوض من غير ما تلمس المستند.
    @MainActor
    func testTheGateIsWiredIntoTheDoorEveryWriteUses() async {
        let model = AppModel()
        model.enterDemo(role: "owner")
        let versionBefore = model.version
        var payload = model.rawDoc
        payload["probe"] = true

        XCTAssertTrue(model.writing.take(), "حجز البوّابة كأن كتابة شغالة")
        let refused = await model.push(payload, expectedVersion: model.version)
        XCTAssertNil(refused, "النداء اللي بعدها بيرجع من غير شغل")
        XCTAssertEqual(model.error, WriteOnce.busyNote, "والجملة بتوصل للشاشة مش بتتبلع")
        XCTAssertEqual(model.version, versionBefore, "ولا كتابة حصلت")
        XCTAssertNil(model.rawDoc["probe"], "المستند ما اتلمسش")

        model.writing.release()
        let written = await model.push(payload, expectedVersion: model.version)
        XCTAssertNotNil(written, "بعد التحرير الكتابة بتعدّي")
        XCTAssertEqual(model.version, versionBefore + 1, "كتابة واحدة، نسخة واحدة")
        XCTAssertEqual(model.rawDoc["probe"] as? Bool, true)
    }

    func testTheNoteSaysWhatIsHappening() {
        XCTAssertFalse(WriteOnce.busyNote.isEmpty)
        XCTAssertTrue(WriteOnce.busyNote.contains("الحفظ"))
    }
}
