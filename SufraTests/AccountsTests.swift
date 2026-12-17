import XCTest
@testable import Sufra

/// الحساب: the figures on an officer's row, the two totals at the top, and the statement
/// he takes away. Nothing here re-derives a number: it checks that the screen shows the
/// settled figures in the right places and adds them up the way the rule says.
final class AccountsTests: XCTestCase {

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

    func testTotalsOnlyCountWhatIsActuallyOwed() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        let totals = StatementEngine.totals(accounts)
        // standing, not balance: the fee a man already paid is his money held by the mess, so what
        // he still owes is his balance less that fee — the figure التحصيل collects on
        let due = accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) }
        let credit = accounts.rows.reduce(0.0) { $0 + max(0, -$1.standing) }
        XCTAssertEqual(totals.due, due, accuracy: 0.001)
        XCTAssertEqual(totals.credit, credit, accuracy: 0.001)
        XCTAssertGreaterThan(totals.due, 0, "someone owes something in this fixture")
    }

    /// The statement's parts add up to the total it prints, so a man can check it by hand.
    func testTheStatementLinesAddUp() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        for row in accounts.rows {
            let lines = StatementEngine.lines(row)
            let parts = lines.filter { !$0.isTotal }.reduce(0.0) { $0 + $1.value }
            let total = try XCTUnwrap(lines.first { $0.label == "الإجمالي" })
            let paid = try XCTUnwrap(lines.first { $0.label == "المدفوع" })
            let fee = try XCTUnwrap(lines.first { $0.label == "أساسي الميس اللي دفعه" })
            XCTAssertEqual(parts, total.value, accuracy: 0.01, "the parts must equal الإجمالي")
            // a settled man took money back on the same account, and that line is part of what is
            // left on the row; for a man who never settled it is zero and changes nothing
            let taken = lines.first { $0.label == "اللي أخده وقت التصفية" }
            XCTAssertEqual(total.value - paid.value - fee.value + (taken?.value ?? 0), row.standing,
                           accuracy: 0.01,
                           "الإجمالي − المدفوع − أساسي الميس اللي دفعه + اللي أخده is what is left")
        }
    }

    /// The paper he takes home has to add up on its own: his meals and the guests he hosted reach
    /// «أكله» exactly, and the parts reach الإجمالي. The statement left the guest row out, so «وجباته»
    /// stopped short of «أكله» by the guest he hosted — on the document that leaves the building.
    func testTheStatementCountsTheGuestHeHosted() throws {
        let d = try doc("""
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100},{"id":"o2","name":"سيد","req":100}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":600,
                   "eaters":["o1","o2"],"g":{"n":2,"mode":"o","host":"o1"}}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        let meals = StatementEngine.meals(d, officerID: "o1")
        XCTAssertTrue(meals.contains { $0.name.contains("ضيوف") },
                      "the guest he hosted has his own row: \(meals.map(\.name))")
        XCTAssertEqual(meals.reduce(0.0) { $0 + $1.amount }, row.own, accuracy: 0.01,
                       "وجباته reaches أكله, guest included")
        let lines = StatementEngine.lines(row)
        let parts = lines.filter { !$0.isTotal }.reduce(0.0) { $0 + $1.value }
        let total = try XCTUnwrap(lines.first { $0.label == "الإجمالي" })
        XCTAssertEqual(parts, total.value, accuracy: 0.01, "and the parts reach الإجمالي")
    }

    /// المدفوع is what he paid, not one of the parts that make up الإجمالي. Counting it as a
    /// part adds it to both sides and the statement stops adding up — which is exactly the
    /// twenty pounds this test caught.
    func testPaidIsNotOneOfTheParts() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        let row = try XCTUnwrap(accounts.rows.first { $0.paid > 0.005 })
        let lines = StatementEngine.lines(row)
        let parts = lines.filter { !$0.isTotal }
        XCTAssertFalse(parts.contains { $0.label == "المدفوع" })
        XCTAssertTrue(lines.contains { $0.label == "المدفوع" && $0.isTotal })
        XCTAssertEqual(parts.reduce(0.0) { $0 + $1.value },
                       lines.first { $0.label == "الإجمالي" }?.value ?? -1,
                       accuracy: 0.01)
    }

    func testTheLastLineSaysWhichWayTheMoneyGoes() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        let row = try XCTUnwrap(accounts.rows.first { $0.officerID == "o1" })
        let last = try XCTUnwrap(StatementEngine.lines(row).last)
        XCTAssertEqual(last.label, row.standing >= 0 ? "المتبقي عليه" : "المتبقي له")
        XCTAssertEqual(last.value, abs(row.standing), accuracy: 0.01)
    }

    func testHisMealsCarryHisOwnShareOldestFirst() throws {
        let d = try doc(fixture)
        let meals = StatementEngine.meals(d, officerID: "o1")
        XCTAssertEqual(meals.map { $0.date }, ["2026-12-14", "2026-12-15"])
        XCTAssertEqual(meals[0].amount, 0, accuracy: 0.001, "a supported meal costs him nothing")
        XCTAssertEqual(meals[1].amount, 100, accuracy: 0.001, "300 over three eaters")
        // a man who ate nothing has nothing on his statement
        XCTAssertTrue(StatementEngine.meals(d, officerID: "nobody").isEmpty)
    }

    /// The equal-share rule reaches the statement: the incidentals line is the same figure
    /// for every officer, however many meals he ate — and the three lines are the pool itself,
    /// handed out in whole piastres, so no piastre goes missing between the pool and the men.
    func testIncidentalsAreOneEqualShareEach() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        let shares = accounts.rows.map { $0.nc }
        XCTAssertEqual(shares.count, 3)
        // 50 of typed incidentals over three officers, and nothing else: there is no gas field
        // any more, so the pool is the incidentals alone. 16.66 each, and the two piastres that
        // will not divide land on the last officer.
        XCTAssertEqual(shares[0], 16.66, accuracy: 0.001)
        XCTAssertEqual(shares[1], 16.66, accuracy: 0.001)
        XCTAssertEqual(shares[2], 16.68, accuracy: 0.001, "the odd piastres go to the last officer")
        XCTAssertEqual(shares.reduce(0.0) { $0 + $1 }, 50, accuracy: 0.0001,
                       "the three shares add up to the pool to the piastre")
    }

    func testTheStatementPdfIsARealPdf() throws {
        let accounts = BalanceEngine.accounts(try doc(fixture))
        let row = try XCTUnwrap(accounts.rows.first)
        let data = StatementEngine.pdf(name: row.name, battalion: "الكتيبة",
                                       phone: "01001234567",
                                       row: row,
                                       meals: StatementEngine.meals(try doc(fixture), officerID: row.officerID),
                                       today: "2026-12-16",
                                       periodFrom: "2026-12-01")
        XCTAssertGreaterThan(data.count, 400, "an empty PDF would be a few hundred bytes at most")
        XCTAssertEqual(String(data: data.prefix(5), encoding: .ascii), "%PDF-")
    }
}
