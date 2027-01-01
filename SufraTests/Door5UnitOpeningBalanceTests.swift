import XCTest
@testable import Sufra

/// باب ٥ — أرقام شاشة «رصيد البداية» (OpeningBalanceView): عدّ بنود كل قسم من المستند،
/// وسطر البضاعة اللي بيقول الكمية والوحدة وقيمة الوحدة.
final class Door5UnitOpeningBalanceTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// بضاعتين في المخزن، وعهدتين واحدة منهم «فلوس في إيد ناس» (k=oadv)، وعجز واحد،
    /// ودين مورد واحد، وفلوس على ضابط واحد.
    private let fixture = """
    {"per":3,
     "ost":[
       {"n":"أرز","u":"كيلو","q":12.5,"uv":30,"d":"2026-11-30"},
       {"n":"سكر","u":"كيلو","q":4,"uv":22.5,"d":"2026-11-30"}],
     "cl":[
       {"id":"c1","k":"oadv","who":"محمود","a":250,"note":"فلوس كانت معاه قبل البرنامج","p":3},
       {"id":"c2","k":"hand","who":"سيد","a":100,"note":"عهدة","p":3}],
     "short":[
       {"from":"كريم","total":75,"pays":[],"got":[]}],
     "odebt":[
       {"who":"مورد الأرز","a":900,"d":"2026-11-28"}],
     "odue":[
       {"o":"محمود","a":150,"why":"سلفة قديمة","per":3}]}
    """

    private func record(_ line: Int, _ label: String, got: String, want: String) {
        let ok = got == want
        Door5ItemPrinter.line(file: "OpeningBalanceView.swift", line: line, text: label, ok: ok)
        print("ITEMS44-DOOR5 OpeningBalanceView.swift:\(line) \(ok ? "PASS" : "FAIL") \(label)")
        XCTAssertTrue(ok, "OpeningBalanceView.swift:\(line) «\(label)» — طلع \(got) والمطلوب \(want)")
    }

    /// #613 — سطر البضاعة: «12.5 كيلو × 30».
    func testDoor5_OpeningBalanceView_186_stockLine() throws {
        let d = try doc(fixture)
        guard let row = d.opening.first(where: { $0.n == "أرز" }) else { return XCTFail("البند مش موجود") }
        record(186, "الكمية والوحدة وقيمة الوحدة",
               got: "\(Theme.number(row.q)) \(row.u) × \(Theme.number(row.uv))", want: "12.5 كيلو × 30")
    }

    /// #950 — «بضاعة في المخزن (٢)».
    func testDoor5_OpeningBalanceView_179_stockCount() throws {
        let d = try doc(fixture)
        record(179, "بضاعة في المخزن", got: "\(d.opening.count)", want: "2")
    }

    /// #951 — «فلوس في إيد ناس (١)»: العهد اللي نوعها oadv بس، مش كل العهد.
    func testDoor5_OpeningBalanceView_220_inHandsCount() throws {
        let d = try doc(fixture)
        let inHands = d.custodies.filter { $0.kind == "oadv" }
        record(220, "فلوس في إيد ناس", got: "\(inHands.count)", want: "1")
    }

    /// #952 — «عجز موجود من قبل (١)».
    func testDoor5_OpeningBalanceView_234_shortagesCount() throws {
        let d = try doc(fixture)
        record(234, "عجز موجود من قبل", got: "\(d.shortages.count)", want: "1")
    }

    /// #953 — «ديون للموردين من قبل (١)».
    func testDoor5_OpeningBalanceView_246_supplierDebtsCount() throws {
        let d = try doc(fixture)
        record(246, "ديون للموردين من قبل", got: "\(d.supplierDebts.count)", want: "1")
    }

    /// #954 — «فلوس على ضباط من قبل (١)».
    func testDoor5_OpeningBalanceView_274_officerDuesCount() throws {
        let d = try doc(fixture)
        record(274, "فلوس على ضباط من قبل", got: "\(d.officerDues.count)", want: "1")
    }
}
