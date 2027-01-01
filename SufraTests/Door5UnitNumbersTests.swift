import XCTest
@testable import Sufra

/// باب ٥ — بنود «وحدة على الرقم»: الأرقام اللي الشاشات بتطبعها، بتتحسب من المحرّك نفسه.
/// كل بند بيطبع سطره: `ITEMS44-DOOR5 <ملف>:<سطر> PASS|FAIL <النص>`، ولو الرقم اختلف بيتفشّل
/// بنفس السطر عشان السبب يبان في اللوج.
final class Door5UnitNumbersTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let fixture = """
    {"per":3,"fee":100,"cash0":1000,"gas":150,
     "officers":[{"id":"o1","name":"محمود","dep":100,"req":100},
                 {"id":"o2","name":"سيد","dep":40,"req":100},
                 {"id":"o3","name":"كريم","dep":100,"req":100}],
     "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"},
             {"o":"o2","a":40,"cash":true,"folded":false,"d":"2026-12-02"},
             {"o":"o3","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":50,"paid":50,"k":"m","p":3,"d":"2026-12-02"}],
     "pays":[{"o":"o1","a":20,"d":"2026-12-10","r":"الخزنة"}],
     "meals":[{"date":"2026-12-15","name":"غدا الضباط","total":300,"eaters":["o1","o2","o3"]},
              {"date":"2026-12-14","name":"عشا","total":200,"sub":true,"eaters":["o1","o2"]}]}
    """

    /// بيسجّل البند: السطر اللي في اللوج، والفشل بيقول الرقم اللي طلع واللي كان لازم يطلع.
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

    /// الأرقام اللي شاشة «الحساب» بتطبعها: نصيب الفرد، الوجبات المسجلة، المدعوم، وأرقام كل صف.
    func testTheAccountsScreenNumbers() throws {
        let d = try doc(fixture)
        let accounts = BalanceEngine.accounts(d)

        // AccountsView.swift:103 «نصيب الفرد من النثريات» — النثريات المستهلكة ÷ عدد الضباط
        let rateWant = accounts.count != 0 ? accounts.indirectTotal / accounts.count : 0
        record("AccountsView.swift", 103, "نصيب الفرد من النثريات",
               got: Theme.number(accounts.rate), want: Theme.number(rateWant))

        // AccountsView.swift:104 «وجبات مسجلة … نصيب» — مجموع اللي أكلوا في كل الوجبات
        let portionsWant = d.meals.reduce(0.0) { $0 + Double($1.eaters.count) }
        record("AccountsView.swift", 104, "وجبات مسجلة",
               got: Theme.number(accounts.portions), want: Theme.number(portionsWant))

        // AccountsView.swift:105 «مدعوم» — والمدعوم ÷ عدد الضباط = نصيب الفرد من المدعوم
        let shareWant = accounts.count != 0 ? accounts.subsTotal / accounts.count : 0
        record("AccountsView.swift", 105, "مدعوم",
               got: Theme.number(accounts.share), want: Theme.number(shareWant))

        XCTAssertFalse(accounts.rows.isEmpty, "الفييكستشر لازم يكون فيه ضباط")
        for row in accounts.rows {
            // AccountsView.swift:139 «أكل» — الإجمالي ناقص نصيبه وناقص المرحّل
            record("AccountsView.swift", 139, "أكل \(row.name)",
                   got: Theme.number(row.own),
                   want: Theme.number(row.total - row.share - row.opening))
            // AccountsView.swift:140 «نثريات» — نصيبه بلا الغاز
            record("AccountsView.swift", 140, "نثريات \(row.name)",
                   got: Theme.number(row.incidentals), want: Theme.number(row.nc - row.gas))
            // AccountsView.swift:141 «غاز» — نصيبه من الغاز مابيبقاش سالب
            record("AccountsView.swift", 141, "غاز \(row.name)", row.gas >= -0.005,
                   why: "نصيب الغاز طلع \(Theme.number(row.gas))")
            // AccountsView.swift:142 «مدعوم» — نصيبه الكامل ناقص اللي عليه
            record("AccountsView.swift", 142, "مدعوم \(row.name)", row.share - row.nc >= -0.005,
                   why: "share − nc طلع \(Theme.number(row.share - row.nc))")
            // AccountsView.swift:143 «مرحّل» — المرحّل = اللي في المستند + اللي عليه للميس
            record("AccountsView.swift", 143, "مرحّل \(row.name)",
                   got: Theme.number(row.standing),
                   want: Theme.number(row.total - row.paid - row.feePaid))
        }
    }
}
