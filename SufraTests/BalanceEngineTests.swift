import XCTest
@testable import Sufra

/// Figures are cross-checked against the web app's own acc(), debts(), recon()
/// and closingSides() over this exact fixture, with the rules this app settles
/// differently applied to the same inputs (see GasSource and BalanceEngine.accounts):
/// gas leaves the drawer once and stays out of the equal pool while a cylinder covers the
/// period, the equal share is handed out in whole piastres, and the divisor is the men on
/// the roll — the ones who have a row to charge.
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
        // what the officers owe is their own balances, so it moves when the incidentals rule
        // moves: the web's 1460.5 came from charging each officer incidentals per meal he ate.
        // It moved again when the divisor became the men on the roll: the man who left is no
        // longer counted while having no row to charge, so the three men on the roll carry his
        // quarter of the pool (256) and of the supported meals (400), which is 164 more.
        XCTAssertEqual(r.owed, 1410.5, accuracy: 0.01)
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
        // three officers on the roll, and the man who left is not a fourth: he has no row to
        // charge, so counting him would charge his share to nobody
        XCTAssertEqual(a.count, 3, accuracy: 0.001)
        XCTAssertEqual(a.rate, 85.33, accuracy: 0.01)   // 256 (incidentals + distributed waste, no gas: the cylinder covers it) over 3
        XCTAssertEqual(a.share, 133.33, accuracy: 0.01) // 400 of supported meals over the same 3

        XCTAssertEqual(a.rows.count, 3)
        let mahmoud = a.rows[0]
        XCTAssertEqual(mahmoud.own, 255, accuracy: 0.01)
        XCTAssertEqual(mahmoud.nc, 89.83, accuracy: 0.01)   // 85.33 his share of gas/incidentals + 4.5 from the cylinder
        XCTAssertEqual(mahmoud.share, 223.16, accuracy: 0.01)
        XCTAssertEqual(mahmoud.balance, 403.16, accuracy: 0.01)

        let sayed = a.rows[1]
        XCTAssertEqual(sayed.own, 380, accuracy: 0.01)
        XCTAssertEqual(sayed.opening, 5, accuracy: 0.01)
        XCTAssertEqual(sayed.balance, 563.66, accuracy: 0.01)

        XCTAssertEqual(a.rows[2].balance, 398.67, accuracy: 0.01)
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
        XCTAssertEqual(s.assetsTotal, 12758.5, accuracy: 0.01)
        XCTAssertEqual(s.sourcesTotal, 245, accuracy: 0.01)
        XCTAssertEqual(s.gap, 12513.5, accuracy: 0.01)
        XCTAssertFalse(s.counted)
    }

    func testCountedCashReplacesTheLedgerCash() throws {
        let d = try doc()
        let stockValue = StockEngine.compute(d).totalValue
        let s = BalanceEngine.sides(d, stockValue: stockValue, counted: 6900)
        XCTAssertTrue(s.counted)
        XCTAssertEqual(s.assets[0].label, "كاش في الخزنة (بعد العدّ)")
        XCTAssertEqual(s.assets[0].value, 6900, accuracy: 0.01)
        XCTAssertEqual(s.gap, 12473.5, accuracy: 0.01)
    }

    /// expObl and sys, cross-checked against the web app's own recon().
    func testObligationsAndSystemGap() throws {
        let d = try doc()
        let r = BalanceEngine.recon(d, stockValue: StockEngine.compute(d).totalValue)
        XCTAssertEqual(r.expectedCash, 6940, accuracy: 0.01)
        XCTAssertEqual(r.expectedObligations, -5573.5, accuracy: 0.01)
        XCTAssertEqual(r.systemDiff, -12513.5, accuracy: 0.01,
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
        XCTAssertEqual(sides.gap, 12513.5, accuracy: 0.01)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "علي"), 40, accuracy: 0.01)
    }

    // MARK: the rules the card depends on

    /// A cylinder covers the period, so the gas is already on the meals that used it. The
    /// typed monthly figure must stay out of the equal pool: otherwise the same gas is charged
    /// twice, and the second time to a man who ate nothing.
    func testAGasCylinderKeepsTheTypedMonthlyFigureOutOfThePool() throws {
        let d = try doc("""
        {"per":3,"gas":150,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":30000}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}]}
        """)
        XCTAssertTrue(BalanceEngine.cylinderCoversPeriod(d))
        XCTAssertEqual(BalanceEngine.monthlyGasInPool(d), 0, accuracy: 0.001,
                       "the gas comes out of the cylinder, not out of the typed figure")
        let a = BalanceEngine.accounts(d)
        XCTAssertEqual(a.rate, 0, accuracy: 0.001, "nothing equal to share: the pool is empty")
        let sayed = try XCTUnwrap(a.rows.first { $0.officerID == "o2" })
        XCTAssertEqual(sayed.nc, 0, accuracy: 0.001, "he ate nothing, so no gas lands on him")
    }

    /// A man who left during the period has no row, so he is not in the divisor. Counting him
    /// would charge his share to nobody and the closing would show a gap the size of it.
    func testAManWhoLeftIsNotInTheDivisorAndLeavesNoGap() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "offGone":[{"name":"سيد","how":"settled","a":0,"dep":0,"per":3}],
         "buys":[{"item":"صابون","unit":"قطعه","qty":1,"total":100,"paid":100,"k":"m","p":3,"d":"2026-12-02"}]}
        """)
        let a = BalanceEngine.accounts(d)
        XCTAssertEqual(a.count, 1, accuracy: 0.001, "the man on the roll is the divisor")
        XCTAssertEqual(a.rows.count, 1)
        XCTAssertEqual(a.rows[0].nc, 100, accuracy: 0.01, "he carries the whole pool")
        let s = BalanceEngine.sides(d, stockValue: 0, counted: nil)
        XCTAssertEqual(s.gap, 0, accuracy: 0.01, "no gap the size of the departed man's share")
    }

    /// An equal share is handed out in whole piastres, the odd one on the last officer, so the
    /// shares are the pool to the piastre and a printed statement cannot miss it.
    func testTheEqualShareIsHandedOutInWholePiastresWithTheOddOneLast() throws {
        let d = try doc("""
        {"per":3,"misc":100,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}]}
        """)
        let a = BalanceEngine.accounts(d)
        let shares = a.rows.map { $0.nc }
        XCTAssertEqual(shares.count, 3)
        XCTAssertEqual(shares[0], 33.33, accuracy: 0.001)
        XCTAssertEqual(shares[1], 33.33, accuracy: 0.001)
        XCTAssertEqual(shares[2], 33.34, accuracy: 0.001, "the odd piastre goes to the last officer")
        XCTAssertEqual(shares.reduce(0.0) { $0 + $1 }, 100, accuracy: 0.0001,
                       "and the three shares are the whole pool, to the piastre")
    }

    /// The card he approved: ليّا minus عليّا is فلوس الميس, and that same figure is what the
    /// officers paid into the drawer plus what last month carried.
    func testTheClosingCardIsLiyyaMinusAleyyaAndItEqualsWhatCameInPlusTheCarried() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"item":"صابون","unit":"قطعه","qty":1,"total":100,"paid":100,"k":"m","p":3,"d":"2026-12-02"}]}
        """)
        let c = BalanceEngine.closingCard(d, stockValue: 0, counted: nil)
        XCTAssertEqual(c.collected, 100, accuracy: 0.01)
        XCTAssertEqual(c.liyya.count, 7, "the seven lines ليّا is made of")
        XCTAssertEqual(c.liyyaTotal, 100, accuracy: 0.01)
        XCTAssertEqual(c.aleyyaTotal, 0, accuracy: 0.01)
        XCTAssertEqual(c.mess, 100, accuracy: 0.01, "ليّا − عليّا")
        XCTAssertEqual(c.mineTotal, 100, accuracy: 0.01, "أساسي الميس + المرحّل")
        XCTAssertTrue(c.balances, "the check line passes on a book that adds up")
        XCTAssertEqual(c.aleyya.first?.label, "مين له فلوس عندنا (بضاعة ما اتدفعتش)")
    }

    /// The card the app prints, with every term it applies printed too. The fixture has all
    /// three of them non-zero: 300 the mess already had in the drawer, 25 of stock lost and
    /// borne by the mess, 50 of a guest's food the mess paid for, and 50 of waste that was
    /// distributed over the meals and so charged to the officers.
    func testTheClosingCardPrintsEveryTermAndItsTwoSidesAgree() throws {
        let d = try doc("""
        {"per":3,"cash0":300,"ob":300,"fee":1000,
         "officers":[{"id":"o1","name":"محمود","dep":1000,"req":1000}],
         "deps":[{"o":"o1","a":1000,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":1000,"paid":1000,"who":"مورد","p":3,"d":"2026-12-02"}],
         "waste":[{"item":"أرز","qty":0.5,"src":"b","v":50,"mode":"d","p":3,"unit":"كيلو"},
                  {"item":"أرز","qty":0.25,"src":"b","v":25,"mode":"l","p":3,"unit":"كيلو"}],
         "meals":[{"date":"2026-12-14","name":"غدا","total":800,"eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":8}]},
                  {"date":"2026-12-15","name":"فطار ضيف","total":100,"eaters":["o1"],"g":{"n":1,"mode":"f"},"ings":[{"n":"أرز","s":"b","q":1}]}]}
        """)
        let stockValue = StockEngine.compute(d).totalValue
        let c = BalanceEngine.closingCard(d, stockValue: stockValue, counted: nil)
        XCTAssertEqual(c.collected, 1000, accuracy: 0.01)
        XCTAssertEqual(c.carried, 300, accuracy: 0.01)
        XCTAssertEqual(c.wasteDistributed, 50, accuracy: 0.01, "distributed, so it sits inside what the officers owe")
        XCTAssertEqual(c.wasteLoss, 25, accuracy: 0.01, "lost on the mess, and a row of its own")
        XCTAssertEqual(c.freeGuests, 50, accuracy: 0.01)
        XCTAssertEqual(c.liyyaTotal, 1225, accuracy: 0.01)
        XCTAssertEqual(c.aleyyaTotal, 0, accuracy: 0.01)
        XCTAssertEqual(c.mess, 1225, accuracy: 0.01)
        XCTAssertEqual(c.mineTotal, 1225, accuracy: 0.01)
        // the printed left side against the printed right side, to the piastre
        let right = ((c.collected + c.carried - c.wasteLoss - c.freeGuests) * 100).rounded() / 100
        XCTAssertEqual(c.mess, right, accuracy: 0.0001, "the sentence the card prints has to be true")
        XCTAssertTrue(c.balances)
    }

    /// When the book does not close, the two printed sides disagree by exactly the gap the
    /// sheet shows, so the ✗ line cannot be softened into a ✓ that prints its own refutation.
    func testTheCardsTwoSidesDifferByExactlyTheGap() throws {
        let d = try doc("""
        {"per":3,"cash0":500,"ob":300,"fee":1000,
         "officers":[{"id":"o1","name":"محمود","dep":1000,"req":1000}],
         "deps":[{"o":"o1","a":1000,"cash":true,"folded":false,"d":"2026-12-02"}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":1000,"paid":1000,"who":"مورد","p":3,"d":"2026-12-02"}],
         "waste":[{"item":"أرز","qty":0.5,"src":"b","v":50,"mode":"d","p":3,"unit":"كيلو"},
                  {"item":"أرز","qty":0.25,"src":"b","v":25,"mode":"l","p":3,"unit":"كيلو"}],
         "meals":[{"date":"2026-12-14","name":"غدا","total":800,"eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":8}]},
                  {"date":"2026-12-15","name":"فطار ضيف","total":100,"eaters":["o1"],"g":{"n":1,"mode":"f"},"ings":[{"n":"أرز","s":"b","q":1}]}]}
        """)
        let stockValue = StockEngine.compute(d).totalValue
        let c = BalanceEngine.closingCard(d, stockValue: stockValue, counted: nil)
        let s = BalanceEngine.sides(d, stockValue: stockValue, counted: nil)
        XCTAssertEqual(s.gap, 200, accuracy: 0.01, "200 more in the drawer than the book can account for")
        XCTAssertFalse(c.balances)
        XCTAssertEqual(c.difference, s.gap, accuracy: 0.01, "the printed difference is the sheet's own gap")
    }
}
