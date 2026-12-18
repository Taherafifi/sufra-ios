import XCTest
@testable import Sufra

/// تصفية مسجّلة: the record that says «اتدفع» or «لسه», and the two gates it holds — he cannot
/// leave the mess and the month cannot close while a settle is recorded and never paid.
final class SettleRecordTests: XCTestCase {

    private let owes = """
    {"per": 3, "cash0": 5000, "perStart": "2026-12-01",
     "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":1100,
                "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":1100}]}]}
    """

    /// His fee is a cash deposit row, which is how a paid fee reaches the books: with only the
    /// officer's `dep` field the drawer never received the money, so the fee is not a source and the
    /// card's two sides cannot move together.
    private let owed = """
    {"per": 3, "cash0": 5000, "perStart": "2026-12-01",
     "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}]}
    """

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    private func line(_ json: String) throws -> (raw: [String: Any], line: SettleLine) {
        // not named `raw`: a local that matches the helper's own name makes the next call in the
        // same function unreadable to the compiler, which is what broke the test target at a957b12
        let docJSON = try raw(json)
        let before = try doc(docJSON)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        return (docJSON, SettleEngine.line(officerID: row.officerID, name: row.name,
                                       balance: row.balance, feePaid: 750, feeRequired: 750,
                                       periodStart: "2026-12-01", today: "2026-12-31"))
    }

    private func recorded(_ json: String) throws -> (raw: [String: Any], id: String) {
        let (raw, line) = try line(json)
        let row = SettleEngine.record(line, date: "2026-12-31",
                                      why: SettleEngine.reason(name: line.name,
                                                               direction: line.net > 0.005 ? .incoming : .outgoing),
                                      id: "s1", at: 1000)
        return (SettleEngine.recorded(raw, row: row), "s1")
    }

    /// Recording it moves nothing: the amount is on the record, the state is «لسه», and the till is
    /// exactly where it was.
    func testRecordingASettleMovesNoMoney() throws {
        let (raw, line) = try line(owed)
        XCTAssertEqual(line.net, -400, accuracy: 0.001)
        let before = try doc(raw)

        let (after, _) = try recorded(owed)
        let settled = try doc(after)

        XCTAssertEqual(FinanceEngine.cash(settled), FinanceEngine.cash(before), accuracy: 0.001,
                       "«لسه» is not money moved")
        XCTAssertTrue(settled.pays.isEmpty, "nothing came in")
        XCTAssertTrue(settled.spends.isEmpty, "nothing went out")
        let record = try XCTUnwrap(settled.settles.first)
        XCTAssertFalse(record.paid)
        XCTAssertEqual(record.stateText, "لسه")
        XCTAssertEqual(record.net, -400, accuracy: 0.001)
        XCTAssertEqual(record.feePaid, 750, accuracy: 0.001)
        XCTAssertEqual(record.feeProrated, 750, accuracy: 0.001)
        XCTAssertEqual(record.officer, "o1")
        XCTAssertEqual(record.name, "محمود")
    }

