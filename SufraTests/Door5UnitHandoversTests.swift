import XCTest
@testable import Sufra

/// باب ٥ — أرقام شاشة «التسليم» (HandoversView) من المحرّك:
/// السطر بيقول مين سلّم لمين والتاريخ، والفرق = اللي اتسلّم − المفروض، والعجز القديم
/// بيتجمع من صفوف العهدة اللي ملاحظتها بتبدأ بـ«عجز» بس.
final class Door5UnitHandoversTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// تسليمين بتواريخ مختلفة (الأحدث الأول في العرض)، واحد فيهم فرق ٤٠، وعجز قديم مسجّل لمحمود.
    private let fixture = """
    {"per":3,
     "hand":[
       {"id":"h1","from":"محمود","to":"سيد","d":"2026-12-10","expected":100,"given":60,
        "reason":"عجز ٤٠","kind":"officer"},
       {"id":"h2","from":"كريم","to":"محمود","d":"2026-12-05","expected":50,"given":50,
        "reason":"","kind":"officer"}],
     "cust":[
       {"id":"c1","k":"short","who":"محمود","a":40,"note":"عجز كاش قديم","p":3},
       {"id":"c2","k":"hand","who":"محمود","a":100,"note":"تسليم من محمود إلى سيد — اتسلَّم 60 من 100، عجز 40","p":3}]}
    """

    private func record(_ line: Int, _ label: String, got: String, want: String) {
        let ok = got == want
        Door5ItemPrinter.line(file: "HandoversView.swift", line: line, text: label, ok: ok)
        print("ITEMS44-DOOR5 HandoversView.swift:\(line) \(ok ? "PASS" : "FAIL") \(label)")
        XCTAssertTrue(ok, "HandoversView.swift:\(line) «\(label)» — طلع \(got) والمطلوب \(want)")
    }

    private func first(_ d: BattalionData) -> HandoverEngine.Record {
        guard let r = HandoverEngine.rows(d).first else {
            XCTFail("مفيش تسليمات في الفييكستشر")
            return HandoverEngine.Record(id: "", from: "", to: "", date: "", note: "",
                                         expected: 0, given: 0, reason: "", kind: "")
        }
        return r
    }

    /// #462 — سطر «مين ← مين» في السجل: الأحدث الأول، فالأول محمود ← سيد.
    func testDoor5_HandoversView_154_fromTo() throws {
        let d = try doc(fixture)
        let r = first(d)
        record(154, "من ← إلى", got: "\(r.from) ← \(r.to)", want: "محمود ← سيد")
    }

    /// #463 — «فرق» = اللي اتسلّم (٦٠) − المفروض (١٠٠) = −٤٠.
    func testDoor5_HandoversView_160_diff() throws {
        let d = try doc(fixture)
        let r = first(d)
        record(160, "فرق", got: Theme.number(r.diff), want: "-40")
    }

    /// #467 — «عجز كاش قديم» = صفوف العهدة اللي ملاحظتها بتبدأ بـ«عجز» بس (٤٠)، مش صف التسليم نفسه.
    func testDoor5_HandoversView_308_oldShortage() throws {
        let d = try doc(fixture)
        record(308, "عجز كاش قديم", got: Theme.number(HandoverEngine.oldShortage(d, "محمود")), want: "40")
    }

    /// #469 — نفس سطر «مين ← مين» في قسم تاني من الشاشة، نفس القيمة من نفس المحرّك.
    func testDoor5_HandoversView_344_fromToSection2() throws {
        let d = try doc(fixture)
        let r = first(d)
        record(344, "من ← إلى (قسم تاني)", got: "\(r.from) ← \(r.to)", want: "محمود ← سيد")
    }

    /// #470 — «فرق» في القسم التاني: نفس الحساب، والصف التاني فرقه صفر.
    func testDoor5_HandoversView_349_diffSection2() throws {
        let d = try doc(fixture)
        let rows = HandoverEngine.rows(d)
        guard rows.count == 2 else { return XCTFail("المتوقع تسليمين، طلع \(rows.count)") }
        record(349, "فرق (قسم تاني)", got: Theme.number(rows[1].diff), want: "0")
    }
}
