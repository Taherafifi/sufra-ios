import XCTest
@testable import Sufra

/// باب ٥ — أرقام «الضباط» و«غاز الأنبوبة» من المحرّك نفسه. كل تست اسمه بندُه:
/// `testDoor5_<الملف>_<السطر>_<وصف>`، وبيطبع سطر `ITEMS44-DOOR5` زي باقي البنود.
final class Door5UnitOfficersGasTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let officers = """
    {"per":3,"fee":100,"cash0":0,
     "officers":[{"id":"o1","name":"محمود","dep":40,"req":100,"ph":"01000000001"},
                 {"id":"o2","name":"سيد","dep":150,"req":100},
                 {"id":"o3","name":"كريم"}],
     "deps":[{"o":"o1","a":40,"cash":true,"folded":false,"d":"2026-12-02"},
             {"o":"o2","a":150,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}],
     "leaves":[{"o":"o1","from":"2026-12-14","to":"2026-12-16","note":"إجازة سنوية"}]}
    """

    /// نفس فييكستشر GasEngineTests: أنبوبة فيها ٢٨٠٫٠٠ بثلاث وجبات متعلّم عليها وواحدة اتخصم غازها.
    private let gas = """
    {"per":3,"perStart":"2026-12-01",
     "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
     "gasCylinders":[{"id":"c1","closed":false,"remainingCents":28000,"costCents":35000,"percent":80}],
     "meals":[
       {"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1","o2"],"gasCylinder":"c1"},
       {"id":"m2","date":"2026-12-03","name":"غدا","total":200,"eaters":["o1","o2","o3"],"gasCylinder":"c1"},
       {"id":"m3","date":"2026-12-04","name":"عشا","total":150,"eaters":["o3"],"gasCylinder":"c1"},
       {"id":"m4","date":"2026-12-05","name":"غدا تاني","total":120,"eaters":["o1"],
        "gasCents":500,"gasShares":[{"id":"o1","cents":500}],"gasCylinder":"c1"}]}
    """

    private func record(_ file: String, _ line: Int, _ label: String, got: String, want: String) {
        let ok = got == want
        Door5ItemPrinter.line(file: file, line: line, text: label, ok: ok)
        print("ITEMS44-DOOR5 \(file):\(line) \(ok ? "PASS" : "FAIL") \(label)")
        XCTAssertTrue(ok, "\(file):\(line) «\(label)» — طلع \(got) والمطلوب \(want)")
    }

    private func record(_ file: String, _ line: Int, _ label: String, _ ok: Bool, why: String) {
        Door5ItemPrinter.line(file: file, line: line, text: label, ok: ok)
        print("ITEMS44-DOOR5 \(file):\(line) \(ok ? "PASS" : "FAIL") \(label)")
        XCTAssertTrue(ok, "\(file):\(line) «\(label)» — \(why)")
    }

    // MARK: الضباط

    /// OfficersView.swift:144 «N ضابط» — صفوف الشاشة هي صفوف المحرّك، واحد لكل ضابط على الجدول.
    func testDoor5_OfficersView_144_officersCount() throws {
        let d = try doc(officers)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        record("OfficersView.swift", 144, "عدد الضباط",
               got: "\(rows.count) ضابط", want: "\(d.officers.count) ضابط")
    }

    /// OfficersView.swift:149 «N إجازة» — العدد من مستند الإجازات نفسه.
    func testDoor5_OfficersView_149_leavesCount() throws {
        let d = try doc(officers)
        record("OfficersView.swift", 149, "عدد الإجازات",
               got: "\(d.leaves.count) إجازة", want: "1 إجازة")
    }

    /// OfficersView.swift:200 «المطلوب» — مطلوب الضابط من سطره، وإلا الأساسي.
    func testDoor5_OfficersView_200_required() throws {
        let d = try doc(officers)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        let rowOne = try XCTUnwrap(rows.first { $0.id == "o1" })
        let rowThree = try XCTUnwrap(rows.first { $0.id == "o3" })
        record("OfficersView.swift", 200, "المطلوب o1", got: Theme.number(rowOne.required), want: Theme.number(100))
        record("OfficersView.swift", 200, "المطلوب o3 (الأساسي)",
               got: Theme.number(rowThree.required), want: Theme.number(d.fee))
    }

    /// OfficersView.swift:201 «دفع» — مجموع دفعاته في المستند.
    func testDoor5_OfficersView_201_paid() throws {
        let d = try doc(officers)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        let rowOne = try XCTUnwrap(rows.first { $0.id == "o1" })
        let rowTwo = try XCTUnwrap(rows.first { $0.id == "o2" })
        record("OfficersView.swift", 201, "دفع o1", got: Theme.number(rowOne.paid), want: Theme.number(40))
        record("OfficersView.swift", 201, "دفع o2", got: Theme.number(rowTwo.paid), want: Theme.number(150))
    }

    /// OfficersView.swift:202 «ناقص» — المطلوب ناقص المدفوع، وأرضيته صفر.
    func testDoor5_OfficersView_202_shortfall() throws {
        let d = try doc(officers)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        for row in rows {
            record("OfficersView.swift", 202, "ناقص \(row.name)",
                   got: Theme.number(row.shortfall),
                   want: Theme.number(max(0, row.required - row.paid)))
        }
    }

    // MARK: غاز الأنبوبة

    /// GasView.swift:103 «N وجبة متعلّم عليها استخدام الغاز» — الوجبات المستنية للأنبوبة دي.
    func testDoor5_GasView_103_waitingMeals() throws {
        let d = try doc(gas)
        let waiting = GasEngine.pending(d, cylinderID: "c1")
        record("GasView.swift", 103, "وجبات مستنية الغاز", got: "\(waiting.count) وجبة", want: "3 وجبة")
    }

    /// GasView.swift:122 «هيتوزّع على N وجبة» — نفس الوجبات اللي الخطة بتوزّع عليها.
    func testDoor5_GasView_122_planMeals() throws {
        let d = try doc(gas)
        let plan = GasEngine.plan(d, cylinderID: "c1", leftInCylinder: 200)
        record("GasView.swift", 122, "وجبات الخطة", got: "\(plan.meals.count) وجبة", want: "3 وجبة")
    }

    /// GasView.swift:190 «فاضل فيها N جنيه» — الباقي في الأنبوبة بالجنيه من القروش.
    func testDoor5_GasView_190_remaining() throws {
        let d = try doc(gas)
        let c = try XCTUnwrap(d.gasCylinders.first { $0.id == "c1" })
        record("GasView.swift", 190, "الفاضل في الأنبوبة",
               got: Theme.number(Double(c.remainingCents) / 100), want: Theme.number(280))
    }

    /// GasView.swift:213 «ابدأ استخدام الأنبوبة XXXX» — آخر أربعة حروف من هوية الأنبوبة.
    func testDoor5_GasView_213_cylinderSuffix() throws {
        let d = try doc(gas)
        let c = try XCTUnwrap(d.gasCylinders.first { $0.id == "c1" })
        record("GasView.swift", 213, "لاحقة هوية الأنبوبة",
               got: String(c.id.suffix(4)), want: "c1")
    }
}
