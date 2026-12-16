import XCTest
@testable import Sufra

/// Figures are cross-checked against the web app's own acc(), debts(), recon()
/// and closingSides() over this exact fixture, with the two rules this app settles
/// differently applied to the same inputs (see GasSource and BalanceEngine.accounts):
/// gas leaves the drawer once, and gas, incidentals and waste are shared over every
/// officer rather than over the men who ate.
final class BalanceEngineTests: XCTestCase {

    private let fixture = """
    {
      "per": 3, "perStart": "2026-12-01", "cash0": 12000, "fee": 100, "gas": 150, "misc": 80,
      "open": {"o1": 25, "o2": -10},
      "odebt": [{"who":"مورد اللحوم","a":600}],
      "odue": [{"o":"o2","a":15}],
      "officers": [{"id":"o1","name":"محمود","dep":100,"req":100},{"id":"o2","name":"سيد","req":100},{"id":"o3","name":"كريم","req":100}],
      "deps": [{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
      "offGone": [{"dep":40,"how":"debt","a":75,"per":3}],
      "pays": [{"o":"o1","a":100,"d":"2026-12-10","r":"الخزنة"},{"o":"o2","a":40,"d":"2026-12-15"}],
      "buys": [
        {"item":"أرز","unit":"كيلو","qty":25,"total":800,"paid":600,"who":"مورد الأرز","p":3,"d":"2026-12-05"},
        {"item":"لحمة","unit":"كيلو","qty":10,"total":4300,"paid":4300,"p":3,"d":"2026-12-06"},
        {"item":"صابون","unit":"قطعه","qty":5,"total":100,"paid":100,"k":"m","p":3,"d":"2026-12-02"},
        {"item":"غاز","unit":"أنبوبة","qty":2,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-15"}
      ],
      "sp": [{"who":"مورد الخضار","a":250,"d":"2026-12-15","p":3}],
      "mv": [{"dir":"in","a":150,"why":"فكة","d":"2026-12-15","p":3},{"dir":"out","a":40,"why":"تاكسي","d":"2026-12-15","p":3}],
      "cl": [{"k":"adv","who":"محمود","a":120,"d":"2026-12-15","p":3},
             {"k":"ret","who":"سيد","a":60,"d":"2026-12-15","p":3},
             {"k":"tr","who":"محمود","to":"سيد","a":30,"d":"2026-12-14","p":3}],
      "short": [{"from":"عسكري الصالة","total":100,"pays":[{"a":30,"p":3}],"got":[{"v":20}]}],
      "ogas": [{"q":1,"uv":150}],
      "gasCylinders": [{"closed":false,"remainingCents":9000},{"closed":true,"remainingCents":5000}],
      "mst": {"b|صابون":{"src":"b","item":"صابون","unit":"قطعه","q":5,"v":100}},
      "mrem": {"b|صابون":2},
      "iss": [],
      "waste": [{"item":"أرز","qty":0.5,"src":"b","v":16,"mode":"d","p":3,"unit":"كيلو"},
                {"item":"لحمة","qty":1,"src":"b","v":430,"mode":"l","p":3,"unit":"كيلو"}],
      "meals": [
        {"date":"2026-12-15","name":"غدا الضباط","total":900,"eaters":["o1","o2","o3"],
         "g":{"n":2,"mode":"c","who":"ضيوف الميس"},"gasShares":[{"id":"o1","cents":450}],
         "ings":[{"n":"لحمة","s":"b","use":2},{"n":"أرز","s":"i","q":99}]},
        {"date":"2026-12-14","name":"عشا","total":400,"sub":true,"eaters":["o1","o2"]},
        {"date":"2026-12-13","name":"فطار ضيوف","total":300,"eaters":["o1"],"g":{"n":3,"mode":"f"}},
        {"date":"2026-12-12","name":"عزومة","total":200,"eaters":["o2"],"g":{"n":1,"mode":"o","host":"o2"}}
      ],
      "days": [],
      "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
      "used":{"أرز":3}, "adj":{}
    }
    """

    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
    }

    func testReconFigures() throws {
        let d = try doc()
        let stockValue = StockEngine.compute(d).totalValue
        XCTAssertEqual(stockValue, 4018, accuracy: 0.01)

        let r = BalanceEngine.recon(d, stockValue: stockValue)
        XCTAssertEqual(r.stockValue, 4018, accuracy: 0.01)
        XCTAssertEqual(r.miscRemaining, 40, accuracy: 0.01)
        XCTAssertEqual(r.gasRemaining, 240, accuracy: 0.01)
        // what the officers owe is their own balances plus the deposit shortfalls, so it
        // moves when the incidentals rule moves: the web's 1460.5 came from charging each
        // officer incidentals per meal he ate, and sharing them equally over all four
        // officers takes 214 off the total (110 + 110 from the two men who ate three meals,
        // less 6 from the man who ate one). The other figures on this screen are untouched.
        XCTAssertEqual(r.owed, 1246.5, accuracy: 0.01)
        XCTAssertEqual(r.supplierDebt, 800, accuracy: 0.01)
        // 100 paid by the officer on the books; the 40 on the record of the man who left went
        // out of the drawer with him, so it is on neither side
        XCTAssertEqual(r.depositsInDrawer, 100, accuracy: 0.01)
        XCTAssertEqual(r.wasteLoss, 430, accuracy: 0.01)
        XCTAssertEqual(r.freeGuests, 225, accuracy: 0.01)
        XCTAssertEqual(r.custodyHeld, 60, accuracy: 0.01)
        XCTAssertEqual(r.shortagesOwed, 50, accuracy: 0.01)
        // the two rows under mv in this fixture are what an older build left behind: they are
        // not money, so the drawer is 110 lower than it was when they were counted
        XCTAssertEqual(r.expectedCash, 6940, accuracy: 0.01)
    }

    func testAccountsSplitIncidentalsEqually() throws {
        let a = BalanceEngine.accounts(try doc())
        XCTAssertEqual(a.count, 4, accuracy: 0.001)
        XCTAssertEqual(a.rate, 64, accuracy: 0.01)   // (150 + 240 + 16) over 4 officers, no double-charged gas
        XCTAssertEqual(a.share, 100, accuracy: 0.01)

        XCTAssertEqual(a.rows.count, 3)
        let mahmoud = a.rows[0]
        XCTAssertEqual(mahmoud.own, 255, accuracy: 0.01)
        XCTAssertEqual(mahmoud.nc, 68.5, accuracy: 0.01)   // 64 his share of gas/incidentals + 4.5 from the cylinder
        XCTAssertEqual(mahmoud.share, 168.5, accuracy: 0.01)
        XCTAssertEqual(mahmoud.balance, 348.5, accuracy: 0.01)

        let sayed = a.rows[1]
        XCTAssertEqual(sayed.own, 380, accuracy: 0.01)
        XCTAssertEqual(sayed.opening, 5, accuracy: 0.01)
        XCTAssertEqual(sayed.balance, 509, accuracy: 0.01)

        XCTAssertEqual(a.rows[2].balance, 344, accuracy: 0.01)
    }

    func testSupplierDebts() throws {
        let d = BalanceEngine.debts(try doc())
        XCTAssertEqual(d["مورد اللحوم"] ?? 0, 600, accuracy: 0.01)
        XCTAssertEqual(d["مورد الأرز"] ?? 0, 200, accuracy: 0.01)
        XCTAssertEqual(d["مورد الخضار"] ?? 0, -250, accuracy: 0.01)
    }

    func testBalanceSides() throws {
        let d = try doc()
        let s = BalanceEngine.sides(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        XCTAssertEqual(s.assets.count, 7)
        XCTAssertEqual(s.sources.count, 5)
        XCTAssertEqual(s.assetsTotal, 12594.5, accuracy: 0.01)
        XCTAssertEqual(s.sourcesTotal, 245, accuracy: 0.01)
        XCTAssertEqual(s.gap, 12349.5, accuracy: 0.01)
        XCTAssertFalse(s.counted)
    }

    func testCountedCashReplacesTheLedgerCash() throws {
        let d = try doc()
        let stockValue = StockEngine.compute(d).totalValue
        let s = BalanceEngine.sides(d, stockValue: stockValue, counted: 6900)
        XCTAssertTrue(s.counted)
        XCTAssertEqual(s.assets[0].label, "كاش في الخزنة (بعد العدّ)")
        XCTAssertEqual(s.assets[0].value, 6900, accuracy: 0.01)
        XCTAssertEqual(s.gap, 12309.5, accuracy: 0.01)
    }

    /// expObl and sys, cross-checked against the web app's own recon().
    func testObligationsAndSystemGap() throws {
        let d = try doc()
        let r = BalanceEngine.recon(d, stockValue: StockEngine.compute(d).totalValue)
        XCTAssertEqual(r.expectedCash, 6940, accuracy: 0.01)
        XCTAssertEqual(r.expectedObligations, -5409.5, accuracy: 0.01)
        XCTAssertEqual(r.systemDiff, -12349.5, accuracy: 0.01,
                       "both sides lose the same 110, so the gap between them does not move")
    }

    /// A shortfall put on one person's custody shows up as a receivable: عهد بره الخزنة
    /// grows by the amount and so does the gap, exactly like the web app's closingSides()
    /// when a counted figure is in play.
    func testAllocatingTheDeficitShowsItAsCustody() throws {
        let d = try doc()
        let stockValue = StockEngine.compute(d).totalValue
        let counted = 6900.0
        let before = BalanceEngine.sides(d, stockValue: stockValue, counted: counted)

        var after = d
        after.custodies.append(Custody(id: "t1", kind: "adv", who: "علي", to: "",
                                       amount: 40, d: "2026-12-15", per: d.per, at: 0,
                                       by: "مسؤول الميس", note: "عجز عدّ الخزنة", sg: "2026-12-15"))
        let sides = BalanceEngine.sides(after, stockValue: stockValue, counted: counted)
        XCTAssertEqual(sides.assets[4].value, before.assets[4].value + 40, accuracy: 0.01)
        XCTAssertEqual(sides.gap, 12349.5, accuracy: 0.01)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "علي"), 40, accuracy: 0.01)
    }
}