    /// The answer that the money moved writes the movement — once, against the settle's own id.
    func testAnsweringThatTheMoneyMovedWritesItOnce() throws {
        let (raw, id) = try recorded(owed)
        let before = try doc(raw)

        let paid = try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id))
        let after = try doc(paid)
        XCTAssertEqual(FinanceEngine.cash(before) - FinanceEngine.cash(after), 400, accuracy: 0.001)
        XCTAssertEqual(after.spends.count, 1)
        XCTAssertEqual(try XCTUnwrap(after.spends.first).id, SettleEngine.movementID(id))
        XCTAssertTrue(try XCTUnwrap(after.settles.first).paid)

        // the same answer again, and the document does not move
        let again = try XCTUnwrap(SettleEngine.markedPaid(paid, settleID: id))
        let twice = try doc(again)
        XCTAssertEqual(FinanceEngine.cash(twice), FinanceEngine.cash(after), accuracy: 0.001,
                       "a second press cannot move money twice")
        XCTAssertEqual(twice.spends.count, 1, "one movement per settle id")
    }

    /// Even with the flag forced back to «لسه», the movement is not written a second time: the
    /// guard lives where the row is written, not only where the button is drawn.
    func testTheMovementIsUniquePerSettleIDEvenIfTheFlagIsReset() throws {
        let (raw, id) = try recorded(owed)
        var paid = try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id))
        var settles = paid["settle"] as? [[String: Any]] ?? []
        settles[0]["paid"] = false
        paid["settle"] = settles

        let again = try XCTUnwrap(SettleEngine.markedPaid(paid, settleID: id))
        let doc2 = try doc(again)
        XCTAssertEqual(doc2.spends.count, 1, "the movement is keyed by the settle id")
        XCTAssertEqual(try XCTUnwrap(doc2.spends.first).id, SettleEngine.movementID(id))
        XCTAssertTrue(try XCTUnwrap(doc2.settles.first).paid, "and the flag comes back true")
    }

    /// Recording twice keeps one open settle for the man instead of stacking a second amount.
    func testRecordingTwiceKeepsOneOpenSettle() throws {
        let (first, id) = try recorded(owed)
        let (_, line2) = try line(owed)
        let second = SettleEngine.recorded(first, row: SettleEngine.record(line2, date: "2026-12-31",
                                                                          why: "تصفية محمود — خرج من الميس",
                                                                          id: id, at: 2000))
        let settled = try doc(second)
        XCTAssertEqual(settled.settles.count, 1)
        XCTAssertEqual(settled.settles.first?.id, id)
    }

    /// He cannot leave the mess while his settle is recorded and not paid, and he can once it is.
    func testHeCannotLeaveWithAnUnpaidSettle() throws {
        let (raw, id) = try recorded(owed)
        let unpaid = try doc(raw)
        let problem = try XCTUnwrap(SettleEngine.leavingProblem(unpaid, officerID: "o1"))
        XCTAssertTrue(problem.contains("لسه ما اتدفعتش"))
        XCTAssertTrue(problem.contains("400"))

        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id)))
        XCTAssertNil(SettleEngine.leavingProblem(paid, officerID: "o1"))
    }

    /// The month close names him and refuses: his balance would carry into a new book unsettled.
    func testTheCloseRefusesAnUnpaidSettle() throws {
        let (raw, id) = try recorded(owed)
        let unpaid = try doc(raw)
        let problem = try XCTUnwrap(MonthCloseEngine.closeProblem(unpaid))
        XCTAssertTrue(problem.contains("محمود"), problem)
        XCTAssertTrue(problem.contains("لسه ما اتدفعتش"), problem)

        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id)))
        XCTAssertNil(MonthCloseEngine.closeProblem(paid))
    }

    /// He pays: the record holds the amount, and the answer writes a receipt for the same figure.
    func testAnIncomingSettleRecordsThenPaysTheSameFigure() throws {
        let (raw, line) = try line(owes)
        XCTAssertEqual(line.net, 350, accuracy: 0.001)
        let row = SettleEngine.record(line, date: "2026-12-31",
                                      why: SettleEngine.reason(name: line.name, direction: .incoming),
                                      id: "s2", at: 1000)
        let recordedDoc = try doc(SettleEngine.recorded(raw, row: row))
        XCTAssertEqual(FinanceEngine.cash(recordedDoc), FinanceEngine.cash(try doc(raw)),
                       accuracy: 0.001)

        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(SettleEngine.recorded(raw, row: row),
                                                                 settleID: "s2")))
        XCTAssertEqual(FinanceEngine.cash(paid) - FinanceEngine.cash(try doc(raw)), 350,
                       accuracy: 0.001)
        XCTAssertEqual(paid.pays.count, 1)
        XCTAssertEqual(try XCTUnwrap(paid.pays.first).amount, 350, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(paid.pays.first).why, "تصفية محمود — سدّد حسابه وساب الميس")
    }

    /// No pound appears or disappears when a man leaves: the drawer moves by the net he takes, and
    /// the new month starts from exactly that drawer.
    func testTheDrawerAndTheLedgerAgreeAfterASettleAndAClose() throws {
        let (raw, id) = try recorded(owed)
        let before = try doc(raw)
        let paid = try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id))
        let after = try doc(paid)
        XCTAssertEqual(FinanceEngine.cash(before) - FinanceEngine.cash(after), 400, accuracy: 0.001,
                       "the settle moves the drawer by the net, once")

        // he is taken off the roll, and the month closes
        var withoutHim = paid
        withoutHim["officers"] = [[String: Any]]()
        let closed = try XCTUnwrap(MonthCloseEngine.fold(withoutHim, doc: after, today: "2027-01-01",
                                                         label: "ديسمبر"))
        let next = try doc(closed)
        XCTAssertEqual(next.cash0, FinanceEngine.cash(after), accuracy: 0.001,
                       "the new month opens on the drawer the ledger left")
        XCTAssertEqual(FinanceEngine.cash(next), next.cash0, accuracy: 0.001,
                       "and nothing else is counted into it: no departed fee, no old receipt")
        XCTAssertTrue(next.settles.isEmpty)
    }

    /// Both equal pools split over the same men, so what is left is split in full on each: one
    /// divisor, one set of collectors.
    func testBothPoolsSplitOverTheSameMen() throws {
        let d = try doc(try raw("""
        {"per":3,"fee":0,"cash0":0,
         "buys":[{"id":"bm","item":"نثريات متنوعة","unit":"قطعه","qty":1,"total":100,"paid":100,
                  "k":"m","p":3,"d":"2026-12-02"}],
         "officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب"}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":90,"sub":true,
                   "eaters":["o1"],"ings":[]}]}
        """))
        let rows = BalanceEngine.accounts(d).rows
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.map(\.nc).reduce(0, +), 100, accuracy: 0.001,
                       "the incidentals pool is split in full")
        XCTAssertEqual(rows.map { $0.share - $0.nc }.reduce(0, +), 90, accuracy: 0.001,
                       "and so is the subsidy")
        for row in rows {
            XCTAssertEqual(row.nc, 50, accuracy: 0.001, "\(row.name) carries half the incidentals")
            XCTAssertEqual(row.share - row.nc, 45, accuracy: 0.001,
                           "\(row.name) carries half the subsidy")
        }
    }

    /// A settle that was paid takes him off the roll: he is not an officer of this mess any more, and
    /// his record keeps what he was owed and what he paid — which is also the way back.
    func testAPaidSettleTakesHimOffTheRoll() throws {
        let (raw, id) = try recorded(owed)
        let before = try doc(raw)
        let opening = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        XCTAssertEqual(opening.balance, 350, accuracy: 0.001, "he ate 350")
        XCTAssertEqual(opening.standing, -400, accuracy: 0.001,
                       "350 eaten less the 750 fee he paid: he is owed 400")
        XCTAssertEqual(try XCTUnwrap(RosterEngine.rows(before, today: "").first).owed, -400,
                       accuracy: 0.001, "and الضباط prints the same figure")

        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id)))
        XCTAssertTrue(paid.officers.isEmpty, "«اتدفع» is him leaving: he is off الضباط")
        XCTAssertTrue(BalanceEngine.accounts(paid).rows.isEmpty, "and off الحساب")
        XCTAssertTrue(RosterEngine.rows(paid, today: "").isEmpty, "no row for him on the roll")
        XCTAssertTrue(SettleEngine.closedByPaidSettle(paid, officerID: "o1"),
                      "his record still says the settle was paid")
        let record = try XCTUnwrap(paid.settles.first)
        XCTAssertEqual(record.net, -400, accuracy: 0.001, "and what it was worth when he left")
        XCTAssertEqual(try XCTUnwrap(record.snapshot).name, "محمود",
                       "his row is kept on the record, which is the way back")
        XCTAssertEqual(FinanceEngine.officerName(paid, "o1"), "محمود",
                       "his rows still print a name after he has left")
    }

    /// And he cannot come off الضباط with money still standing between him and the mess, even
    /// when no settle was ever recorded: deleting him would take his fee out of the drawer.
    func testAManWithMoneyStandingCannotBeDeletedWithoutAPaidSettle() throws {
        let beforeRaw = try raw(owed)
        let before = try doc(beforeRaw)
        XCTAssertNotNil(SettleEngine.leavingProblem(before, officerID: "o1"),
                        "400 is standing and no settle is recorded")

        let (recordedRaw, id) = try recorded(owed)
        XCTAssertNotNil(SettleEngine.leavingProblem(try doc(recordedRaw), officerID: "o1"),
                        "recorded but not paid is not settled")
        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(recordedRaw, settleID: id)))
        // He leaves by another door: «اتدفع» took him off the roll, so there is no delete to guard and
        // leavingProblem has nothing to say about a man who is not on the roll any more. What still
        // holds is the till's rule for a man who has not settled, asserted above.
        XCTAssertNil(SettleEngine.leavingProblem(paid, officerID: "o1"),
                     "he is off the roll, so there is nothing left to delete")
        XCTAssertTrue(paid.officers.isEmpty, "he left the roll, so there is nothing to delete")
        XCTAssertEqual(paid.deposits.filter { $0.officer == "o1" }.count, 1,
                       "his deposit row stays in the document, readable, after he has left")
        XCTAssertEqual(FinanceEngine.cash(before) - FinanceEngine.cash(paid), 400, accuracy: 0.001,
                       "the settle moved the drawer by the net and nothing else")
    }

    /// Paying a settle moves the cash by the net and closes his account, and the card has to keep
    /// saying the same thing about the mess's own money afterwards. The fee he paid was a source
    /// while it was standing; the settle spends what his meals ate and pays out the rest, so the
    /// source is discharged at the same moment his balance closes. Counting it as a source after the
    /// money left is what opened the gap by the whole fee, and deleting him afterwards drove the
    /// drawer negative.
    func testPayingASettleDoesNotOpenAGapOnTheCard() throws {
        let (recordedRaw, id) = try recorded(owed)
        let open = try doc(recordedRaw)
        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(recordedRaw, settleID: id)))
        let before = BalanceEngine.closingCard(open, stockValue: StockEngine.compute(open).totalValue,
                                               counted: nil)
        let after = BalanceEngine.closingCard(paid, stockValue: StockEngine.compute(paid).totalValue,
                                              counted: nil)

        // his rule: no pound appears or disappears when an officer leaves. His fee is in the drawer
        // before the settle and it is in the drawer after it, so it stays a source, and side A carries
        // the line saying where it went — his own account. Nothing on either side moves.
        XCTAssertEqual(after.difference, before.difference, accuracy: 0.001,
                       "paying a settle does not change the mess's own money")
        XCTAssertEqual(after.collected, 750, accuracy: 0.001,
                       "his 750 fee is still in the drawer, so it is still money that came in")
        XCTAssertEqual(after.mineTotal, before.mineTotal, accuracy: 0.001,
                       "the sources side does not move: 750 in, before and after")
        XCTAssertEqual(after.liyyaTotal, before.liyyaTotal, accuracy: 0.001,
                       "and ليّا does not move: his balance leaves and the departed line carries the fee")
        XCTAssertEqual(before.difference, 5350, accuracy: 0.001,
                       "5,000 cash + 1,100 of his account + 750 of fee, against 750 that came in")
        let line = try XCTUnwrap(after.liyya.first { $0.label.contains("أساسي ضابط مشي") })
        XCTAssertEqual(line.value, 750, accuracy: 0.001, "the line names where his fee went")
    }

    /// A man who never paid his أساسي owes the whole of it: a missing record is not a payment,
    /// and the same reading has to hold on الضباط and on المراقبة.
    func testAMissingDepositIsNotAPayment() throws {
        let d = try doc(try raw("""
        {"per":3,"fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":50,"eaters":["o1"]}]}
        """))
        let officer = try XCTUnwrap(d.officers.first)
        XCTAssertEqual(FinanceEngine.depositOf(d, officer), 0, accuracy: 0.001,
                       "nothing paid, so nothing counts as paid")
        XCTAssertEqual(MonitorEngine.depositShort(d, officer), 100, accuracy: 0.001,
                       "المراقبة reads the whole fee as short")
        let row = try XCTUnwrap(RosterEngine.rows(d, today: "").first)
        XCTAssertEqual(row.shortfall, 100, accuracy: 0.001,
                       "and الضباط agrees with it")
        XCTAssertEqual(row.owed, 50, accuracy: 0.001, "what he ate, with no fee paid against it")
    }

    /// The settle rows belong to the month that closed: the new period starts with none, so «لسه»
    /// cannot leak into a book it was not recorded in.
    func testTheCloseClearsTheSettlesFromTheNewPeriod() throws {
        let (raw, id) = try recorded(owed)
        let paid = try doc(try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id)))
        let folded = try XCTUnwrap(MonthCloseEngine.fold(raw, doc: paid, today: "2027-01-01",
                                                         label: "ديسمبر"))
        let next = try doc(folded)
        XCTAssertTrue(next.settles.isEmpty)
        XCTAssertEqual(next.per, 4)
    }


    /// «رجّعه» undoes the settle, not the cash. The pounds he handed over stay in the drawer and read
    /// as an ordinary payment on his account, so he owes what is left after it — 1,100 charged, 350
    /// paid, 750 still on him — and his أساسي is untouched.
    func testRestoringHimKeepsTheMoneyHePaid() throws {
        let (raw, id) = try recorded(owes)
        let paid = try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id))
        let settled = try doc(paid)
        let settle = try XCTUnwrap(settled.settles.first)
        XCTAssertEqual(settle.net, 350, accuracy: 0.001, "1,100 charged less his 750 fee")
        XCTAssertEqual(FinanceEngine.cash(settled), 6100, accuracy: 0.001, "5,000 + 750 fee + 350 paid")

        let back = try XCTUnwrap(SettleEngine.restored(paid, settleID: id))
        let after = try doc(back)
        XCTAssertEqual(FinanceEngine.cash(after), 6100, accuracy: 0.001,
                       "the money he handed over is still in the drawer")
        XCTAssertTrue(after.settles.isEmpty, "the record goes with the restore")
        let row = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(row.balance, 750, accuracy: 0.001, "what is left after the payment")
        XCTAssertEqual(row.standing, 0, accuracy: 0.001, "his fee and his account settle to nothing")
        XCTAssertEqual(row.feePaid, 750, accuracy: 0.001, "his أساسي is untouched by a restore")
        XCTAssertEqual(after.officers.count, 1, "he is back on the roll")
    }

    /// The other direction: the mess paid him 400 because his fee was more than he ate. That money left
    /// the drawer, so the restore takes it off his أساسي instead of pretending the box still holds it —
    /// and he reads what he owes for what he ate, with his fee covering it.
    func testRestoringHimTakesThePayoutOffHisFee() throws {
        let (raw, id) = try recorded(owed)
        let paid = try XCTUnwrap(SettleEngine.markedPaid(raw, settleID: id))
        let settled = try doc(paid)
        let settle = try XCTUnwrap(settled.settles.first)
        XCTAssertEqual(settle.net, -400, accuracy: 0.001, "350 eaten against a 750 fee")
        XCTAssertEqual(FinanceEngine.cash(settled), 5350, accuracy: 0.001, "5,000 + 750 fee − 400 paid out")

        let back = try XCTUnwrap(SettleEngine.restored(paid, settleID: id))
        let after = try doc(back)
        XCTAssertEqual(FinanceEngine.cash(after), 5350, accuracy: 0.001,
                       "the payout really left, so the drawer still shows it gone")
        let row = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(row.feePaid, 350, accuracy: 0.001, "his أساسي came down by what he took")
        XCTAssertEqual(row.balance, 350, accuracy: 0.001, "what he owes for what he ate")
        XCTAssertEqual(row.standing, 0, accuracy: 0.001, "nothing left standing on him")
    }

    // MARK: 77ب — a list with an entry nobody can read is not written over

    /// A settle writes five lists whole. An entry that is not a row used to fail the cast, and the
    /// write that followed put back only the rows it could read — taking that entry, and whatever
    /// it stood for, with it.
    func testAListWithAnEntryNobodyCanReadStopsTheSettleWrite() throws {
        var docJSON = try raw(owes)
        docJSON["pays"] = [["id": "p1"], NSNull()] as [Any]
        XCTAssertNil(SettleEngine.writableLists(docJSON),
                     "the five lists are read whole, or the write does not happen")

        let (_, line) = try line(owes)
        let row = SettleEngine.record(line, date: "2026-12-31",
                                      why: SettleEngine.reason(name: line.name, direction: .incoming))
        XCTAssertNil(SettleEngine.recorded(docJSON, row: row))
        XCTAssertNil(SettleEngine.cancelled(docJSON, settleID: "any"))
        XCTAssertNil(SettleEngine.markedPaid(docJSON, settleID: "any"))
        XCTAssertNil(SettleEngine.restored(docJSON, settleID: "any"))
    }

    /// The same document with nothing strange in it still writes: the guard is on the entry that
    /// cannot be read, not on the write itself.
    func testACleanDocumentStillRecords() throws {
        let (raw, _) = try recorded(owes)
        XCTAssertNotNil(SettleEngine.writableLists(raw))
        XCTAssertEqual(DocRows.read(raw, "settle").rejected, 0)
        XCTAssertEqual(DocRows.read(raw, "settle").rows.count, 1)
    }
}
