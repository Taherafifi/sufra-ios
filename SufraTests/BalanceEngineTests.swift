import XCTest
@testable import Sufra

/// Figures are cross-checked against the web app's own acc(), debts(), recon()
/// and closingSides() over this exact fixture, with the rules this app settles
/// differently applied to the same inputs (see GasSource and BalanceEngine.accounts):
/// gas leaves the drawer once and stays out of the equal pool while a cylinder covers the
/// period, the divisor is the men on the roll, every equal share is handed out in whole
/// piastres, and waste distributed over the meals follows the men who ate them.
final class BalanceEngineTests: XCTestCase {

    private let fixture = """
    {
      "per": 3, "perStart": "2026-12-01", "cash0": 12000, "fee": 100, "gas": 150,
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
        {"item":"غاز","unit":"أنبوبة","qty":2,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-15"},
        {"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":80,"paid":80,"k":"m","p":3,"d":"2026-12-02"}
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
        try doc(fixture)
    }

    /// The same decode for the small fixtures the rule tests carry inline.
    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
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
        // the men's whole balances, carried openings and dues included: 25 that o1 carried in,
        // 5 that o2 carried (15 of dues less 10 he was owed), and the 1410.5 above
        XCTAssertEqual(r.owed, 1440.5, accuracy: 0.01)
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
        XCTAssertEqual(a.rate, 80, accuracy: 0.01)   // 240 of incidentals over 3; gas is on the cylinder and waste follows the meals
        XCTAssertEqual(a.share, 133.33, accuracy: 0.01) // 400 of supported meals over the same 3

        XCTAssertEqual(a.rows.count, 3)
        let mahmoud = a.rows[0]
        XCTAssertEqual(mahmoud.own, 255, accuracy: 0.01)
        XCTAssertEqual(mahmoud.nc, 91.35, accuracy: 0.01)   // 80 his equal share + 6.85 of the waste he ate + 4.5 from the cylinder
        XCTAssertEqual(mahmoud.share, 224.68, accuracy: 0.01)
        XCTAssertEqual(mahmoud.balance, 404.68, accuracy: 0.01)

        let sayed = a.rows[1]
        XCTAssertEqual(sayed.own, 380, accuracy: 0.01)
        XCTAssertEqual(sayed.opening, 5, accuracy: 0.01)
        XCTAssertEqual(sayed.balance, 565.18, accuracy: 0.01)

        // he ate one of the seven eater-meals, so only 2.30 of the 16 of waste is his
        XCTAssertEqual(a.rows[2].balance, 395.64, accuracy: 0.01)

        // the two figures the screens print side by side: his incidentals without his gas, and
        // his gas on its own. Together they are exactly what the row charges him.
        XCTAssertEqual(mahmoud.incidentals, 86.85, accuracy: 0.01)
        XCTAssertEqual(mahmoud.gas, 4.5, accuracy: 0.01)
        XCTAssertEqual(a.rows.reduce(0.0) { $0 + $1.incidentals }, 256, accuracy: 0.0001,
                       "the incidentals shown are the pool plus the distributed waste, to the piastre")
        XCTAssertEqual(a.rows.reduce(0.0) { $0 + $1.gas }, 4.5, accuracy: 0.0001,
                       "and the gas is the cylinder's, once")
        for row in a.rows {
            XCTAssertEqual(row.incidentals + row.gas, row.nc, accuracy: 0.0001,
                           "splitting the label must not move a piastre")
        }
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
        // The lines ليّا is made of, in the order the card prints them: the six the mess holds, the
        // officers' whole balances before their fees (the label says so, because the fees stand on
        // the sources side of the same card), the credit side of that column, and the debt of a man
        // who has left, which is named for what it is rather than folded into «اللي على الضباط».
        // Named one by one, so a line added or dropped cannot pass or fail on a bare count.
        XCTAssertEqual(s.assets.map(\.label), [
            "كاش في الخزنة (المسجّل في الدفتر)",
            "بضاعة في المخزن",
            "نثريات متبقية",
            "غاز متبقي في الأنبوبة",
            "عهد بره الخزنة",
            "عجز مستحق على العساكر",
            "اللي على الضباط قبل أساسي الميس اللي دفعوه (أكلهم ونثرياتهم والمرحّل)",
            "أرصدة ليهم عند الميس",
            "اللي على ضابط مشي (دين مسجّل عليه)"
        ])
        XCTAssertEqual(s.sources.map(\.label), [
            "أساسي الميس اللي دخل الخزنة",
            "رصيد مرحّل من الشهر اللي فات (فلوس الميس)",
            "ديون الموردين (بضاعة اتدفعتش)",
            "أرصدة لنا عند الموردين (دفعنا أكتر من المستحق)",
            "− هالك وتالف",
            "− ضيوف على الميس"
        ])
        XCTAssertEqual(s.assetsTotal, 12788.5, accuracy: 0.01)
        // The fixture pays مورد الخضار 250 the mess does not owe him, so that 250 is the mess's
        // money sitting with him. It used to be clamped out of both sides: the debt line counted
        // positives only (800) and the credit appeared nowhere, so the card was 250 short of the
        // truth. It is now one line of −250 on the sources side, which takes the sources from 245
        // to −5 and the gap from 12543.5 to 12793.5. It is counted once: the two sides and the
        // obligations still agree, 12788.5 − (−5) = 12793.5 and 6940 − (−5853.5) = 12793.5.
        XCTAssertEqual(s.sourcesTotal, -5, accuracy: 0.01)
        XCTAssertEqual(s.gap, 12793.5, accuracy: 0.01)
        XCTAssertFalse(s.counted)
    }

    func testCountedCashReplacesTheLedgerCash() throws {
        let d = try doc()
        let stockValue = StockEngine.compute(d).totalValue
        let s = BalanceEngine.sides(d, stockValue: stockValue, counted: 6900)
        XCTAssertTrue(s.counted)
        XCTAssertEqual(s.assets[0].label, "كاش في الخزنة (بعد العدّ)")
        XCTAssertEqual(s.assets[0].value, 6900, accuracy: 0.01)
        // 12793.5 less the 40 the count takes off the ledger cash: the supplier's 250 is still in it
        XCTAssertEqual(s.gap, 12753.5, accuracy: 0.01)
    }

    /// expObl and sys, cross-checked against the web app's own recon().
    func testObligationsAndSystemGap() throws {
        let d = try doc()
        let r = BalanceEngine.recon(d, stockValue: StockEngine.compute(d).totalValue)
        XCTAssertEqual(r.expectedCash, 6940, accuracy: 0.01)
        // −5603.5 with the supplier credit counted once: the 250 the mess overpaid مورد الخضار
        // left the drawer, so the cash the book expects is 250 lower
        XCTAssertEqual(r.expectedObligations, -5853.5, accuracy: 0.01)
        XCTAssertEqual(r.systemDiff, -12793.5, accuracy: 0.01,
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
        XCTAssertEqual(sides.gap, 12793.5, accuracy: 0.01)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "علي"), 40, accuracy: 0.01)
    }

    // MARK: the rules the card depends on

    /// The typed gas figure is gone, and a document that still carries one must not count it:
    /// not in the equal pool, not as an expense. Gas reaches the men through the cylinder.
    func testAStoredManualGasFigureNeverCounts() throws {
        let d = try doc("""
        {"per":3,"gas":150,"cash0":0,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}]}
        """)
        XCTAssertEqual(BalanceEngine.accounts(d).rate, 0, accuracy: 0.001,
                       "nothing equal to share: no incidentals, and gas is not a pool")
        XCTAssertEqual(FinanceEngine.cash(d), 0, accuracy: 0.001, "and it never leaves the drawer")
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

    /// The equal share is handed out in whole piastres, the odd one on the last officer, so the
    /// shares are the pool to the piastre and a printed statement cannot miss it.
    func testTheEqualShareIsHandedOutInWholePiastresWithTheOddOneLast() throws {
        let d = try doc("""
        {"per":3,
         "buys":[{"id":"b1","item":"صابون","unit":"قطعه","qty":1,"total":100,"paid":100,
                  "k":"m","p":3,"d":"2026-12-02"}],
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

    /// «موزّع على الوجبات» follows the meals that consumed it: 100 of waste over six
    /// eater-meals, three each for two men and none for the third, is 50, 50 and 0. Splitting
    /// it equally would charge the man who ate nothing.
    func testDistributedWasteFollowsTheMealsThatAteIt() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
         "waste":[{"item":"أرز","qty":1,"src":"b","v":100,"mode":"d","p":3,"unit":"كيلو"}],
         "meals":[{"date":"2026-12-01","name":"م1","total":60,"eaters":["o1"]},
                  {"date":"2026-12-02","name":"م2","total":60,"eaters":["o1"]},
                  {"date":"2026-12-03","name":"م3","total":60,"eaters":["o1"]},
                  {"date":"2026-12-04","name":"م4","total":60,"eaters":["o2"]},
                  {"date":"2026-12-05","name":"م5","total":60,"eaters":["o2"]},
                  {"date":"2026-12-06","name":"م6","total":60,"eaters":["o2"]}]}
        """)
        let a = BalanceEngine.accounts(d)
        let byID: [String: AccountRow] = Dictionary(uniqueKeysWithValues: a.rows.map { ($0.officerID, $0) })
        XCTAssertEqual(byID["o1"]?.nc ?? -1, 50, accuracy: 0.01, "three of the six eater-meals")
        XCTAssertEqual(byID["o2"]?.nc ?? -1, 50, accuracy: 0.01, "the other three")
        XCTAssertEqual(byID["o3"]?.nc ?? -1, 0, accuracy: 0.01, "he ate nothing, so no waste lands on him")
        XCTAssertEqual(a.rows.reduce(0.0) { $0 + $1.nc }, 100, accuracy: 0.0001,
                       "and the shares are the waste itself, to the piastre")
    }

    /// The subsidy share is whole piastres too: 400 of supported meals over three officers is
    /// 133.33, 133.33 and 133.34, and the three add up to the 400 that was spent.
    func testTheSubsidyShareIsHandedOutInWholePiastres() throws {
        let d = try doc("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
         "meals":[{"date":"2026-12-15","name":"غدا مدعوم","total":400,"sub":true,"eaters":["o1","o2"]}]}
        """)
        let a = BalanceEngine.accounts(d)
        let subs = a.rows.map { $0.share - $0.nc }
        XCTAssertEqual(subs.count, 3)
        XCTAssertEqual(subs[0], 133.33, accuracy: 0.001)
        XCTAssertEqual(subs[1], 133.33, accuracy: 0.001)
        XCTAssertEqual(subs[2], 133.34, accuracy: 0.001, "the odd piastre goes to the last officer")
        XCTAssertEqual(subs.reduce(0.0) { $0 + $1 }, 400, accuracy: 0.0001,
                       "and the three shares are the whole subsidy")
    }

    /// The day close and the closing screen must put the odd piastre on the same man. Both
    /// hand a share out in whole piastres with the remainder on the last name in their list,
    /// and the day close's list ends with the last officer on the roll.
    func testTheOddPiastreLandsOnTheLastOfficerInTheDayCloseAndTheMonthClose() throws {
        let d = try doc("""
        {"per":3,
         "buys":[{"id":"b1","item":"صابون","unit":"قطعه","qty":1,"total":100,"paid":100,
                  "k":"m","p":3,"d":"2026-12-02"}],
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}]}
        """)
        let a = BalanceEngine.accounts(d)
        let lastOfficer = try XCTUnwrap(a.rows.last)
        XCTAssertEqual(lastOfficer.nc, 33.34, accuracy: 0.001, "the month close: the odd piastre on him")
        // the day close splits over «الميس» first and then the officers, in the same order
        let names = ["الميس"] + d.officers.map { $0.name }
        let close = BooksEngine.piastreShares(100.50, count: names.count)
        XCTAssertEqual(close.last ?? 0, 25.14, accuracy: 0.001, "the day close: the odd piastres on the last name")
        XCTAssertEqual(names.last, lastOfficer.name, "and that last name is the same officer")
        XCTAssertEqual(close.reduce(0.0) { $0 + $1 }, 100.50, accuracy: 0.0001)
    }

    /// The audit names a custody debt, so the card has to name it too, and the named lines are
    /// the same figures as the «عهد بره الخزنة» row. A debt the audit sees and the screen does
    /// not is a disagreement he cannot settle from the screen.
    func testTheCardNamesTheCustodyTheAuditNames() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "cl":[{"k":"adv","who":"محمود","a":40,"d":"2026-12-14","p":3}],
         "buys":[{"item":"لحمة","unit":"كيلو","qty":2,"total":100,"paid":100,"cu":"سيد","p":3,"d":"2026-12-03"}]}
        """)
        let c = BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        let names = c.custody.map { $0.label }
        XCTAssertTrue(names.contains("سيد"), "the man the mess owes")
        XCTAssertTrue(names.contains("محمود"), "the man holding mess money")
        let owed = try XCTUnwrap(c.custody.first { $0.label == "سيد" })
        XCTAssertEqual(owed.value, -100, accuracy: 0.01, "he paid 100 from his own pocket")
        XCTAssertEqual(c.custody.reduce(0.0) { $0 + $1.value }, -60, accuracy: 0.01,
                       "the named lines are the custody row, to the piastre")
        let custodyLine = try XCTUnwrap(c.liyya.first { $0.label.contains("عهد") })
        XCTAssertEqual(custodyLine.value, -60, accuracy: 0.01)
        let findings = AuditEngine.findings(d, today: "2026-12-15")
        XCTAssertTrue(findings.contains { $0.id == "audit:custody:سيد" },
                      "and the audit names the same man")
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
        // seven asset lines plus the credit side of the officer column: «اللي على الضباط» reads
        // gross, and the men in credit are their own line under it
        XCTAssertEqual(c.liyya.count, 8, "the eight lines ليّا is made of")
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
        let printedRight = c.collected + c.carried - c.wasteLoss - c.freeGuests
        let right = (printedRight * 100).rounded() / 100
        XCTAssertEqual(c.mess, right, accuracy: 0.0001, "the sentence the card prints has to be true")
        XCTAssertTrue(c.balances)
    }

    /// The card's officer line carries his whole balance, before his أساسي comes off, and it has to:
    /// the fee he paid is standing on the sources side of the same card, so a line net of it would
    /// count the fee once and leave the card out by its amount. This book balances, and it balances
    /// on that line — the fee is one source and one part of what he owes, never a number missing from
    /// both sides. The figure الرئيسية shows answers a different question: what is still to collect
    /// from him now that the prepayment is in.
    func testTheOfficerLineIsBeforeTheFeeAndTheCardBalancesOnIt() throws {
        let d = try doc("""
        {"per":3,"cash0":0,"fee":750,
         "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-01"}],
         "buys":[{"item":"لحمة","unit":"كيلو","qty":1,"total":350,"paid":350,"who":"مورد","p":3,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,"eaters":["o1"],
                   "ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first)
        XCTAssertEqual(row.balance, 350, accuracy: 0.01, "what he consumed")
        XCTAssertEqual(row.standing, -400, accuracy: 0.01, "less the 750 he paid in")
        let c = BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        XCTAssertEqual(c.collected, 750, accuracy: 0.01, "his fee is a source")
        let line = try XCTUnwrap(c.liyya.first { $0.label.contains("اللي على الضباط") })
        XCTAssertEqual(line.value, 350, accuracy: 0.01, "and his whole balance is the asset")
        XCTAssertTrue(line.label.contains("قبل أساسي الميس"), "the label says which figure: \(line.label)")
        XCTAssertEqual(c.mess, 750, accuracy: 0.01)
        XCTAssertEqual(c.mineTotal, 750, accuracy: 0.01, "أساسي الميس 750 + المرحّل 0")
        XCTAssertTrue(c.balances, "the card closes on those figures: \(c.difference)")
        XCTAssertEqual(BalanceEngine.accounts(d).rows.reduce(0.0) { $0 + max(0, $1.standing) }, 0,
                       accuracy: 0.01, "and الرئيسية says nothing is left to collect from him")
    }

    /// A man who has left can still owe money, and his debt is an asset — but a line that says
    /// «اللي على الضباط» has to mean the men on the roll, so his has its own name.
    func testADepartedMansDebtHasItsOwnLineAndIsNotInsideTheOfficersOne() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "offGone":[{"name":"سيد","how":"debt","a":75,"per":3}]}
        """)
        let c = BalanceEngine.closingCard(d, stockValue: 0, counted: nil)
        let officers = try XCTUnwrap(c.liyya.first { $0.label.contains("اللي على الضباط") })
        XCTAssertEqual(officers.value, 0, accuracy: 0.01, "nobody on the roll owes anything here")
        let departed = try XCTUnwrap(c.liyya.first { $0.label.contains("ضابط مشي") })
        XCTAssertEqual(departed.value, 75, accuracy: 0.01)
        XCTAssertEqual(c.liyyaTotal, 75, accuracy: 0.01, "and his debt is still on ليّا")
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

    /// بند ٢٨: مخزون بـ ٦٠٠ على الحساب. الموجود ٦٠٠، وعليه للمورد ٦٠٠، ومفيش كاش ولا حد عليه ولا حاجة
    /// دخلت الميس. الطرفين متساويين وحق الميس صفر، لأن البضاعة كلها متغطية بالدين.
    func testOpeningGapCountsTheSupplierDebt() {
        let gap = OpeningMath.gap(exists: 600, onPeople: 0, lost: 0, intoMays: 0, supplierDebt: 600)
        XCTAssertEqual(gap, 0, accuracy: 0.01, "stock on credit is matched by the supplier debt")
        // ونفس الحالة من غير ما يكتب الدين: الفرق بيطلع بقيمة الدين بالظبط، وده اللي بيقوله للراجل
        // إن فيه حاجة ناقصة، وهي «مدين لمين».
        let forgotten = OpeningMath.gap(exists: 600, onPeople: 0, lost: 0, intoMays: 0, supplierDebt: 0)
        XCTAssertEqual(forgotten, 600, accuracy: 0.01)
        // ومخزون اتشترى بكاش الميس: ٦٠٠ دخلت الميس واتصرفت على البضاعة، فالموجود ٦٠٠ واللي دخل
        // الميس ٦٠٠، والفرق صفر من غير أي دين.
        let paid = OpeningMath.gap(exists: 600, onPeople: 0, lost: 0, intoMays: 600, supplierDebt: 0)
        XCTAssertEqual(paid, 0, accuracy: 0.01, "stock paid for from the Mays's own money")
    }
}
