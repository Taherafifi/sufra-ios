import XCTest
@testable import Sufra

/// فجوة الخروج الأولى: ضابط `fee = 0` و`standing = 0` كان بيخرج من غير أي تصفية — الموانع
/// بترجع فاضية والحذف بيعدي، فالمستند ماكانش فيه أثر إن حسابه اتسوّى أصلًا.
///
/// القاعدة اللي بيقيسها الملف ده: **التصفية شرط، مش نتيجة حساب الفلوس**. حتى لو كل الأرقام صفر،
/// لازم يكون فيه سطر تصفية مدفوع قبل الفصل.
final class OfficerExitTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// ضابط كل أرقامه صفر، ومفيش عليه أي تصفية.
    private let zeroOfficer = """
    {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}]}
    """

    /// نفسه، ومعاه تصفية صفر **مدفوعة** — يعني الحساب اتسوّى واتقفل ولو ماكانش فيه فلوس.
    private let zeroOfficerSettled = """
    {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}],
     "settle":[{"id":"s1","o":"o1","n":"سالم","net":0,"feePaid":0,"paid":true,
                 "d":"2026-12-15","why":"تصفية خروج"}]}
    """

    /// عليه فلوس: دفع ٣٠٠ أساسي ومافيش تصفية.
    private let officerWithMoney = """
    {"per":3,"fee":100,"cash0":0,
     "officers":[{"id":"o1","name":"محمود","req":100,"dep":300}],
     "deps":[{"o":"o1","a":300,"cash":true,"folded":false,"d":"2026-12-02"}]}
    """

    /// (أ) صفر من غير تصفية = مرفوض.
    func testAZeroOfficerWithoutASettleCannotLeave() throws {
        let problems = OfficerEngine.deleteProblems(try doc(zeroOfficer), officerID: "o1")
        XCTAssertFalse(problems.isEmpty, "ضابط بأرقام صفر خرج من غير تصفية")
        let sentence = problems.joined(separator: "\n")
        XCTAssertTrue(sentence.contains("تصفية"), "الرفض لازم يقول إن التصفية ناقصة: \(sentence)")
        XCTAssertFalse(sentence.contains("0 جنيه"), "مفيش أرقام تتقال وهي صفر: \(sentence)")
    }

    /// (ب) نفس الضابط بعد تصفية صفر مدفوعة = مسموح.
    func testAZeroOfficerCanLeaveAfterAZeroSettleIsPaid() throws {
        let d = try doc(zeroOfficerSettled)
        XCTAssertTrue(OfficerEngine.deleteProblems(d, officerID: "o1").isEmpty,
                      "تصفية صفر مدفوعة ماخلّتش الضابط يخرج")
        XCTAssertNil(SettleEngine.leavingProblem(d, officerID: "o1"))
    }

    /// (ج) عليه رصيد = مرفوض زي ما هو، والرسالة بتسمّي الفلوس.
    func testAnOfficerWithMoneyIsStillRefused() throws {
        let problems = OfficerEngine.deleteProblems(try doc(officerWithMoney), officerID: "o1")
        XCTAssertFalse(problems.isEmpty)
        let sentence = problems.joined(separator: "\n")
        XCTAssertTrue(sentence.contains("300"), "الرسالة لازم تسمّي المبلغ: \(sentence)")
        XCTAssertTrue(sentence.contains("التصفية"), sentence)
    }

    /// صفر + عهدة في إيده = مرفوض، والرسالة بتسمّي العهدة.
    func testAZeroOfficerWithACustodyCannotLeave() throws {
        let json = """
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}],
         "cl":[{"id":"c1","k":"adv","who":"سالم","to":"","a":200,"d":"2026-12-05","p":3,
                "by":"","note":"","sg":"","oid":"o1"}]}
        """
        let problems = OfficerEngine.deleteProblems(try doc(json), officerID: "o1")
        XCTAssertFalse(problems.isEmpty, "عهدة في إيده وخرج")
        XCTAssertTrue(problems.joined(separator: "\n").contains("عهدة"),
                      problems.joined(separator: "\n"))
    }

    /// صفر + عجز استلام لسه ما اتدفعش = مرفوض، والرسالة بتسمّي العجز.
    func testAZeroOfficerWithAShortageCannotLeave() throws {
        let json = """
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}],
         "short":[{"from":"سالم","oid":"o1","total":150,"pays":[],"got":[]}]}
        """
        let problems = OfficerEngine.deleteProblems(try doc(json), officerID: "o1")
        XCTAssertFalse(problems.isEmpty, "عجز استلام وخرج")
        XCTAssertTrue(problems.joined(separator: "\n").contains("عجز"),
                      problems.joined(separator: "\n"))
    }

    /// العهدة رجعت والتصفية اتدفعت → مسموح.
    func testAReturnedCustodyWithAPaidSettleAllowsLeaving() throws {
        let json = """
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}],
         "cl":[{"id":"c1","k":"adv","who":"سالم","to":"","a":200,"d":"2026-12-05","p":3,
                "by":"","note":"","sg":"","oid":"o1"},
               {"id":"c2","k":"ret","who":"سالم","to":"","a":200,"d":"2026-12-10","p":3,
                "by":"","note":"","sg":"","oid":"o1"}],
         "settle":[{"id":"s1","o":"o1","n":"سالم","net":0,"feePaid":0,"paid":true,
                    "d":"2026-12-15","why":"تصفية خروج"}]}
        """
        XCTAssertTrue(OfficerEngine.deleteProblems(try doc(json), officerID: "o1").isEmpty)
    }

    /// تصفية **مسجّلة ولسه ما اتدفعتش** (ولو بصفر) مش كفاية — الحكم القديم زي ما هو.
    func testAnUnpaidZeroSettleIsStillRefused() throws {
        let json = """
        {"per":3,"fee":100,"cash0":0,"officers":[{"id":"o1","name":"سالم","req":0,"dep":0}],
         "settle":[{"id":"s1","o":"o1","n":"سالم","net":0,"feePaid":0,"paid":false,
                     "d":"2026-12-15","why":"تصفية خروج"}]}
        """
        let problems = OfficerEngine.deleteProblems(try doc(json), officerID: "o1")
        XCTAssertFalse(problems.isEmpty, "تصفية لسه ما اتدفعتش عدّت")
        XCTAssertTrue(problems.joined(separator: "\n").contains("ما اتدفعتش"),
                      problems.joined(separator: "\n"))
    }
}
