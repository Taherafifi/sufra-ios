import XCTest
@testable import Sufra

/// باب ٥ — أرقام شاشة «الصرف» (IssuesView) من المحرّك نفسه:
/// الرصيد = المصروف − المستخدم في الوجبات − الهالك · الفعلي = الرصيد + الجرد · والمستخدم
/// بيتجمع من `usedI` (اللي جاي من شهر مقفول) + الوجبات اللي مصدرها «صرف».
final class Door5UnitIssuesTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// فييكستشر واحد بيغطي الحالات: بند له وجبة وهالك وجرد، وبند مستهلك أكتر من مصروفه،
    /// وبند لشهر تاني (مابيتحسبش في عدّ الشهر الحالي).
    private let fixture = """
    {"per":3,
     "iss":[
       {"id":"i1","k":"f","item":"أرز","unit":"كيلو","qty":10,"d":"2026-12-02","p":3},
       {"id":"i2","k":"f","item":"أرز","unit":"كيلو","qty":5,"d":"2026-12-05","p":3},
       {"id":"i3","k":"f","item":"سكر","unit":"كيلو","qty":2,"d":"2026-12-05","p":3},
       {"id":"i4","k":"f","item":"ملح","unit":"كيلو","qty":1,"d":"2026-12-06","p":3},
       {"id":"i5","k":"f","item":"شاي","unit":"كيلو","qty":7,"d":"2026-11-20","p":2}],
     "meals":[{"id":"m1","date":"2026-12-10","name":"غدا","total":0,"eaters":["o1"],"p":3,
               "ings":[{"n":"أرز","s":"i","use":4,"p":0,"b":""}]}],
     "usedI":{"أرز":2,"ملح":2},
     "waste":[{"item":"أرز","qty":1.5,"src":"i","v":0,"mode":"","p":3}],
     "adjI":{"أرز":3}}
    """

    private func row(_ d: BattalionData, _ item: String) -> IssueEngine.Row {
        guard let r = IssueEngine.rows(d).first(where: { $0.item == item }) else {
            XCTFail("الصنف «\(item)» مش في صفوف الصرف")
            return IssueEngine.Row(id: item, item: item, unit: "", issued: 0, usedInMeals: 0,
                                   spoiled: 0, overUsed: 0, balance: 0, counted: 0)
        }
        return r
    }

    /// بيسجّل البند: بيطبع سطر المعرّف + سطر ITEMS44-DOOR5، ويفشل بنفس السطر لو الرقم اختلف.
    private func record(_ line: Int, _ label: String, got: String, want: String) {
        let ok = got == want
        Door5ItemPrinter.line(file: "IssuesView.swift", line: line, text: label, ok: ok)
        print("ITEMS44-DOOR5 IssuesView.swift:\(line) \(ok ? "PASS" : "FAIL") \(label)")
        XCTAssertTrue(ok, "IssuesView.swift:\(line) «\(label)» — طلع \(got) والمطلوب \(want)")
    }

    /// #486 — «اتصرف» = مجموع كل صرف الصنف (١٠ + ٥).
    func testDoor5_IssuesView_247_issued() throws {
        let d = try doc(fixture)
        record(247, "اتصرف", got: NumberText.quantity(row(d, "أرز").issued), want: "15")
    }

    /// #487 — «استُخدم» = usedI (٢ من شهر مقفول) + ٤ من وجبة الشهر = ٦.
    func testDoor5_IssuesView_248_usedInMeals() throws {
        let d = try doc(fixture)
        record(248, "استُخدم", got: NumberText.quantity(row(d, "أرز").usedInMeals), want: "6")
    }

    /// #488 — «هلك» = هالك مصدره صرف لنفس الصنف (١٫٥).
    func testDoor5_IssuesView_249_spoiled() throws {
        let d = try doc(fixture)
        record(249, "هلك", got: NumberText.quantity(row(d, "أرز").spoiled), want: "1.5")
    }

    /// #489 — «جرد» = عدّ مخزن الصرف `adjI` (٣).
    func testDoor5_IssuesView_250_counted() throws {
        let d = try doc(fixture)
        record(250, "جرد", got: NumberText.quantity(row(d, "أرز").counted), want: "3")
    }

    /// #490 — «الفعلي» = الرصيد (١٥−٦−١٫٥ = ٧٫٥) + الجرد (٣) = ١٠٫٥.
    func testDoor5_IssuesView_251_actual() throws {
        let d = try doc(fixture)
        record(251, "الفعلي", got: NumberText.quantity(row(d, "أرز").actual), want: "10.5")
    }

    /// #491 — «عيب في البيانات»: بند مستهلك (٢) أكتر من مصروفه (١)، فالفارق ١ والرصيد ماينزلش تحت الصفر.
    func testDoor5_IssuesView_258_overUsed() throws {
        let d = try doc(fixture)
        let r = row(d, "ملح")
        let ok = r.overUsed == 1 && r.balance == 0
        Door5ItemPrinter.line(file: "IssuesView.swift", line: 258, text: "عيب في البيانات", ok: ok)
        print("ITEMS44-DOOR5 IssuesView.swift:258 \(ok ? "PASS" : "FAIL") عيب في البيانات")
        XCTAssertTrue(ok, "IssuesView.swift:258 — overUsed طلع \(r.overUsed) والرصيد \(r.balance)")
    }

    /// #493 — سطر سجل الصرف: الكمية والوحدة زي ما المستند حاططهم (٢ كيلو).
    func testDoor5_IssuesView_293_logLine() throws {
        let d = try doc(fixture)
        guard let i3 = d.issues.first(where: { $0.id == "i3" }) else { return XCTFail("الصف i3 مش موجود") }
        record(293, "الكمية والوحدة", got: "\(NumberText.quantity(i3.qty)) \(i3.unit)", want: "2 كيلو")
    }

    /// #889 — «سجل الصرف (٤)»: عدّ صرف الشهر الحالي بس، والشهر اللي فات مابيتحسبش.
    func testDoor5_IssuesView_271_logCount() throws {
        let d = try doc(fixture)
        let count = d.issues.filter { $0.per == d.per }.count
        record(271, "سجل الصرف", got: "\(count)", want: "4")
    }
}
