import XCTest
@testable import Sufra

/// The 44 items, batch 2: the rest of the engine-level items.
///
/// Same rule as batch 1: every fixture is a whole document written the way the app writes it, and
/// the assertion is read off the engine the screen reads. Two of these are expected to be red
/// against the current code, and each one says so at the top of its own doc comment:
/// item 6 (المراقبة is silent about a man who owes his whole أساسي and has not eaten) and
/// item 41 (a supplier the mess has overpaid has no line on the card). Both are decided and both are
/// fixed: he ruled that المراقبة names the man, and the card carries the credit.
final class Items44Batch2Tests: XCTestCase {

    private let today = "2026-12-31"

    // MARK: - fixtures

    /// item 1: dep 40 of req 100, one 300 meal eaten alone, no payments.
    private let oneMan40of100 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":100,
     "officers":[{"id":"o1","name":"محمود","dep":40,"req":100}],
     "deps":[{"o":"o1","a":40,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":3,"total":300,"paid":300,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":300,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3}], "p":1}]}
    """

    /// item 5: his 750 is in the drawer and he has eaten nothing.
    private let feeOnly750 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}]}
    """

    /// item 6: req 100, no `dep` on the row and no deposit row, and nothing eaten.
    private let noDeposit100 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":100,
     "officers":[{"id":"o1","name":"محمود","req":100}]}
    """

    /// item 25: req 100, one deposit row of 100, and no `dep` on the row.
    private let oneDepositRow100 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":100,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}]}
    """

    /// items 11, 24 and 38: أحمد holds 100 of the mess's money.
    private let custody100 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "cl":[{"id":"c1","k":"adv","who":"أحمد","a":100,"d":"2026-12-05","p":1,"sg":"2026-12-05"}]}
    """

    /// items 22, 29, 34, 35, 37: أساسي 750 paid, 350 eaten, nothing carried.
    private let fee750Ate350 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":3.5,"total":350,"paid":350,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1}]}
    """

    /// item 13: one man in credit 400 and one owing 200.
    private let creditAndDue = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750},
                 {"id":"o2","name":"سيد","req":0}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":5.5,"total":550,"paid":550,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1},
              {"id":"m2","date":"2026-12-15","t":"l","name":"غدا","total":200,"eaters":["o2"],
               "ings":[{"n":"أرز","s":"b","use":2}], "p":1}]}
    """

    /// item 14: a cylinder at 50 of its 100, and a 300 meal that took the other 50.
    private let gasMeal = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "officers":[{"id":"o1","name":"محمود","req":0}],
     "gasCylinders":[{"id":"c1","closed":false,"waiting":false,"costCents":10000,"remainingCents":5000}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":300,"eaters":["o1"],
               "gasCylinder":"c1","gasCents":5000,"gasShares":[{"id":"o1","cents":5000}], "p":1}]}
    """

    /// item 18: خالد paid 100 for a purchase out of his own custody.
    private let buyFromCustody = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":1,"total":100,"paid":100,"cu":"خالد","p":1,"d":"2026-12-05"}]}
    """

    /// item 31: a 100 supported meal over two officers.
    private let subsidy100 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "officers":[{"id":"o1","name":"محمود","req":0},{"id":"o2","name":"سيد","req":0}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":100,"sub":true,
               "eaters":["o1","o2"], "p":1}]}
    """

    /// item 41: 1000 of stock on credit, and the mess paid him 1400.
    private let overpaidSupplier = """
    {"per":1, "perStart":"2026-12-01", "cash0":1400, "ob":1400, "fee":0,
     "buys":[{"id":"b1","item":"لحمة","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"اللحوم","p":1,"d":"2026-12-03"}],
     "sp":[{"id":"s1","who":"اللحوم","a":1400,"d":"2026-12-10","p":1,"why":"سداد لـ اللحوم"}]}
    """

    /// item 42: 1000 on credit, then the 1000 paid.
    private let supplierPaidInFull = """
    {"per":1, "perStart":"2026-12-01", "cash0":1000, "ob":1000, "fee":0,
     "buys":[{"id":"b1","item":"لحمة","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"اللحوم","p":1,"d":"2026-12-03"}],
     "sp":[{"id":"s1","who":"اللحوم","a":1000,"d":"2026-12-10","p":1,"why":"سداد لـ اللحوم"}]}
    """

    /// item 43: 1000 on credit, 400 of it paid, and the purchase deleted from under the payment.
    private let supplierPaidPart = """
    {"per":1, "perStart":"2026-12-01", "cash0":400, "ob":400, "fee":0,
     "buys":[{"id":"b1","item":"لحمة","unit":"كيلو","qty":1,"total":1000,"paid":0,"who":"اللحوم","p":1,"d":"2026-12-03"}],
     "sp":[{"id":"s1","who":"اللحوم","a":400,"d":"2026-12-10","p":1,"why":"سداد لـ اللحوم"}]}
    """

    /// item 44: a purchase booked in the month that closed (period 0), and today is period 1.
    private let buyFromClosedMonth = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":0,
     "buys":[{"id":"b0","item":"أرز","unit":"كيلو","qty":1,"total":600,"paid":600,"p":0,"d":"2026-11-20"}]}
    """

    // MARK: - plumbing

    private func raw(_ json: String) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try XCTUnwrap(object as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self,
                                 from: JSONSerialization.data(withJSONObject: raw))
    }

    private func doc(_ json: String) throws -> BattalionData { try doc(try raw(json)) }

    private func card(_ d: BattalionData) -> (gap: Double, difference: Double) {
        let stock = StockEngine.compute(d).totalValue
        let sides = BalanceEngine.sides(d, stockValue: stock, counted: nil)
        let closing = BalanceEngine.closingCard(d, stockValue: stock, counted: nil)
        return (sides.gap, closing.difference)
    }

    /// The document with custody rows appended, the way a screen's save writes them.
    private func withCustody(_ rawJSON: [String: Any], _ rows: [[String: Any]]) throws -> BattalionData {
        var out = rawJSON
        out["cl"] = (out["cl"] as? [[String: Any]] ?? []) + rows
        return try doc(out)
    }

    /// A settle confirmed on the sheet and then paid, with the app's own two writes.
    private func recordAndPay(_ rawJSON: [String: Any], officer: String, id: String = "s1")
        throws -> (raw: [String: Any], doc: BattalionData) {
        let before = try doc(rawJSON)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first { $0.officerID == officer })
        let officerRow = try XCTUnwrap(before.officers.first { $0.id == officer })
        let line = SettleEngine.line(officerID: officer, name: row.name, balance: row.balance,
                                     feePaid: row.feePaid,
                                     feeRequired: RosterEngine.required(before, officerRow),
                                     periodStart: before.perStart, today: today)
        let record = SettleEngine.record(
            line, date: today,
            why: SettleEngine.reason(name: row.name,
                                     direction: line.net > 0.005 ? SettleEngine.Direction.incoming
                                                                 : SettleEngine.Direction.outgoing),
            id: id, at: 1000)
        let recorded = try XCTUnwrap(SettleEngine.recorded(rawJSON, row: record))
        let paid = try XCTUnwrap(SettleEngine.markedPaid(recorded, settleID: id))
        return (paid, try doc(paid))
    }

    /// The document with a settled man's row put back on the roll, the row the account screens draw.
    private func withRowBack(_ rawJSON: [String: Any], settleID: String = "s1") throws -> [String: Any] {
        var out = rawJSON
        let rows = out["settle"] as? [[String: Any]] ?? []
        let record = try XCTUnwrap(rows.first { ($0["id"] as? String) == settleID })
        let snapshot = try XCTUnwrap(record["row"] as? [String: Any])
        var officers = out["officers"] as? [[String: Any]] ?? []
        officers.append(snapshot)
        out["officers"] = officers
        return out
    }

    // MARK: - 1

    /// 1 | الحساب، الضباط and التصفية print one figure for the same man: dep 40, req 100, a 300 meal
    /// eaten alone, no payments — all three say he pays 260.
    func testItem01TheAccountsTheRosterAndTheSettlePrintOneFigure() throws {
        let d = try doc(oneMan40of100)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.balance, 300, accuracy: 0.001, "his food, and nothing else")
        XCTAssertEqual(row.feePaid, 40, accuracy: 0.001)

        let roster = try XCTUnwrap(RosterEngine.rows(d, today: today).first { $0.id == "o1" })
        let settle = SettleEngine.line(officerID: "o1", name: row.name, balance: row.balance,
                                       feePaid: row.feePaid, feeRequired: 100,
                                       periodStart: d.perStart, today: today)

        XCTAssertEqual(row.standing, 260, accuracy: 0.001, "الحساب: يدفع 260")
        XCTAssertEqual(roster.owed, row.standing, accuracy: 0.001, "الضباط prints the same figure")
        XCTAssertEqual(settle.net, row.standing, accuracy: 0.001, "and so does التصفية")
        XCTAssertEqual(settle.headline, "يدفع 260")
    }

    // MARK: - 5

    /// 5 | Deleting an officer does not silently take his fee out of the drawer: with 750 in the box
    /// and no meals, the delete is refused and says the money is there.
    func testItem05DeletingAnOfficerCannotTakeHisFeeOutOfTheDrawer() throws {
        let d = try doc(feeOnly750)
        XCTAssertEqual(FinanceEngine.cash(d), 750, accuracy: 0.001)

        let problems = OfficerEngine.deleteProblems(d, officerID: "o1")
        XCTAssertFalse(problems.isEmpty, "the delete is refused")
        XCTAssertTrue(problems.joined(separator: "\n").contains("750"),
                      "and the sentence names the money that would leave the box")

        // and this is the money the refusal is protecting: without his rows the drawer reads 0
        var stripped = try raw(feeOnly750)
        stripped["officers"] = [[String: Any]]()
        stripped["deps"] = [[String: Any]]()
        XCTAssertEqual(FinanceEngine.cash(try doc(stripped)), 0, accuracy: 0.001,
                       "deleting him and his deposit rows would take the 750 out with no movement")
    }

    // MARK: - 6

    /// 6 | An officer with no dep is treated the same on الضباط and المراقبة: req 100, no `dep` field,
    /// no deposit row — both must say 100 short, or both must say nothing.
    ///
    /// EXPECTED RED. الضباط says 100 short (`RosterEngine.shortfall`), and المراقبة says nothing at
    /// all: its finding only fired for a man who had eaten, and its «أساسي الميس ناقص» finding only
    /// counted men who had paid something. He decided it: the roster is right and المراقبة names
    /// him, because that 100 is his أساسي that he has not paid yet.
    func testItem06AManWithNoDepositReadsTheSameOnRosterAndMonitor() throws {
        let d = try doc(noDeposit100)
        let officer = try XCTUnwrap(d.officers.first { $0.id == "o1" })
        let roster = RosterEngine.shortfall(d, officer)
        let monitor = MonitorEngine.depositShort(d, officer)
        XCTAssertEqual(roster, 100, accuracy: 0.001, "الضباط: ناقص 100")
        XCTAssertEqual(monitor, 100, accuracy: 0.001, "المراقبة's own shortfall agrees")

        let findings = MonitorEngine.findings(d, today: today)
        let named = findings.contains { $0.id == "depshort" || $0.id == "depnone:o1" }
        XCTAssertTrue(named, "either المراقبة names the 100 too, or الضباط must stop calling it short")
    }

    // MARK: - 7

    /// 7 | A count under 0.50 off can be closed or allocated: count = expected − 0.30 must not be
    /// answered with «التوزيع مش مظبوط».
    func testItem07ACountUnderHalfAPoundIsNotAllocated() throws {
        let deficit = -0.30
        XCTAssertLessThan(abs(deficit), BalanceEngine.countSlack,
                          "0.30 is under the slack, so the close asks for no allocation")
        XCTAssertGreaterThanOrEqual(abs(-0.50), BalanceEngine.countSlack,
                                    "and half a pound is where it starts asking")
    }

    // MARK: - 8

    /// 8 | السلة restore and حذف نهائي match by name, not position: two rows both named محمود are two
    /// rows, so restoring one leaves the other in the bin.
    func testItem08TheBinTellsTwoRowsWithTheSameNameApart() throws {
        let first: [String: Any] = ["id": "t1", "kind": "officer", "at": 1_000.0,
                                    "row": ["id": "o1", "name": "محمود"]]
        let second: [String: Any] = ["id": "t2", "kind": "officer", "at": 2_000.0,
                                     "row": ["id": "o2", "name": "محمود"]]
        XCTAssertNotEqual(TrashView.key(first), TrashView.key(second),
                          "two rows with one name are still two rows")
        XCTAssertFalse(TrashView.key(first).isEmpty)

        // a row from a build that wrote no id is keyed by what it does have — the instant and the
        // kind — so two rows deleted at different moments are still two rows
        let old1: [String: Any] = ["kind": "officer", "at": 1_000.0]
        let old2: [String: Any] = ["kind": "officer", "at": 2_000.0]
        XCTAssertNotEqual(TrashView.key(old1), TrashView.key(old2))
        XCTAssertEqual(TrashView.key(old1), TrashView.key(["kind": "officer", "at": 1_000.0]))
    }

    // MARK: - 9

    /// 9 | بداية الحساب opens the books so حركة جديدة accepts an entry: the one key the journal reads.
    func testItem09OpeningTheBooksIsTheOneKeyTheJournalReads() throws {
        XCTAssertFalse(BooksEngine.isOpen([:]), "no books at all is a book that never opened")
        XCTAssertFalse(BooksEngine.isOpen(["books": ["open": false]]))
        XCTAssertTrue(BooksEngine.isOpen(["books": ["open": true]]),
                      "what «افتح الحساب» writes is what حركة جديدة reads")
        XCTAssertTrue(BooksEngine.isOpen(["books": ["opened": true]]),
                      "and a book an older build opened still counts as open")
    }

    // MARK: - 11

    /// 11 | التسليم moves the custody: A hands his 100 to B, so A reads 0, B reads 100, and what is
    /// out of the drawer is unchanged.
    func testItem11TheHandoverMovesTheCustodyAndNothingElse() throws {
        let start = try raw(custody100)
        let before = try doc(start)
        XCTAssertEqual(BalanceEngine.custodyBalance(before, "أحمد"), 100, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.custodyHeld(before), 100, accuracy: 0.001)

        let rows = HandoverEngine.movements(from: "أحمد", to: "باسم", given: 100,
                                            day: "2026-12-10", period: 1)
        XCTAssertEqual(rows.count, 1, "one movement, not one per side")
        XCTAssertEqual(rows.first?["k"] as? String, "tr")

        let after = try withCustody(start, rows)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "أحمد"), 0, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "باسم"), 100, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.custodyHeld(after), 100, accuracy: 0.001,
                       "عهد بره الخزنة is the same money, in another hand")
    }

    // MARK: - 13

    /// 13 | اللي على الضباط means one figure on الرئيسية and التحصيل, and the card that prints the
    /// gross one says so in its label.
    func testItem13TheOfficersOwedFigureAgreesOrIsLabelledDifferently() throws {
        let d = try doc(creditAndDue)
        let rows = BalanceEngine.accounts(d).rows
        let standingDue = rows.reduce(0.0) { $0 + max(0, $1.standing) }
        XCTAssertEqual(standingDue, 200, accuracy: 0.001, "only the man who owes counts")

        let home = HomeEngine.snapshot(d, today: today, raw: try raw(creditAndDue))
        XCTAssertEqual(home.owedByOfficers, standingDue, accuracy: 0.001,
                       "الرئيسية and التحصيل work the same column out")

        // التقفيل prints the gross figure on purpose, and its label says which figure it is
        let card = BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        let officerLine = try XCTUnwrap(card.liyya.first { $0.label.contains("قبل أساسي الميس") })
        XCTAssertEqual(officerLine.value, 550, accuracy: 0.001, "350 + 200, before the fees")
        XCTAssertNil(card.liyya.first { $0.label == "اللي على الضباط" },
                     "a line with that word alone would read as the same figure as الرئيسية")
    }

    // MARK: - 14

    /// 14 | A meal's gas can be taken off: the cylinder gets its 50 back and the man's share is 0.
    func testItem14AMealsGasGoesBackToItsCylinder() throws {
        let start = try raw(gasMeal)
        let before = try doc(start)
        XCTAssertEqual(BalanceEngine.gasBalance(before), 50, accuracy: 0.001, "half the cylinder is left")
        let meal = try XCTUnwrap(before.meals.first)
        XCTAssertEqual(BalanceEngine.gasShare(meal, "o1"), 50, accuracy: 0.001)

        let reversed = try XCTUnwrap(MealEdit.gasReversed(start, mealID: "m1"))
        let after = try doc(reversed)
        XCTAssertEqual(BalanceEngine.gasBalance(after), 100, accuracy: 0.001,
                       "the 50 the meal took is back in the cylinder")
        let his = try XCTUnwrap(BalanceEngine.accounts(after).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(his.gas, 0, accuracy: 0.001, "and his share of the gas is nothing")
        XCTAssertEqual(BalanceEngine.gasShare(try XCTUnwrap(after.meals.first), "o1"), 0,
                       accuracy: 0.001)
    }

    // MARK: - 15

    /// 15 | Payment rows keep the man's name after he leaves the roll: the row carries the name it was
    /// written with, so آخر الدفعات does not read «ضابط مش في القايمة».
    func testItem15APaymentKeepsHisNameAfterHeLeaves() throws {
        let row = SettleEngine.paymentRow(officerID: "o1", name: "محمود", amount: 100,
                                          date: "2026-12-10", receivedBy: "الخزنة", id: "p1")
        let payment = try JSONDecoder().decode(Payment.self,
                                               from: JSONSerialization.data(withJSONObject: row))
        XCTAssertEqual(payment.officerName, "محمود")

        let withoutHim = try doc("""
        {"per":1, "cash0":0, "ob":0, "pays":[{"id":"p1","o":"o1","n":"محمود","a":100,"d":"2026-12-10"}]}
        """)
        XCTAssertEqual(FinanceEngine.payName(withoutHim, payment), "محمود",
                       "his name survives his row leaving الضباط")

        let anonymous = try JSONDecoder().decode(Payment.self, from: JSONSerialization.data(
            withJSONObject: ["id": "p2", "o": "gone", "a": 100.0, "d": "2026-12-10"]))
        XCTAssertEqual(FinanceEngine.payName(withoutHim, anonymous), "ضابط مش في القايمة",
                       "and a row with no name and no man is the only case that says so")
    }

    // MARK: - 17

    /// 17 | مراجعة الأرقام lists each finding once: as many rows as findings, no id twice.
    func testItem17TheReviewListsEachFindingOnce() throws {
        let d = try doc("""
        {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":100,
         "officers":[{"id":"o1","name":"محمود","req":100},{"id":"o2","name":"سيد","req":100}],
         "gasCylinders":[{"id":"c1","closed":true,"waiting":false,"costCents":10000,"remainingCents":3000}],
         "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":0,"eaters":["o1"],"p":1},
                  {"id":"m2","date":"2026-12-14","t":"l","name":"غدا","total":0,"eaters":["o1"],"p":1}]}
        """)
        let findings = MonitorEngine.findings(d, today: today)
        XCTAssertGreaterThan(findings.count, 1, "this book has more than one thing to say")
        XCTAssertEqual(Set(findings.map { $0.id }).count, findings.count,
                       "every finding has its own row")
    }

    // MARK: - 18

    /// 18 | الموردين shows the man who paid for a purchase from his own pocket: 100 out of خالد's
    /// custody reads −100, the same figure التقفيل prints.
    func testItem18AManWhoPaidFromHisOwnPocketShowsAsOwingHim() throws {
        let d = try doc(buyFromCustody)
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "خالد"), -100, accuracy: 0.001,
                       "he spent 100 of the mess's money that never passed through his hand")
        XCTAssertTrue(BalanceEngine.custodyNames(d).contains("خالد"),
                      "a man with no custody row of his own is still a name on the card")
        let line = try XCTUnwrap(BalanceEngine.custodyByPerson(d).first { $0.label == "خالد" })
        XCTAssertEqual(line.value, -100, accuracy: 0.001)
        let card = BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        XCTAssertEqual(card.custody.first { $0.label == "خالد" }?.value ?? 0, -100, accuracy: 0.001,
                       "التقفيل names the same figure")
    }

    // MARK: - 19

    /// 19 | A meal edit cannot reopen a closed cylinder while another is active: giving the money back
    /// to the finished one leaves it finished.
    func testItem19AMealEditCannotReopenAClosedCylinderWhileAnotherIsActive() throws {
        let start = try raw("""
        {"per":1, "cash0":0, "ob":0,
         "gasCylinders":[{"id":"cA","closed":true,"waiting":false,"costCents":10000,"remainingCents":0},
                         {"id":"cB","closed":false,"waiting":false,"costCents":10000,"remainingCents":5000}],
         "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":300,"eaters":["o1"],"p":1}]}
        """)
        var mealRow = try XCTUnwrap((start["meals"] as? [[String: Any]])?.first)
        mealRow["gasCents"] = 0
        let after = try doc(try XCTUnwrap(MealEdit.applied(start, row: mealRow, cylinderID: "cA", gasDelta: -5000)))
        let a = try XCTUnwrap(after.gasCylinders.first { $0.id == "cA" })
        XCTAssertTrue(a.closed, "A stays finished while B is the cylinder in use")
        XCTAssertEqual(a.remainingCents, 5000, accuracy: 0.001, "but the money is back in it")
        XCTAssertEqual(GasSource.active(after)?.id, "cB", "and only B is drawing")
    }

    // MARK: - 22

    /// 22 | التحصيل does not ask a man in credit for money: fee 750, ate 350, so «كامل» fills 0 and
    /// «املا الكل» leaves him out.
    func testItem22CollectionNeverAsksAManInCredit() throws {
        let d = try doc(fee750Ate350)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.standing, -400, accuracy: 0.001, "his row says له 400")
        XCTAssertEqual(max(0, row.standing), 0, "«كامل» fills his box with 0")
        XCTAssertTrue(BalanceEngine.accounts(d).rows.filter { $0.standing > 0.005 }.isEmpty,
                      "«املا الكل» leaves him out")
        let home = HomeEngine.snapshot(d, today: today, raw: try raw(fee750Ate350))
        XCTAssertEqual(home.owedByOfficers, 0, accuracy: 0.001, "and the total asked for is 0")
    }

    // MARK: - 24

    /// 24 | Neither handover screen counts the shortfall twice: 100 in his hand, 60 handed back, so 40
    /// is in his hand and عهد بره الخزنة is 40 — not 80.
    func testItem24TheHandoverDoesNotCountTheShortfallTwice() throws {
        let start = try raw(custody100)
        let note = HandoverEngine.shortfallNote(expected: 100, given: 60, reason: "")
        let rows = HandoverEngine.movements(from: "أحمد", to: "الخزنة", given: 60,
                                           day: "2026-12-10", period: 1, shortfallNote: note)
        XCTAssertEqual(rows.count, 1, "the shortfall is written on the movement, not as a second row")

        let before = try doc(start)
        let after = try withCustody(start, rows)
        XCTAssertEqual(BalanceEngine.custodyBalance(after, "أحمد"), 40, accuracy: 0.001,
                       "what he did not hand over is still in his hand")
        XCTAssertEqual(BalanceEngine.custodyHeld(after), 40, accuracy: 0.001, "عهد بره الخزنة is 40")
        XCTAssertEqual(FinanceEngine.cash(after) - FinanceEngine.cash(before), 60, accuracy: 0.001,
                       "and 60 came back to the drawer")
    }

    // MARK: - 25

    /// 25 | الضباط uses one figure for the shortfall and دفع: req 100, one deposit row of 100 and no
    /// `dep` field, so there is no «ناقص 100» beside «دفع 100».
    func testItem25TheRosterDoesNotShowAShortfallBesideTheSameMoneyPaid() throws {
        let d = try doc(oneDepositRow100)
        let officer = try XCTUnwrap(d.officers.first { $0.id == "o1" })
        XCTAssertEqual(FinanceEngine.feePaid(d, officer), 100, accuracy: 0.001, "دفع 100")
        XCTAssertEqual(RosterEngine.shortfall(d, officer), 0, accuracy: 0.001, "and ناقص 0")
        let row = try XCTUnwrap(RosterEngine.rows(d, today: today).first { $0.id == "o1" })
        XCTAssertEqual(row.paid, 100, accuracy: 0.001)
        XCTAssertEqual(row.shortfall, 0, accuracy: 0.001)
        XCTAssertNil(MonitorEngine.findings(d, today: today).first { $0.id == "depshort" },
                     "المراقبة has nothing to say about a fee that was paid in full")
    }

    // MARK: - 26

    /// 26 | An unpaid settle can be cancelled: the record goes and the drawer never moved.
    func testItem26AnUnpaidSettleCanBeCancelled() throws {
        let start = try raw(fee750Ate350)
        let before = try doc(start)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first { $0.officerID == "o1" })
        let line = SettleEngine.line(officerID: "o1", name: row.name, balance: row.balance,
                                     feePaid: row.feePaid, feeRequired: 750,
                                     periodStart: before.perStart, today: today)
        let record = SettleEngine.record(line, date: today,
                                         why: SettleEngine.reason(name: row.name, direction: SettleEngine.Direction.outgoing),
                                         id: "s1", at: 1000)
        let recorded = try XCTUnwrap(SettleEngine.recorded(start, row: record))
        XCTAssertEqual(FinanceEngine.cash(try doc(recorded)), FinanceEngine.cash(before),
                       accuracy: 0.001, "recording a settle moves nothing")

        let cancelled = try XCTUnwrap(SettleEngine.cancelled(recorded, settleID: "s1"))
        let after = try doc(cancelled)
        XCTAssertTrue(after.settles.isEmpty, "the settle is gone")
        XCTAssertEqual(FinanceEngine.cash(after), FinanceEngine.cash(before), accuracy: 0.001)

        // a paid one cannot be cancelled: its money already moved
        let (paidRaw, _) = try recordAndPay(start, officer: "o1")
        XCTAssertNil(SettleEngine.cancelled(paidRaw, settleID: "s1"))
    }

    // MARK: - 27

    /// 27 | At most one gas cylinder is active, through the paths that can make a second one live: a
    /// second cylinder bought, one parked, one stranded reopened, and a gas reversal.
    func testItem27AtMostOneCylinderIsActiveThroughEveryPath() throws {
        let two: [String: Any] = ["per": 1, "gasCylinders": [
            ["id": "c1", "closed": false, "waiting": false, "costCents": 10000, "remainingCents": 4000],
            ["id": "c2", "closed": false, "waiting": false, "costCents": 10000, "remainingCents": 10000]
        ]]
        let parked = try XCTUnwrap(GasGuard.parked(two))
        XCTAssertEqual(parked.ids.count, 1, "the extra one is parked, not left drawing")
        XCTAssertEqual(GasSource.active(try doc(parked.doc))?.id, "c1")
        XCTAssertEqual(GasSource.waiting(try doc(parked.doc)).count, 1,
                       "and it keeps its whole value while it waits")

        // a stranded cylinder reopened while another is in use waits its turn
        let reopened = try doc(try XCTUnwrap(MealEdit.gasGivenBack(two, cylinderID: "c1", cents: 1000)))
        let c1 = try XCTUnwrap(reopened.gasCylinders.first { $0.id == "c1" })
        XCTAssertFalse(c1.closed, "its value is an asset again")
        XCTAssertTrue(c1.waiting, "but it waits while c2 is the cylinder in use")
        XCTAssertEqual(GasSource.active(reopened)?.id, "c2")

        // and a document with nothing live is refused with a way out, not saved
        let none: [String: Any] = ["per": 1, "gasCylinders": [
            ["id": "c1", "closed": true, "waiting": false, "costCents": 10000, "remainingCents": 0]
        ]]
        XCTAssertFalse(GasGuard.unsettled(none).isEmpty,
                       "the refusal names the screen that starts a cylinder")
    }

    // MARK: - 29

    /// 29 | الحساب's جدول columns add to its own الصافي: أكل 350, مدفوع 750, so the مدفوع column reads
    /// 750 and the الصافي is −400, the same figure the card prints.
    func testItem29TheTablesColumnsReachItsOwnNet() throws {
        let d = try doc(fee750Ate350)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.own, 350, accuracy: 0.001)
        XCTAssertEqual(row.paid + row.feePaid - row.takenBack, 750, accuracy: 0.001,
                       "the مدفوع column: the fee he paid, and nothing taken back yet")
        XCTAssertEqual(row.standing, -400, accuracy: 0.001, "الصافي: ياخد 400")
        XCTAssertEqual(row.total - (row.paid + row.feePaid - row.takenBack), row.standing,
                       accuracy: 0.001, "and the columns land on the figure in the last column")
    }

    // MARK: - 31

    /// 31 | صفحة الضابط's printed breakdown reaches its own number: a 100 supported-meal share is part
    /// of the balance, not a note under it.
    func testItem31TheOfficerPagesBreakdownReachesItsNumber() throws {
        let d = try doc(subsidy100)
        let page = try XCTUnwrap(OfficerEngine.page(d, officerID: "o1"))
        XCTAssertEqual(page.subsidy, 50, accuracy: 0.001, "his half of the 100 supported meal")
        XCTAssertEqual(page.balance, 50, accuracy: 0.001)
        XCTAssertEqual(OfficerEngine.breakdownTotal(page), page.balance, accuracy: 0.001,
                       "the parts sum to the figure at the top, they do not stop short by it")
    }

    // MARK: - 34

    /// 34 | The settle's movement cannot be deleted while the man stays closed: the row is the
    /// settle's own (its id says so), and deleting it would drop the drawer by 400 with the sheet
    /// still saying «اتدفع».
    func testItem34TheSettlesMovementIsNotAnOrdinaryPayment() throws {
        let (paidRaw, paid) = try recordAndPay(try raw(fee750Ate350), officer: "o1")
        let movement = try XCTUnwrap(paid.spends.first { $0.k == "settle" })
        XCTAssertEqual(movement.id, SettleEngine.movementID("s1"))
        XCTAssertTrue(movement.id.hasPrefix(SettleEngine.movementPrefix),
                      "the id is what tells the list this row is not a payment")

        // what the guard prevents: the drawer drops and he stays closed
        var stripped = paidRaw
        stripped["sp"] = [[String: Any]]()
        let withoutMovement = try doc(stripped)
        XCTAssertEqual(FinanceEngine.cash(withoutMovement) - FinanceEngine.cash(paid), 400,
                       accuracy: 0.001, "the drawer would go back up by 400")
        XCTAssertEqual(SettleEngine.settle(withoutMovement, officerID: "o1")?.paid, true,
                       "and التصفية would still say اتدفع")
    }

    // MARK: - 35

    /// 35 | Anything recorded for a settled man after «اتدفع» is not lost: a 500 meal is refused
    /// outright, which is the app's answer to the item.
    func testItem35ASettledManTakesNoNewFood() throws {
        let (paidRaw, paid) = try recordAndPay(try raw(fee750Ate350), officer: "o1")
        let shown = try doc(try withRowBack(paidRaw))
        let why = try XCTUnwrap(SettleEngine.settledProblem(shown, officerID: "o1"))
        XCTAssertTrue(why.contains("اتصفّى"), "the refusal says his account is closed")
        XCTAssertEqual(SettleEngine.liveNet(paid, officerID: "o1"), nil,
                       "and there is no account left to charge")
    }

    // MARK: - 37

    /// 37 | The delete-refusal sentence names the same figure and direction as الحساب: fee 750, ate
    /// 350, so it says «حسابه 400 جنيه له», not «حسابه 350 عليه».
    func testItem37TheDeleteRefusalNamesTheAccountsFigure() throws {
        let d = try doc(fee750Ate350)
        let sentence = OfficerEngine.moneyProblems(d, officerID: "o1").joined(separator: "\n")
        XCTAssertTrue(sentence.contains("400"), "the figure الحساب prints")
        XCTAssertTrue(sentence.contains("له"), "and the direction: the mess owes him")
        XCTAssertFalse(sentence.contains("350"), "never the gross balance")
    }

    // MARK: - 38

    /// 38 | تسليم does not read its own shortfall back as an old cash shortage: hand 60 of 100 and
    /// «عجز كاش قديم» is 0 while «المفروض في إيده» is 40.
    func testItem38TheHandoverDoesNotInventAnOldShortage() throws {
        let start = try raw(custody100)
        let note = HandoverEngine.shortfallNote(expected: 100, given: 60, reason: "")
        let rows = HandoverEngine.movements(from: "أحمد", to: "الخزنة", given: 60,
                                           day: "2026-12-10", period: 1, shortfallNote: note)
        let after = try withCustody(start, rows)
        XCTAssertEqual(HandoverEngine.cashInHand(after, "أحمد"), 40, accuracy: 0.001,
                       "المفروض في إيده")
        XCTAssertEqual(HandoverEngine.oldShortage(after, "أحمد"), 0, accuracy: 0.001,
                       "the note on the movement is not an old shortage")
    }

    // MARK: - 41

    /// 41 | Overpaying a supplier shows as credit and keeps the card balanced: debt 1000, paid 1400.
    ///
    /// EXPECTED RED on the second half. He is listed with 400 in his favour (`BalanceEngine.debts`
    /// goes negative), but the card has no line for a supplier the mess has overpaid: `recon` and
    /// `sides` both take only `max(0, debt)` as ديون الموردين, so the 400 appears nowhere on the
    /// card and it reads short by exactly 400.
    func testItem41AnOverpaidSupplierIsCreditAndTheCardStaysBalanced() throws {
        let d = try doc(overpaidSupplier)
        XCTAssertEqual(BalanceEngine.debts(d)["اللحوم"] ?? 0, -400, accuracy: 0.001,
                       "he is 400 in credit")
        XCTAssertEqual(card(d).gap, 0, accuracy: 0.001,
                       "the card needs a line for the credit, or it reads short by the 400")
    }

    // MARK: - 42

    /// 42 | The purchases list stops saying آجل once the rest is paid: buy 1000 on credit, pay 1000.
    func testItem42ThePurchaseRowStopsSayingCreditOncePaid() throws {
        let d = try doc(supplierPaidInFull)
        XCTAssertEqual(BalanceEngine.debts(d)["اللحوم"] ?? 0, 0, accuracy: 0.001,
                       "nothing is owed, so the row's آجل line has nothing to print")
        let buy = try XCTUnwrap(d.buys.first)
        XCTAssertEqual(buy.total - buy.paid, 1000, accuracy: 0.001,
                       "the row still stores what was unpaid the day it was saved")
        // which is why the list reads the live debt, not the stored figure
        XCTAssertLessThanOrEqual(BalanceEngine.debts(d)["اللحوم"] ?? 0, 0.005)
    }

    // MARK: - 43

    /// 43 | Deleting a purchase does not strand its payment: buy 1000 on credit, pay 400 — the delete
    /// is refused, because removing the row would leave the 400 with no purchase behind it.
    func testItem43DeletingAPurchaseWouldStrandItsPayment() throws {
        let start = try raw(supplierPaidPart)
        let d = try doc(start)
        XCTAssertEqual(BalanceEngine.debts(d)["اللحوم"] ?? 0, 600, accuracy: 0.001)

        var stripped = start
        stripped["buys"] = [[String: Any]]()
        let withoutBuy = try doc(stripped)
        XCTAssertEqual(BalanceEngine.debts(withoutBuy)["اللحوم"] ?? 0, -400, accuracy: 0.001,
                       "the supplier would drop off every list with 400 in his favour")
        // The strand itself: the 1000 of debt disappears while the 400 paid against it stays, so
        // the mess is left holding a 400 claim on a man it has no purchase with any more. That
        // claim now has its own line on the card (BalanceEngine.swift:598-604), which is why the
        // card's gap no longer opens by it: the two sides still agree at 0, and the money is with
        // the supplier instead of in the drawer. The delete is refused by the screen; this is what
        // it is refusing.
        let sidesWithout = BalanceEngine.sides(withoutBuy,
                                               stockValue: StockEngine.compute(withoutBuy).totalValue,
                                               counted: nil)
        let credit = sidesWithout.sources.first { $0.label.contains("أرصدة لنا عند الموردين") }
        XCTAssertEqual(credit?.value ?? 0, -400, accuracy: 0.001,
                       "the payment the purchase was paying for is left standing on its own")
        XCTAssertEqual(sidesWithout.gap, 0, accuracy: 0.001,
                       "and the two sides still agree, so the card is not the alarm here: the screen is")
    }

    // MARK: - 44

    /// 44 | A purchase from a closed month cannot be deleted and move today's stock: the row is not in
    /// today's drawer at all, but the store counts it, so removing it would move stock and no cash.
    func testItem44AClosedMonthsPurchaseCannotMoveTodaysStock() throws {
        let start = try raw(buyFromClosedMonth)
        let d = try doc(start)
        XCTAssertEqual(FinanceEngine.cash(d), 0, accuracy: 0.001,
                       "a purchase from a closed period is not in today's drawer")
        XCTAssertEqual(StockEngine.compute(d).totalValue, 600, accuracy: 0.001,
                       "but the store counts it")

        var stripped = start
        stripped["buys"] = [[String: Any]]()
        let withoutBuy = try doc(stripped)
        XCTAssertEqual(FinanceEngine.cash(withoutBuy), FinanceEngine.cash(d), accuracy: 0.001,
                       "deleting it would move no cash")
        XCTAssertEqual(StockEngine.compute(d).totalValue - StockEngine.compute(withoutBuy).totalValue,
                       600, accuracy: 0.001, "and would move today's stock by its whole value")
        XCTAssertEqual(card(d).gap - card(withoutBuy).gap, 600, accuracy: 0.001,
                       "which opens the card by the same figure — the delete is refused")
    }
}
