import XCTest
@testable import Sufra

/// حارس الاسترجاع (بريف #kd8vo6، ١٩ حالة كسر).
///
/// كل تست هنا بيشتغل على مستند في الذاكرة: مفيش شبكة ومفيش موديل، فالحارس كله بينحكم عليه قبل
/// أي كتابة.
final class RestoreGuardTests: XCTestCase {

    /// مستند كتيبة سليم: شهر ٣، ضابط واحد، ومصفوفات موجودة (ولو فاضية).
    private func document(per: Int = 3, officers: String = #"[{"id":"o1","name":"أحمد"}]"#,
                          extra: String = "") -> String {
        let tail = extra.isEmpty ? "" : ",\(extra)"
        return #"{"per":\#(per),"officers":\#(officers),"meals":[],"pays":[],"sp":[]\#(tail)}"#
    }

    private func current(per: Int = 3) throws -> [String: Any] {
        let data = Data(document(per: per).utf8)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func refusal(_ verdict: RestoreGuard.Verdict) -> String? {
        if case let .refused(why) = verdict { return why }
        return nil
    }

    private func accepted(_ verdict: RestoreGuard.Verdict) -> (doc: [String: Any], warn: String?)? {
        if case let .accepted(doc, warn) = verdict { return (doc, warn) }
        return nil
    }

    // MARK: - ١) رفض اللي مش مستند

    /// الحالة الأولى في البريف: `{}` كان بيدخل ويمسح الكتيبة.
    func testAnEmptyDictionaryIsRefusedByName() throws {
        let verdict = RestoreGuard.check(pasted: "{}", current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة فاضية — مش فيها ولا مفتاح. القاموس الفاضي ده مش كتيبة، "
                         + "ومفيش حاجة اتغيّرت.")
        XCTAssertNil(accepted(verdict))
    }

    func testAnArrayIsNotADocument() throws {
        let verdict = RestoreGuard.check(pasted: "[]", current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة لازم تكون مستند كتيبة: قاموس مفاتيح وقيم. "
                         + "اللي اتلزق مش كده، ومفيش حاجة اتغيّرت.")
    }

    func testPlainTextAndNumbersAreNotDocuments() throws {
        for text in [#""hello""#, "123", "true", "null"] {
            let verdict = RestoreGuard.check(pasted: text, current: try current(), battalionID: "b-1234567")
            XCTAssertNotNil(refusal(verdict), "«\(text)» كان لازم يترفض")
        }
    }

    func testEmptyTextSaysThereIsNothingInTheBox() {
        XCTAssertEqual(refusal(RestoreGuard.check(pasted: "   ", current: [:], battalionID: "b-1234567")),
                       "مفيش نص في الخانة. الزق النسخة الأول.")
    }

    func testAMissingBasicFieldIsNamed() throws {
        let verdict = RestoreGuard.check(pasted: #"{"per":3,"meals":[],"pays":[],"sp":[]}"#,
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة ناقصة: مفيش فيها «قايمة الضباط». مش مستند كتيبة، "
                         + "ومفيش حاجة اتغيّرت.")
    }

    func testAPeriodThatIsNotAFigureIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: #"{"per":"مش رقم","officers":[],"meals":[],"pays":[],"sp":[]}"#,
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة ناقصة: مفيش فيها «رقم الشهر». مش مستند كتيبة، "
                         + "ومفيش حاجة اتغيّرت.")
    }

    /// المصفوفة الفاضية مقبولة: **غياب المفتاح** هو الرفض، مش فراغه.
    func testAnEmptyArrayIsAccepted() throws {
        let verdict = RestoreGuard.check(pasted: document(officers: "[]"),
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertNotNil(accepted(verdict), "مصفوفة فاضية = كتيبة فاضية، مش نسخة ناقصة")
    }

    func testADocumentFromANewerBuildIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: document(extra: #""schema":2"#),
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة دي مكتوبة بنسخة أحدث من التطبيق اللي معاك، فمش هرجّعها. "
                         + "حدّث التطبيق الأول.")
    }

    // MARK: - ٢ب) ختم الكتيبة

    func testAStampFromAnotherBattalionIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: document(extra: #""bid":"b-9999999""#),
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة دي من كتيبة تانية — الختم اللي فيها مش ختم الكتيبة دي. "
                         + "مفيش حاجة اتغيّرت.")
    }

    func testAMatchingStampPassesWithNoWarning() throws {
        let result = accepted(RestoreGuard.check(pasted: document(extra: #""bid":"b-1234567""#),
                                                 current: try current(), battalionID: "b-1234567"))
        XCTAssertNotNil(result)
        XCTAssertNil(result?.warn, "نسخة مختمة بختم مطابق مالهاش تحذير")
    }

    func testAShortStampIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: document(extra: #""bid":"b-123""#),
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "ختم الكتيبة في النسخة مقطوع أو ناقص، فمش هعتمد عليه. "
                         + "مفيش حاجة اتغيّرت.")
    }

    func testAStampThatIsNotTextIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: document(extra: #""bid":12345"#),
                                         current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "ختم الكتيبة في النسخة مش مقروء، فمش هعرف إنها من الكتيبة دي. "
                         + "مفيش حاجة اتغيّرت.")
    }

    /// نسخة من قبل الختم: بتعدي بشرط إن فيه اسم ضابط مشترك، ومعاها تحذير بالحرف.
    func testAnUnstampedCopyPassesWithTheWarningWhenANameMatches() throws {
        let result = accepted(RestoreGuard.check(pasted: document(), current: try current(),
                                                 battalionID: "b-1234567"))
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.warn, RestoreGuard.unstampedWarning)
    }

    func testAnUnstampedCopyWithNoSharedNameIsRefused() throws {
        let pasted = document(officers: #"[{"id":"o9","name":"محمود"}]"#)
        let verdict = RestoreGuard.check(pasted: pasted, current: try current(), battalionID: "b-1234567")
        XCTAssertEqual(refusal(verdict), "النسخة دي مش من الكتيبة دي: أسماء الضباط فيها ملهاش علاقة باللي "
                         + "في الدفتر (النسخة فيها «محمود»، والدفتر فيه «أحمد»). مفيش حاجة اتغيّرت.")
    }

    // MARK: - ٢) الفترة

    func testACopyFromBeforeTheLastClosedMonthIsRefused() throws {
        let closed = RestoreGuard.ClosedMonthRef(per: 4, label: "شهر ٤")
        let verdict = RestoreGuard.check(pasted: document(per: 3), current: try current(per: 5),
                                         battalionID: "b-1234567", lastClosed: closed)
        XCTAssertEqual(refusal(verdict), "النسخة دي من قبل قفل شهر شهر ٤. لو رجّعتها، الشهر المقفول "
                         + "هيرجع مفتوح من غير ما حد يطلبه. افتح الشهر من شاشة القفل لو ده اللي "
                         + "عايزه، وبعدها استرجع.")
    }

    func testACopyFromAMonthAfterTheDocumentIsRefused() throws {
        let verdict = RestoreGuard.check(pasted: document(per: 5), current: try current(per: 3),
                                         battalionID: "b-1234567", lastClosed: nil)
        XCTAssertTrue(refusal(verdict)?.contains("بعد الشهر اللي في الدفتر") == true,
                      "نسخة من شهر جاي لازم تترفض: \(refusal(verdict) ?? "-")")
    }

    func testTheSameMonthPasses() throws {
        let verdict = RestoreGuard.check(pasted: document(per: 3), current: try current(per: 3),
                                         battalionID: "b-1234567",
                                         lastClosed: RestoreGuard.ClosedMonthRef(per: 2, label: "شهر ٢"))
        XCTAssertNotNil(accepted(verdict))
    }

    /// آخر شهر مقفول بيتقرا من `closeUndo` ومن الأرشيف، والأكبر فيهم.
    func testTheLastClosedMonthIsTheNewerOfTheRecordAndTheArchive() throws {
        let raw: [String: Any] = [
            "closeUndo": ["per": 3, "label": "شهر ٣", "st": "{}", "at": 1.0],
            "months": [["per": 5, "approved": true]],
        ]
        let closed = RestoreGuard.lastClosed(raw)
        XCTAssertEqual(closed?.per, 5)
        XCTAssertEqual(closed?.label, "شهر 5")
    }

    // MARK: - ٤) سطر التأكيد

    func testTheLossLineNamesWhatGoesAndCountsIt() throws {
        let line = RestoreGuard.lossLine(
            pasted: document(),
            current: [
                "per": 3, "officers": [["id": "o1", "name": "أحمد"], ["id": "o2", "name": "سيد"]],
                "meals": [["id": "m1"], ["id": "m2"], ["id": "m3"]],
                "pays": [["id": "p1"]], "sp": [], "months": [["per": 2]],
            ])
        XCTAssertEqual(line, "الاسترجاع هيشيل من الدفتر: تحصيل، 3 وجبة، شهر في الأرشيف، ضابط.")
    }

    /// البريف بيحط مع الجملة وقت آخر تعديل في النسخة، ولو مفيش وقت مقروء الجزء بيتشال.
    func testTheLossLineCarriesTheCopysLastEditWhenItHasOne() {
        let millis = 1_766_000_000_000.0            // لحظة ثابتة، مش «دلوقتي»
        // النسخة فيها وجبة واحدة مؤرخة، والدفتر فيه وجبتين: اللي هيتشال وجبة واحدة
        let copy = #"{"per":3,"officers":[],"meals":[{"id":"m1","at":\#(millis)}],"pays":[],"sp":[]}"#
        let line = RestoreGuard.lossLine(
            pasted: copy,
            current: ["per": 3, "officers": [], "meals": [["id": "m1"], ["id": "m2"]],
                      "pays": [], "sp": []])
        // نفس التنسيق اللي الحارس بيطبعه: البوابة بتبني تستات Foundation بس، فمفيش
        // `StatementDocument` هنا (بيستورد UIKit)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_EG@numbers=latn")
        formatter.dateFormat = "dd/MM/yyyy hh:mm a"
        let stamp = formatter.string(from: Date(timeIntervalSince1970: millis / 1000))
        XCTAssertEqual(line, "الاسترجاع هيشيل من الدفتر: وجبة. النسخة اللي هترجع آخر تعديل فيها يوم "
                       + stamp + ".")
    }

    func testTheLossLineSaysWhenNothingGoes() throws {
        let line = RestoreGuard.lossLine(pasted: document(), current: try current())
        XCTAssertEqual(line, "مفيش فرق في الأعداد بين النسخة والدفتر — الاسترجاع هيستبدل القيم بس.")
    }

    // MARK: - الختم في مسار الكتابة

    /// `stamped` بتحط الختم مرة واحدة: مستند مختم ما بيتغيّرش ختمه، والاسترجاع بيباصي كتيبة فاضية.
    func testStampedAddsTheStampOnceAndNeverOverwritesIt() {
        let fresh = DocSchema.stamped(["per": 3], battalionID: "b-1234567")
        XCTAssertEqual(fresh["bid"] as? String, "b-1234567")
        XCTAssertEqual(fresh["schema"] as? Int, DocSchema.current)

        let kept = DocSchema.stamped(["per": 3, "bid": "b-old-111"], battalionID: "b-1234567")
        XCTAssertEqual(kept["bid"] as? String, "b-old-111")

        let restore = DocSchema.stamped(["per": 3], battalionID: "")
        XCTAssertNil(restore["bid"], "الاسترجاع مايختمش النسخة الملزوقة بختم الكتيبة الحالية")
        XCTAssertEqual(restore["schema"] as? Int, DocSchema.current, "رقم النسخة بيتحط في كل كتابة")
    }
}
