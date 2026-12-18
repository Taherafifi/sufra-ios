import XCTest
@testable import Sufra

/// The 44 items, batch 1: the money-critical engine items — 4, 20, 21, 23, 32, 33, 36, 39.
///
/// Every fixture is a whole battalion document written the way the app writes it: the fee as a
/// `deps` row, the settle under `settle`, its movement under `sp` with `k: "settle"`. The figures
/// are then read off the engines the screens read, so a test that goes red names the item and the
/// screen without anyone having to rebuild the arithmetic by hand.
///
/// Two documents appear more than once, on purpose:
/// - `fee750Ate350` is the owner's own case: أساسي 750, أكل 350, and 400 comes back to him. It is
///   the same month for items 4, 21, 23 and 33; item 32 uses the same month with nothing carried
///   in (`fee750Ate350NoCarry`), because it asks for a drawer that is exactly 0 after the payout.
/// - a man whose settle is paid is taken off the roll by `markedPaid`, so the account screens have
///   no row for him. Where an item asks what a screen prints *after* «اتدفع», the record's own
///   snapshot row is put back (`withRowBack`) — that is the row those screens draw, and it is what
///   a document an older build wrote still carries.
final class Items44Batch1Tests: XCTestCase {

    private let today = "2026-12-31"

    // MARK: - the fixtures

    /// أساسي 750, ate 350. Cash: 350 carried in, a 350 purchase off the drawer, the 750 fee in.
    private let fee750Ate350 = """
    {"per":1, "perStart":"2026-12-01", "cash0":350, "ob":350, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":3.5,"total":350,"paid":350,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1}]}
    """

    /// أساسي 1000, ate 900: he takes 100 back, and the drawer holds 200 of the mess's own money.
    private let fee1000Ate900 = """
    {"per":1, "perStart":"2026-12-01", "cash0":200, "ob":200, "fee":1000,
     "officers":[{"id":"o1","name":"محمود","dep":1000,"req":1000}],
     "deps":[{"o":"o1","a":1000,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":9,"total":900,"paid":900,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":900,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":9}], "p":1}]}
    """

    /// The same month with nothing carried in: the 750 fee and the 350 purchase are the whole of
    /// the drawer, so paying him his 400 leaves it at exactly 0.
    private let fee750Ate350NoCarry = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":3.5,"total":350,"paid":350,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1}]}
    """

    /// The same 750/350 month with a shelf that can take one more 100 meal after the settle is
    /// recorded: 450 bought, 350 of it already eaten.
    private let fee750Ate350RoomForOneMore = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":4.5,"total":450,"paid":450,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1}]}
    """

    /// A man who owes and pays: 500 bought and eaten, no أساسي on him, the drawer emptied by the
    /// purchase and carried in at 500.
    private let owes500 = """
    {"per":1, "perStart":"2026-12-01", "cash0":500, "ob":500, "fee":0,
     "officers":[{"id":"o1","name":"سيد","req":0}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":5,"total":500,"paid":500,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":400,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":4}], "p":1}]}
    """

    /// 400 of the 750 paid, 350 eaten: a man who is short of his أساسي and in credit on his food.
    private let paid400Of750Ate350 = """
    {"per":1, "perStart":"2026-12-01", "cash0":0, "ob":0, "fee":750,
     "officers":[{"id":"o1","name":"محمود","dep":400,"req":750}],
     "deps":[{"o":"o1","a":400,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":3.5,"total":350,"paid":350,"p":1,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-14","t":"l","name":"غدا","total":350,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":3.5}], "p":1}]}
    """

    /// The one more meal that lands after the sheet was confirmed.
    private let oneMoreMeal = """
    {"id":"m2","date":"2026-12-20","t":"d","name":"عشا","total":100,"eaters":["o1"],
     "ings":[{"n":"أرز","s":"b","use":1}], "p":1}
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

    /// The document after the sheet is confirmed and «لسه» is still the answer: the record is
    /// written and no money has moved. The line is the sheet's own, built by `SettleEngine.line`.
    private func recordOnly(_ rawJSON: [String: Any], officer: String,
                            id: String = "s1") throws -> (raw: [String: Any], line: SettleLine) {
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
        return (try XCTUnwrap(SettleEngine.recorded(rawJSON, row: record)), line)
    }

    /// The document after «اتدفع»: `net` nil pays the figure the record carries, a number pays the
    /// figure the caller worked out at the moment of payment, which is what `confirmSettlePaid` does.
    private func recordAndPay(_ rawJSON: [String: Any], officer: String, id: String = "s1",
                              net: Double? = nil) throws -> (raw: [String: Any], doc: BattalionData) {
        let recorded = try recordOnly(rawJSON, officer: officer, id: id).raw
        let paid = try XCTUnwrap(SettleEngine.markedPaid(recorded, settleID: id, net: net))
        return (paid, try doc(paid))
    }

    /// The document with a settled man's row put back on the roll — the row the account screens
    /// draw, kept on the settle record itself because «اتدفع» takes him off الضباط.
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

    /// The two reckonings of التقفيل: ليّا − عليّا against what came in plus what was carried, and
    /// the two sides of the card.
    private func card(_ d: BattalionData) -> (gap: Double, difference: Double) {
        let stock = StockEngine.compute(d).totalValue
        let sides = BalanceEngine.sides(d, stockValue: stock, counted: nil)
        let closing = BalanceEngine.closingCard(d, stockValue: stock, counted: nil)
        return (sides.gap, closing.difference)
    }

    /// The figure the printed statement puts on its «المتبقي» line.
    private func printedBalance(_ blocks: [StatementPaper.Block]) -> String? {
        for block in blocks {
            guard case let .table(table) = block else { continue }
            for row in table.rows {
                guard row.cells.first?.runs.first?.text == "المتبقي" else { continue }
                return row.cells.dropFirst().first?.runs.first?.text
            }
        }
        return nil
    }

    private func movement(_ d: BattalionData) -> Spend? {
        d.spends.first { $0.k == "settle" }
    }

    // MARK: - 4

    /// 4 | A settle paid out closes the account. أساسي 750, ate 350, so the net is −400: the drawer
    /// drops by 400 once and once only, his row reads 0, and there is no second settle to offer.
    func testItem04APaidSettleClosesTheAccountAndMovesTheDrawerOnce() throws {
        let start = try raw(fee750Ate350)
        let before = try doc(start)
        XCTAssertEqual(FinanceEngine.cash(before), 750, accuracy: 0.001, "350 carried + 750 fee − 350 bought")
        XCTAssertEqual(card(before).gap, 0, accuracy: 0.001)

        let (paidRaw, after) = try recordAndPay(start, officer: "o1")
        XCTAssertEqual(FinanceEngine.cash(after), 350, accuracy: 0.001, "the drawer paid him 400, once")
        XCTAssertEqual(movement(after)?.amount ?? 0, 400, accuracy: 0.001)
        XCTAssertEqual(after.spends.filter { $0.k == "settle" }.count, 1)
        XCTAssertEqual(movement(after)?.id ?? "", SettleEngine.movementID("s1"))

        // a second press cannot move the money a second time
        let again = try XCTUnwrap(SettleEngine.markedPaid(paidRaw, settleID: "s1", net: -400))
        let pressedTwice = try doc(again)
        XCTAssertEqual(FinanceEngine.cash(pressedTwice), 350, accuracy: 0.001)
        XCTAssertEqual(pressedTwice.spends.filter { $0.k == "settle" }.count, 1)

        // his row reads 0 on the screens that draw one, and the card says خالص
        XCTAssertFalse(after.officers.contains { $0.id == "o1" }, "«اتدفع» takes him off الضباط")
        let shown = try doc(try withRowBack(paidRaw))
        let row = try XCTUnwrap(BalanceEngine.accounts(shown).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.standing, 0, accuracy: 0.001)
        XCTAssertEqual(OfficerEngine.balanceLabel(row.standing), "حسابك خالص")
        XCTAssertEqual(row.paid + row.feePaid - row.takenBack, row.total, accuracy: 0.001,
                       "the columns reach the total instead of stopping short by the payout")

        // and no second settle can be offered or recorded on him
        XCTAssertEqual(SettleEngine.settle(after, officerID: "o1")?.paid, true)
        XCTAssertNotNil(SettleEngine.settledProblem(shown, officerID: "o1"),
                        "a new meal or payment on him is refused")

        XCTAssertEqual(card(after).gap, 0, accuracy: 0.001)
        XCTAssertEqual(card(after).difference, 0, accuracy: 0.001)
    }

    // MARK: - 20

    /// 20 | Paying a settle leaves the card's gap where it was: أساسي 1000, ate 900, net −100. The
    /// card reads 0 before the press and 0 after it (it used to open by the whole 1000), and the
    /// drawer still holds the mess's own 200 once he is gone.
    func testItem20PayingASettleLeavesTheCardsGapWhereItWas() throws {
        let start = try raw(fee1000Ate900)
        let before = try doc(start)
        XCTAssertEqual(FinanceEngine.cash(before), 300, accuracy: 0.001)
        XCTAssertEqual(card(before).gap, 0, accuracy: 0.001, "the card balances before the payout")
        XCTAssertEqual(card(before).difference, 0, accuracy: 0.001)

        let (paidRaw, after) = try recordAndPay(start, officer: "o1")
        XCTAssertEqual(FinanceEngine.settleTakenBack(after, officerID: "o1"), 100, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(after), 200, accuracy: 0.001, "the drawer keeps the 200")
        XCTAssertEqual(card(after).gap, 0, accuracy: 0.001,
                       "paying the settle must not open the card by the fee")
        XCTAssertEqual(card(after).difference, 0, accuracy: 0.001)

        // and deleting him afterwards moves no cash
        var deleted = paidRaw
        deleted["officers"] = (deleted["officers"] as? [[String: Any]] ?? [])
            .filter { ($0["id"] as? String) != "o1" }
        let afterDelete = try doc(deleted)
        XCTAssertEqual(FinanceEngine.cash(afterDelete), 200, accuracy: 0.001)
        XCTAssertEqual(card(afterDelete).gap, 0, accuracy: 0.001)
    }

    // MARK: - 21

    /// 21 | صفحة الضابط and the printed كشف show what الحساب shows: أساسي 750, ate 350, so all three
    /// say «ياخد 400».
    func testItem21TheOfficerPageAndThePdfPrintWhatTheAccountsPrint() throws {
        let d = try doc(fee750Ate350)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.standing, -400, accuracy: 0.001, "الحساب: ياخد 400")

        let page = try XCTUnwrap(OfficerEngine.page(d, officerID: "o1"))
        XCTAssertEqual(page.balance, -400, accuracy: 0.001, "صفحة الضابط: ياخد 400")
        XCTAssertEqual(OfficerEngine.breakdownTotal(page), page.balance, accuracy: 0.001,
                       "his breakdown reaches the figure at the top of his page")

        let lines = StatementEngine.lines(row)
        XCTAssertEqual(lines.last?.label, "المتبقي له")
        XCTAssertEqual(lines.last?.value ?? 0, 400, accuracy: 0.001)

        let blocks = StatementDocument.blocks(
            doc: d, row: row, name: row.name,
            meta: StatementDocument.Meta(issuer: "مسؤول الميس", issued: "31/12/2026 09:00 م"))
        XCTAssertEqual(printedBalance(blocks), "له 400", "the PDF carries the same figure")
    }

    // MARK: - 23

    /// 23 | The month close does not move his figure: «ياخد 400» on 31 December is «ياخد 400» on
    /// 1 January, carried as his opening balance and nothing else.
    func testItem23TheMonthCloseDoesNotMoveHisFigure() throws {
        let start = try raw(fee750Ate350)
        let before = try doc(start)
        let december = try XCTUnwrap(BalanceEngine.accounts(before).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(december.standing, -400, accuracy: 0.001, "31 December: ياخد 400")

        let folded = try XCTUnwrap(MonthCloseEngine.fold(start, doc: before, today: today, label: "شهر 1"))
        let january = try doc(folded)
        XCTAssertEqual(january.per, 2)
        let row = try XCTUnwrap(BalanceEngine.accounts(january).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.opening, -400, accuracy: 0.001, "carried as he stood")
        XCTAssertEqual(row.standing, -400, accuracy: 0.001, "1 January: still ياخد 400")
        XCTAssertEqual(row.own, 0, accuracy: 0.001, "the month's food is behind him")
        XCTAssertEqual(row.feePaid, 0, accuracy: 0.001, "and the fee is inside المرحّل, not charged twice")
    }

    // MARK: - 32

    /// 32 | Editing a settled officer moves no cash. أساسي 750 paid, so the drawer is 0 after the
    /// payout and التقفيل balances; a save that changes his phone and his المطلوب moves neither,
    /// and writes no second fee row.
    ///
    /// The guard itself (`if !closed` in `AppModel.updateOfficer`) is model code the unit target
    /// cannot reach, so what is pinned here is what the guard is for: the flag it branches on, and
    /// the engines it must leave alone.
    func testItem32EditingASettledOfficerMovesNoCash() throws {
        let start = try raw(fee750Ate350NoCarry)
        let (paidRaw, after) = try recordAndPay(start, officer: "o1")
        XCTAssertEqual(FinanceEngine.cash(after), 0, accuracy: 0.001, "the drawer is 0 after the payout")
        XCTAssertEqual(card(after).gap, 0, accuracy: 0.001, "التقفيل balances after the payout")
        XCTAssertTrue(SettleEngine.closedByPaidSettle(after, officerID: "o1"),
                      "the flag the edit screen branches on")
        XCTAssertFalse(after.officers.contains { $0.id == "o1" },
                       "he is off the roll, so الضباط has no row to edit")

        // the edit's own write, on the row the record kept: name, phone and المطلوب, and nothing
        // about money — a closed account rewrites neither `dep` nor his deposit rows
        let before = try doc(try withRowBack(paidRaw))
        var edited = try withRowBack(paidRaw)
        var officers = edited["officers"] as? [[String: Any]] ?? []
        let seat = try XCTUnwrap(officers.firstIndex { ($0["id"] as? String) == "o1" })
        officers[seat]["ph"] = "01000000000"
        officers[seat]["req"] = 750.0
        edited["officers"] = officers
        let afterEdit = try doc(edited)

        XCTAssertEqual(FinanceEngine.cash(afterEdit), 0, accuracy: 0.001, "changing his phone moved no cash")
        XCTAssertEqual(card(afterEdit).gap, card(before).gap, accuracy: 0.001,
                       "التقفيل reads exactly what it read before the edit")
        XCTAssertEqual(FinanceEngine.depositSum(afterEdit, "o1", cashOnly: true, unfolded: true), 750,
                       accuracy: 0.001, "one fee row, not two")
        let row = try XCTUnwrap(BalanceEngine.accounts(afterEdit).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.standing, 0, accuracy: 0.001, "his account stays closed")
    }

    // MARK: - 33

    /// 33 | After «اتدفع» the payout shows on every account screen: total 350, paid 0, أساسي 750,
    /// payout 400, so the مدفوع column reaches the total and what is left is 0 — on الحساب and its
    /// جدول, on the كشف, and on صفحة الضابط.
    func testItem33AfterThePayoutEveryAccountScreenReachesZero() throws {
        let start = try raw(fee750Ate350)
        let (paidRaw, after) = try recordAndPay(start, officer: "o1")
        XCTAssertEqual(FinanceEngine.settleTakenBack(after, officerID: "o1"), 400, accuracy: 0.001)
        XCTAssertTrue(BalanceEngine.accounts(after).rows.isEmpty,
                      "الحساب and its جدول draw no row still saying ياخد 400")

        let shown = try doc(try withRowBack(paidRaw))
        let row = try XCTUnwrap(BalanceEngine.accounts(shown).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.total, 350, accuracy: 0.001)
        XCTAssertEqual(row.paid, 0, accuracy: 0.001)
        XCTAssertEqual(row.feePaid, 750, accuracy: 0.001)
        XCTAssertEqual(row.takenBack, 400, accuracy: 0.001, "the payout is on his own row")
        XCTAssertEqual(row.paid + row.feePaid - row.takenBack, row.total, accuracy: 0.001,
                       "الحساب's مدفوع column reaches the total")
        XCTAssertEqual(row.standing, 0, accuracy: 0.001)

        let page = try XCTUnwrap(OfficerEngine.page(shown, officerID: "o1"))
        XCTAssertEqual(page.balance, 0, accuracy: 0.001, "صفحة الضابط reaches 0")
        XCTAssertEqual(OfficerEngine.breakdownTotal(page), 0, accuracy: 0.001)

        let lines = StatementEngine.lines(row)
        XCTAssertEqual(lines.first { $0.label == "اللي أخده وقت التصفية" }?.value ?? 0, 400,
                       accuracy: 0.001, "the كشف carries the payout as its own line")
        XCTAssertEqual(lines.last?.value ?? -1, 0, accuracy: 0.001, "and reaches 0")

        let blocks = StatementDocument.blocks(
            doc: shown, row: row, name: row.name,
            meta: StatementDocument.Meta(issuer: "مسؤول الميس", issued: "31/12/2026 09:00 م"))
        XCTAssertEqual(printedBalance(blocks), "خالص")
    }

    // MARK: - 36

    /// 36 | A recorded settle is not paid at a stale figure. Recorded at «ياخد 400», then a 100 meal
    /// lands before the press: he is paid 300, not 400. The other way round, recorded at «يدفع 400»
    /// and a 100 meal lands, he pays 500.
    func testItem36ASettleIsNotPaidAtAStaleFigure() throws {
        // he takes back: the sheet said 400 back, the account now says 300
        let start = try raw(fee750Ate350RoomForOneMore)
        let recorded = try recordOnly(start, officer: "o1")
        XCTAssertEqual(recorded.line.net, -400, accuracy: 0.001, "recorded at 400 back")
        var withMeal = recorded.raw
        withMeal["meals"] = (withMeal["meals"] as? [[String: Any]] ?? []) + [try raw(oneMoreMeal)]
        let live = try doc(withMeal)
        let frozen = try XCTUnwrap(live.settles.first { $0.id == "s1" })
        XCTAssertEqual(frozen.net, -400, accuracy: 0.001, "the record keeps what was written")
        XCTAssertNotNil(SettleEngine.movedNote(live, frozen), "the sheet says the numbers moved")
        let liveNet = try XCTUnwrap(SettleEngine.liveNet(live, officerID: "o1"))
        XCTAssertEqual(liveNet, -300, accuracy: 0.001, "his standing now")

        let paidRaw = try XCTUnwrap(SettleEngine.markedPaid(withMeal, settleID: "s1", net: liveNet))
        let paid = try doc(paidRaw)
        XCTAssertEqual(paid.settles.first?.net ?? 0, -300, accuracy: 0.001, "paid at 300, not the stale 400")
        XCTAssertEqual(movement(paid)?.amount ?? 0, 300, accuracy: 0.001)
        XCTAssertEqual(card(paid).gap, 0, accuracy: 0.001)

        // he pays: recorded at «يدفع 400», a 100 meal lands, so he pays 500
        let owes = try raw(owes500)
        let incoming = try recordOnly(owes, officer: "o1")
        XCTAssertEqual(incoming.line.net, 400, accuracy: 0.001, "recorded at 400 in")
        var owesWithMeal = incoming.raw
        owesWithMeal["meals"] = (owesWithMeal["meals"] as? [[String: Any]] ?? []) + [try raw(oneMoreMeal)]
        let owesLive = try doc(owesWithMeal)
        let nowOwes = try XCTUnwrap(SettleEngine.liveNet(owesLive, officerID: "o1"))
        XCTAssertEqual(nowOwes, 500, accuracy: 0.001, "the 100 meal put him at 500")
        let paidIn = try XCTUnwrap(SettleEngine.markedPaid(owesWithMeal, settleID: "s1", net: nowOwes))
        let collected = try doc(paidIn)
        XCTAssertEqual(collected.settles.first?.net ?? 0, 500, accuracy: 0.001)
        XCTAssertEqual(collected.pays.first { $0.id == SettleEngine.movementID("s1") }?.amount ?? 0, 500,
                       accuracy: 0.001)
        XCTAssertEqual(card(collected).gap, 0, accuracy: 0.001)
    }

    // MARK: - 39

    /// 39 | A settled partial payer keeps no shortfall on a مسدّد row: 400 paid of 750, 350 eaten, so
    /// the row is settled — no «ناقص 350» beside it, and no «أساسي الميس ناقص» in المراقبة.
    func testItem39ASettledPartialPayerKeepsNoShortfall() throws {
        let start = try raw(paid400Of750Ate350)
        let before = try doc(start)
        let officer = try XCTUnwrap(before.officers.first { $0.id == "o1" })
        XCTAssertEqual(RosterEngine.shortfall(before, officer), 350, accuracy: 0.001,
                       "750 asked, 400 paid — this is the shortfall the item is about")
        XCTAssertNotNil(MonitorEngine.findings(before, today: today).first { $0.id == "depshort" },
                        "and المراقبة names it while he is unsettled")

        let (_, after) = try recordAndPay(start, officer: "o1")
        let snapshot = try XCTUnwrap(after.settles.first?.snapshot)
        XCTAssertEqual(RosterEngine.shortfall(after, snapshot), 0, accuracy: 0.001,
                       "a settled man carries no ناقص, even asked about directly")
        XCTAssertFalse(RosterEngine.rows(after, today: today).contains { $0.id == "o1" },
                       "and he is off the roll, so no row prints one")
        let findings = MonitorEngine.findings(after, today: today)
        XCTAssertNil(findings.first { $0.id == "depshort" }, "no «أساسي الميس ناقص» for him")
        XCTAssertNil(findings.first { $0.id == "depnone:o1" })
        XCTAssertEqual(card(after).gap, 0, accuracy: 0.001)
    }
}
