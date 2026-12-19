import XCTest
@testable import Sufra

/// قفل الشهر: the month folds into the next period, and after it the card still adds up.
///
/// The rule the owner set: after a close, ليّا minus عليّا is أساسي الميس plus المرحّل minus
/// الهالك minus الضيوف, with the difference at zero, and المرحّل is the four carried things he
/// named, the cash, the goods, the incidentals and what the men still owe.
final class MonthCloseTests: XCTestCase {

    private let today = "2026-12-17"

    /// A month with everything a close has to carry: cash in the drawer, goods in the store,
    /// incidentals on the shelf, gas left in the cylinder, custody out, a supplier owed, a fee
    /// paid in, and a man who walked in already owing 40.
    private let fixture = """
    {"per":3, "perStart":"2026-12-01", "cash0":1000, "fee":100,
     "officers":[{"id":"o1","name":"محمود","dep":100,"req":100},{"id":"o2","name":"سيد","req":100}],
     "open":{"o1":40},
     "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":400,"paid":400,"p":3,"d":"2026-12-02"}],
     "meals":[{"date":"2026-12-14","name":"غدا","total":400,"eaters":["o1","o2"],
               "ings":[{"n":"أرز","s":"b","use":4}]}],
     "mst":{"b|صابون":{"src":"b","item":"صابون","unit":"قطعه","q":5,"v":100}},
     "mrem":{"b|صابون":2},
     "gasCylinders":[{"closed":false,"remainingCents":9000}],
     "cl":[{"k":"adv","who":"محمود","a":120,"d":"2026-12-15","p":3}],
     "odebt":[{"who":"مورد اللحوم","a":300}],
     "used":{}, "adj":{}}
    """

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try XCTUnwrap(object as? [String: Any])
    }

    private func decode(_ raw: [String: Any]) throws -> BattalionData {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(BattalionData.self, from: data)
    }

    private func closed(_ json: String) throws -> (before: BattalionData, after: BattalionData) {
        let before = try doc(json)
        let folded = try XCTUnwrap(MonthCloseEngine.fold(try raw(json), doc: before, today: today, label: "شهر 3"))
        return (before, try decode(folded))
    }

    private func card(_ d: BattalionData) -> ClosingCard {
        BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
    }

    // MARK: - what the close carries

    /// Each man's balance becomes his opening balance, to the piastre, so the money he still
    /// owes survives the month it was charged in.
    func testEveryMansBalanceBecomesHisOpeningBalance() throws {
        let (before, after) = try closed(fixture)
        let b = BalanceEngine.accounts(before)
        let a = BalanceEngine.accounts(after)
        XCTAssertEqual(b.rows.count, 2)
        XCTAssertEqual(a.rows.count, 2)
        for (was, now) in zip(b.rows, a.rows) {
            // his standing figure: the fee he paid is inside المرحّل with the cash, so carrying the
            // gross balance would charge him that fee a second time next month
            XCTAssertEqual(now.opening, was.standing, accuracy: 0.001, "\(was.name): carried as he stands")
            XCTAssertEqual(now.balance, was.standing, accuracy: 0.001, "\(was.name): and nothing else charged yet")
            XCTAssertEqual(now.own, 0, accuracy: 0.001, "the month's meals are gone")
            XCTAssertEqual(now.paid, 0, accuracy: 0.001, "and so are its payments")
        }
        XCTAssertEqual(b.rows[0].balance, 270, accuracy: 0.001, "200 for the meal, 30 of incidentals, and the 40 he walked in owing")
        XCTAssertEqual(b.rows[0].standing, 170, accuracy: 0.001, "less the 100 of أساسي he paid")
        XCTAssertEqual(b.rows[1].balance, 230, accuracy: 0.001)
    }

    /// The month itself is cleared: meals, payments, the fee money and the incidentals figure.
    func testTheMonthItselfIsCleared() throws {
        let (_, after) = try closed(fixture)
        XCTAssertTrue(after.meals.isEmpty)
        XCTAssertTrue(after.pays.isEmpty)
        // the period's incidentals are closed with the month: what was used is the month's cost, and
        // the shelf carries into the new period without charging it anything until something is used
        // there. There is no typed incidentals figure in the document any more.
        XCTAssertEqual(BalanceEngine.miscTotal(after), 0, accuracy: 0.001,
                       "nothing of the old month's incidentals is charged to the new one")
        XCTAssertEqual(BalanceEngine.miscTotal(try doc(fixture)), 60, accuracy: 0.001,
                       "and the month that closed did carry 60 of them")
        XCTAssertEqual(after.per, 4, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.depositsCash(after), 0, accuracy: 0.001, "the fee money is in المرحّل now")
    }

    /// The goods and the incidentals come through untouched: the stock that is left is still
    /// worth what it was, and the shelf still holds what it held.
    func testTheStockAndTheIncidentalsSurviveTheClose() throws {
        let (before, after) = try closed(fixture)
        XCTAssertEqual(StockEngine.compute(after).totalValue,
                       StockEngine.compute(before).totalValue, accuracy: 0.001,
                       "the meals are gone but what they drew stays drawn")
        XCTAssertEqual(BalanceEngine.recon(after, stockValue: 0).miscRemaining,
                       BalanceEngine.recon(before, stockValue: 0).miscRemaining, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.recon(after, stockValue: 0).gasRemaining, 90, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.recon(after, stockValue: 0).custodyHeld, 120, accuracy: 0.001)
        XCTAssertEqual(BalanceEngine.recon(after, stockValue: 0).supplierDebt, 300, accuracy: 0.001)
    }

    /// A document written before this fix stored the flag as the number 1, which the decoder
    /// reads as neither true nor false but rejects. It has to read as folded all the same, or the
    /// fee money counts a second time and the drawer audit is out by its amount.
    func testAnOldFoldedFlagStoredAsOneStillReadsAsFolded() throws {
        let d = try doc("""
        {"per":4,"cash0":580,"fee":100,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":1,"folded":1,"d":"2026-12-02"}]}
        """)
        XCTAssertEqual(FinanceEngine.depositsCash(d), 0, accuracy: 0.001, "folded, so it is not this period's income")
        XCTAssertEqual(FinanceEngine.cash(d), 580, accuracy: 0.001)
    }

    // MARK: - the rule he set

    /// The rule: after a close, ليّا minus عليّا is أساسي الميس plus المرحّل minus الهالك minus
    /// الضيوف, and the difference is zero. On this book that is 1,170 either way: the fee money is
    /// inside المرحّل now, so أساسي الميس reads zero and nothing is paid out at the close.
    func testTheCardBalancesAtZeroAfterAClose() throws {
        let (before, after) = try closed(fixture)
        let was = card(before)
        let now = card(after)
        // carried is the mess's own money, and فلوس الميس at the close still holds the officers' fee
        // money on its sources side: the fee is folded into the drawer at the close, so what carries
        // is the mess's money less that fee
        XCTAssertEqual(now.carried, was.mess - was.collected, accuracy: 0.001,
                       "المرحّل is فلوس الميس at the close, less the أساسي that was still standing")
        XCTAssertEqual(now.carried, 1170, accuracy: 0.001)
        XCTAssertEqual(now.liyyaTotal, 1470, accuracy: 0.001, "cash 580 + goods 240 + incidentals 40 + gas 90 + custody 120 + owed 400")
        XCTAssertEqual(now.aleyyaTotal, 300, accuracy: 0.001)
        XCTAssertEqual(now.mess, 1170, accuracy: 0.001, "ليّا − عليّا, less the 300 the suppliers are owed")
        XCTAssertEqual(now.mineTotal, 1170, accuracy: 0.001, "أساسي الميس 0 + المرحّل 1170 − هالك 0 − ضيوف 0")
        XCTAssertTrue(now.balances, "the card's own check line passes")
    }

    /// And the drawer audit agrees with it: what the books say should be in the box is what is
    /// in the box, with nothing left over and nothing missing.
    func testTheDrawerAuditReadsZeroAfterAClose() throws {
        let (_, after) = try closed(fixture)
        let r = BalanceEngine.recon(after, stockValue: StockEngine.compute(after).totalValue)
        XCTAssertEqual(r.expectedCash, 580, accuracy: 0.001)
        XCTAssertEqual(r.expectedObligations, r.expectedCash, accuracy: 0.001)
        XCTAssertEqual(r.systemDiff, 0, accuracy: 0.001)
    }

    /// The fourth thing he named stays visible: what the men carried in is on «اللي على الضباط»,
    /// not dropped off the card at the close.
    func testWhatTheMenCarriedInStaysOnLiyya() throws {
        let (before, after) = try closed(fixture)
        let r = BalanceEngine.recon(after, stockValue: StockEngine.compute(after).totalValue)
        XCTAssertEqual(r.owed, 400, accuracy: 0.001, "170 and 230, both carried")
        // what stands is what the close carries: his balance less the fee he already paid, because
        // that fee is inside المرحّل now and charging it again would be charging it twice
        XCTAssertEqual(r.owed,
                       BalanceEngine.accounts(before).rows.reduce(0.0) { $0 + $1.standing },
                       accuracy: 0.001, "the close moves no man's debt")
        let line = try XCTUnwrap(card(after).liyya.first { $0.label.contains("اللي على الضباط") })
        XCTAssertEqual(line.value, 400, accuracy: 0.001)
        XCTAssertTrue(line.label.contains("المرحّل"), "and the label says it holds the carried balances")
    }

    /// A second close changes no figure: the carried balance is already the mess's own money, so it
    /// does not grow or shrink by closing again. The new month opens with one movement, because a
    /// close with nothing in it is refused (٦٤ب) — the money moving from a man's account into the
    /// drawer is exactly what must not double the carried figure.
    func testClosingTwiceLeavesTheSameNumbers() throws {
        let rawOnce = try XCTUnwrap(MonthCloseEngine.fold(try raw(fixture), doc: try doc(fixture),
                                                          today: today, label: "شهر 3"))
        var moved = rawOnce
        var pays = moved["pays"] as? [[String: Any]] ?? []
        pays.append(["id": "p9", "o": "o1", "a": 50, "d": today, "name": "محمود"])
        moved["pays"] = pays
        let once = try decode(moved)
        let rawTwice = try XCTUnwrap(MonthCloseEngine.fold(moved, doc: once, today: today, label: "شهر 4"))
        let twice = try decode(rawTwice)
        XCTAssertEqual(card(twice).carried, card(once).carried, accuracy: 0.001)
        XCTAssertEqual(card(twice).mess, card(once).mess, accuracy: 0.001)
        XCTAssertTrue(card(twice).balances)
        XCTAssertEqual(BalanceEngine.recon(twice, stockValue: StockEngine.compute(twice).totalValue).systemDiff,
                       0, accuracy: 0.001)
    }

    // MARK: - gas that has not been spread

    /// The web refuses the close while a meal is marked as having used the cylinder in use and
    /// the gas has not been spread over it (index.html:1237-1241), in these words. The engine
    /// refuses the same way, so the refusal is not only a disabled button.
    func testTheCloseIsRefusedWhileAGasMealIsWaiting() throws {
        let json = """
        {"per":3,"perStart":"2026-12-01","cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":30000}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"gasCylinder":"c1"},
                  {"id":"m2","date":"2026-12-03","total":100,"eaters":["o1"]}]}
        """
        let d = try doc(json)
        XCTAssertEqual(MonthCloseEngine.pendingGas(d).map { $0.id }, ["m1"],
                       "the meal marked for the cylinder in use, and only it")
        XCTAssertEqual(MonthCloseEngine.closeProblem(d),
                       "في 1 وجبة متعلّم عليها استخدام الغاز ولسه ما اتوزّعتش. وزّعها من «النثريات» الأول، وبعدها اقفل الشهر.")
        XCTAssertNil(MonthCloseEngine.fold(try raw(json), doc: d, today: today, label: "شهر 3"),
                     "and the close itself is refused, not only the button")

        // once the gas is spread over the meal the same book closes
        let spread = json.replacingOccurrences(of: "\"eaters\":[\"o1\"],\"gasCylinder\":\"c1\"}",
                                               with: "\"eaters\":[\"o1\"],\"gasCylinder\":\"c1\",\"gasCents\":5000}")
        let after = try XCTUnwrap(MonthCloseEngine.fold(try raw(spread), doc: try doc(spread),
                                                        today: today, label: "شهر 3"))
        XCTAssertEqual(try decode(after).per, 4, accuracy: 0.001)
    }

    /// A book saved before cylinders carried ids and before meals carried `gasCylinder`: both
    /// sides decode to the empty string, and an empty id must not count as a match, or every
    /// such meal would look like it was waiting on the open cylinder and the close would be
    /// refused for gas nobody ever marked.
    func testAMealWithNoCylinderMarkedDoesNotBlockTheClose() throws {
        let json = """
        {"per":3,"perStart":"2026-12-01","cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "gasCylinders":[{"closed":false,"remainingCents":30000}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"]},
                  {"id":"m2","date":"2026-12-03","total":100,"eaters":["o1"]}]}
        """
        let d = try doc(json)
        XCTAssertTrue(MonthCloseEngine.pendingGas(d).isEmpty, "no meal says it used gas")
        XCTAssertNil(MonthCloseEngine.closeProblem(d))
        XCTAssertNotNil(MonthCloseEngine.fold(try raw(json), doc: d, today: today, label: "شهر 3"))
    }

    /// A meal still pointing at a cylinder that is finished, or one waiting its turn, is not
    /// waiting on anything: the web counts only the active cylinder's meals.
    func testAMealOnACylinderNotInUseDoesNotBlockTheClose() throws {
        let json = """
        {"per":3,"perStart":"2026-12-01","cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0},
                         {"id":"c2","closed":false,"remainingCents":30000},
                         {"id":"c3","closed":false,"waiting":true,"remainingCents":30000}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"gasCylinder":"c1"},
                  {"id":"m2","date":"2026-12-03","total":100,"eaters":["o1"],"gasCylinder":"c3"}]}
        """
        let d = try doc(json)
        XCTAssertTrue(MonthCloseEngine.pendingGas(d).isEmpty)
        XCTAssertNil(MonthCloseEngine.closeProblem(d))
        XCTAssertNotNil(MonthCloseEngine.fold(try raw(json), doc: d, today: today, label: "شهر 3"))
    }

    // MARK: - opening a closed month again

    private func closedRaw(_ json: String) throws -> (raw: [String: Any], doc: BattalionData) {
        let folded = try XCTUnwrap(MonthCloseEngine.fold(try raw(json), doc: try doc(json),
                                                         today: today, label: "شهر 3"))
        return (folded, try decode(folded))
    }

    /// The close keeps the month as it was, and opening it again puts the period back: the meals,
    /// the payments, the counts, the carried figure and the balances, to the piastre.
    func testReopeningAClosedMonthPutsThePeriodBack() throws {
        let before = try doc(fixture)
        let (folded, closed) = try closedRaw(fixture)
        XCTAssertTrue(closed.meals.isEmpty, "closed")
        XCTAssertTrue(closed.pays.isEmpty, "closed")

        let wayBack = try XCTUnwrap(MonthCloseEngine.closedMonth(folded))
        XCTAssertEqual(wayBack.per, 3, accuracy: 0.001)
        XCTAssertFalse(wayBack.approved)
        XCTAssertNil(MonthCloseEngine.reopenProblem(folded), "it can be opened")

        let reopenedRaw = try XCTUnwrap(MonthCloseEngine.reopened(folded))
        let reopened = try decode(reopenedRaw)

        XCTAssertEqual(reopened.per, 3, accuracy: 0.001, "the period is back")
        XCTAssertEqual(reopened.perStart, "2026-12-01")
        XCTAssertEqual(reopened.meals.count, before.meals.count, "the meals are back")
        XCTAssertEqual(reopened.pays.count, before.pays.count, "the payments are back")
        XCTAssertEqual(reopened.carried, 0, accuracy: 0.001, "المرحّل is back where it was")
        XCTAssertEqual(reopened.cash0, 1000, accuracy: 0.001)
        XCTAssertEqual(reopened.open["o1"] ?? -1, 40, accuracy: 0.001, "his carried opening is back")
        XCTAssertEqual(FinanceEngine.depositsCash(reopened), 100, accuracy: 0.001, "the fee money counts again")
        XCTAssertEqual(BalanceEngine.recon(reopened, stockValue: 0).miscRemaining,
                       BalanceEngine.recon(before, stockValue: 0).miscRemaining, accuracy: 0.001)
        XCTAssertEqual(card(reopened).mess, card(before).mess, accuracy: 0.001, "and the card reads what it read")
        XCTAssertNil(reopenedRaw["locked"], "the lock is gone")
        XCTAssertNil(reopenedRaw["closeUndo"], "and the way back is spent")
        XCTAssertEqual((reopenedRaw["count"] as? String) ?? "", "", "the drawer count is back as it was: none")
    }

    /// A document closed before this build kept no copy, so it cannot be opened: the screen says
    /// so instead of guessing.
    func testReopeningWithNoCopySaysSo() throws {
        let d = try raw(fixture)
        XCTAssertNil(MonthCloseEngine.closedMonth(d))
        let problem = try XCTUnwrap(MonthCloseEngine.reopenProblem(d))
        XCTAssertTrue(problem.contains("مفيش نسخة"), problem)
        XCTAssertNil(MonthCloseEngine.reopened(d))
    }

    /// A month that has been signed in the archive will not open until the signature is lifted.
    func testAnApprovedMonthWillNotOpen() throws {
        let (folded, _) = try closedRaw(fixture)
        var raw = folded
        var months = raw["months"] as? [[String: Any]] ?? []
        XCTAssertEqual(months.count, 1)
        months[0]["approved"] = true
        raw["months"] = months

        let closed = try XCTUnwrap(MonthCloseEngine.closedMonth(raw))
        XCTAssertTrue(closed.approved)
        let problem = try XCTUnwrap(MonthCloseEngine.reopenProblem(raw))
        XCTAssertTrue(problem.contains("معتمد"), problem)
        XCTAssertNil(MonthCloseEngine.reopened(raw), "and nothing moves")
    }

    /// The month record keeps the gas as it stood: what is left in the cylinders, and what the
    /// period spent buying gas.
    func testTheMonthRecordKeepsTheGas() throws {
        let json = """
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "buys":[{"id":"g1","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-02"},
                 {"id":"g2","item":"غاز","unit":"أنبوبة","qty":1,"total":350,"paid":350,"k":"gas","p":3,"d":"2026-12-12"},
                 {"id":"g3","item":"غاز","unit":"أنبوبة","qty":1,"total":400,"paid":400,"k":"gas","p":2,"d":"2026-11-02"}],
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":12000},
                         {"id":"c2","closed":true,"remainingCents":0}]}
        """
        let (folded, _) = try closedRaw(json)
        let months = try XCTUnwrap(folded["months"] as? [[String: Any]])
        let record = try XCTUnwrap(months.first)
        XCTAssertEqual(record["gasRemaining"] as? Double ?? -1, 120, accuracy: 0.001,
                       "the open cylinder's remainder, the same figure ليّا carries")
        XCTAssertEqual(record["buyGas"] as? Double ?? -1, 650, accuracy: 0.001,
                       "300 and 350 in this period, not the 400 of the one before")
    }

    /// The findings are written into the month record at the close, with the wording and the day,
    /// because the meals and the payments they came from are cleared.
    func testTheClosedMonthKeepsTheFindingsItHadAtTheClose() throws {
        let json = """
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا من غير حد","total":300,"eaters":[]}],
         "pays":[{"o":"o1","a":100,"d":"2026-12-10"},{"o":"o1","a":100,"d":"2026-12-10"}]}
        """
        let (folded, _) = try closedRaw(json)
        let months = try XCTUnwrap(folded["months"] as? [[String: Any]])
        let audit = try XCTUnwrap(months.first?["audit"] as? [[String: Any]])
        let titles = audit.compactMap { $0["title"] as? String }
        XCTAssertTrue(titles.contains { $0.contains("غدا من غير حد") && $0.contains("من غير آكلين") },
                      "the meal finding is kept: \(titles)")
        XCTAssertTrue(titles.contains { $0.contains("دفعة مكررة") }, "and the duplicate payment: \(titles)")
        XCTAssertTrue(audit.allSatisfy { ($0["d"] as? String) == today }, "each one carries its day")
        XCTAssertTrue(audit.contains { ($0["why"] as? String)?.isEmpty == false }, "and its wording")
    }

    /// Why المرحّل is not the drawer cash: a figure that counts only the cash leaves the goods,
    /// the incidentals, the gas and the custody with nothing on the sources side, and the card
    /// comes up short by exactly their value.
    func testACarriedFigureThatCountsOnlyTheCashLeavesTheCardShort() throws {
        let d = try doc("""
        {"per":3,"cash0":700,"ob":700,
         "officers":[{"id":"o1","name":"محمود"}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"p":2,"d":"2026-11-02"}]}
        """)
        let c = card(d)
        XCTAssertEqual(c.liyyaTotal, 1000, accuracy: 0.001, "700 in the drawer and 300 of rice")
        XCTAssertEqual(c.carried, 700, accuracy: 0.001)
        XCTAssertEqual(c.mineTotal, 700, accuracy: 0.001)
        XCTAssertEqual(c.difference, 300, accuracy: 0.001, "the shortfall is the goods")
        XCTAssertFalse(c.balances)
    }

    /// The closed month's period goes through the one reader (item 264): a figure written as text is
    /// that figure, and text that is not a figure is no month at all — not month zero, which would
    /// name a month the document never closed.
    func testTheClosedMonthPeriodIsReadByTheOneReader() throws {
        func closed(_ per: Any) -> [String: Any] {
            ["per": 3, "closeUndo": ["st": "closed", "label": "شهر ٣", "per": per, "at": 1000]]
        }
        XCTAssertEqual(try XCTUnwrap(MonthCloseEngine.closedMonth(closed("٣"))).per, 3,
                       "a period written in Arabic digits is the same month")
        XCTAssertEqual(try XCTUnwrap(MonthCloseEngine.closedMonth(closed("3"))).per, 3)
        XCTAssertEqual(try XCTUnwrap(MonthCloseEngine.closedMonth(closed(3))).per, 3)
        XCTAssertNil(MonthCloseEngine.closedMonth(closed("مفيش")),
                     "text that is not a figure is no month, not month zero")
        XCTAssertNil(MonthCloseEngine.closedMonth(closed("1.234,5")),
                     "and the European order is refused here too")
    }

    /// A confirmed payment is written once. The close clears the month's `pays` while the server
    /// still holds the request, so the request id has to survive the close: otherwise the next
    /// reconcile writes the same money a second time, in the new month, against nothing.
    func testAConfirmedPaymentIsNotWrittenTwiceAfterTheClose() throws {
        let json = """
        {"per":3, "perStart":"2026-12-01", "cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "pays":[{"id":"p1","o":"o1","a":250,"d":"2026-12-10","req":77,"name":"محمود"}]}
        """
        let (folded, _) = try closedRaw(json)
        XCTAssertTrue(((folded["pays"] as? [[String: Any]]) ?? []).isEmpty,
                      "the month's payments are cleared")
        XCTAssertTrue(PaymentsEngine.writtenRequestIDs(folded).contains(77),
                      "and the request it paid stays paid")

        let requestJSON = """
        [{"id":77,"user_id":"u1","officer_ref":"o1","officer_name":"محمود","amount":250,
          "note":"","status":"confirmed","created_at":"2026-12-09T10:00:00Z",
          "decided_at":"2026-12-10T10:00:00Z","decided_by":"me","confirmed_amount":250,
          "decision_note":""}]
        """
        let list = try JSONDecoder().decode([PaymentRequest].self, from: Data(requestJSON.utf8))
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-12T10:00:00Z"))
        let pending = PaymentsEngine.toReconcile(list, decidedBy: "me",
                                                 alreadyWritten: PaymentsEngine.writtenRequestIDs(folded),
                                                 officers: ["o1"], now: now)
        XCTAssertTrue(pending.isEmpty, "the money the close moved is not written again")
    }

    /// The close's backup step reads a stamp the app now writes. Before this, nothing in the app
    /// wrote it, so the step was red for good and could only be forced past.
    func testABackupCountsForSixHours() throws {
        let now = Date(timeIntervalSince1970: 1_766_000_000)
        XCTAssertFalse(MonthCloseEngine.backupFresh([:], now: now), "no backup at all")
        let hour = MonthCloseEngine.withBackupStamp([:], at: now.timeIntervalSince1970 * 1000 - 3600_000)
        XCTAssertTrue(MonthCloseEngine.backupFresh(hour, now: now), "an hour ago is inside the six")
        let old = MonthCloseEngine.withBackupStamp([:], at: now.timeIntervalSince1970 * 1000 - 7 * 3600_000)
        XCTAssertFalse(MonthCloseEngine.backupFresh(old, now: now), "seven hours is not the last six")
        XCTAssertEqual(try XCTUnwrap(MonthCloseEngine.backupAt(old)),
                       now.timeIntervalSince1970 * 1000 - 7 * 3600_000, accuracy: 0.5)
    }

    /// The closed-month flag is read in the shapes it is written in: a Bool from this app, a 1 from
    /// the web, and nothing at all on a month that was never closed.
    func testTheClosedMonthFlagIsReadInEveryShapeItIsWritten() {
        XCTAssertTrue(MonthCloseEngine.isLocked(["locked": true]))
        XCTAssertTrue(MonthCloseEngine.isLocked(["locked": 1]))
        XCTAssertFalse(MonthCloseEngine.isLocked(["locked": false]))
        XCTAssertFalse(MonthCloseEngine.isLocked(["locked": 0]))
        XCTAssertFalse(MonthCloseEngine.isLocked([:]))
    }

    // MARK: - what the close refuses, and the drawer it carries

    private let plainMonth = """
    {"per":3, "perStart":"2026-12-01", "cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}]}
    """

    /// A second close with nothing in the new month is refused: it would archive an empty month and
    /// write over the copy that takes him back to the month that really closed.
    func testASecondCloseWithNothingInTheNewMonthIsRefused() throws {
        let (folded, after) = try closedRaw(plainMonth)
        XCTAssertTrue(MonthCloseEngine.isLocked(folded), "the close marks the document closed")
        XCTAssertEqual(MonthCloseEngine.periodActivity(after), 0, "and the new month has nothing in it")
        let copy = (folded["closeUndo"] as? [String: Any])?["st"] as? String
        XCTAssertNil(MonthCloseEngine.fold(folded, doc: after, today: today, label: "شهر 4"),
                     "the second close is refused")
        XCTAssertEqual((folded["closeUndo"] as? [String: Any])?["st"] as? String, copy,
                       "and the way back to the first month is still there")
    }

    /// A drawer count that disagrees with the book has to be booked before the month folds: the
    /// close would carry a figure the books never explained, and it used to carry the book's own
    /// figure instead and drop the count entirely.
    func testAFreshCountThatDisagreesWithTheBookIsRefused() throws {
        let raw = try self.raw(plainMonth)
        let book = FinanceEngine.cash(try doc(plainMonth))
        let short = CashCount.recorded(raw, value: book - 100, day: "2026-12-16", at: 0, period: 3)
        let problem = try XCTUnwrap(MonthCloseEngine.rawCloseProblem(short, doc: try doc(plainMonth),
                                                                     today: today))
        XCTAssertTrue(problem.contains("الفرق"), problem)
        let matching = CashCount.recorded(raw, value: book, day: "2026-12-16", at: 0, period: 3)
        XCTAssertNil(MonthCloseEngine.rawCloseProblem(matching, doc: try doc(plainMonth), today: today))
    }

    /// A month whose drawer is empty closes: a count of zero is a count, and the new period opens
    /// with nothing in the drawer and no figure waiting on it.
    func testAMonthWithAnEmptyDrawerCloses() throws {
        let empty = """
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}]}
        """
        let raw = CashCount.recorded(try self.raw(empty), value: 0, day: "2026-12-16", at: 0, period: 3)
        let folded = try XCTUnwrap(MonthCloseEngine.fold(raw, doc: try doc(empty), today: today,
                                                         label: "شهر 3"))
        XCTAssertEqual((folded["cash0"] as? Double) ?? -1, 0, accuracy: 0.001, "the drawer is empty")
        XCTAssertEqual((folded["count"] as? String) ?? "?", "", "the new period starts with no count")
        XCTAssertNil(CashCount.value(folded), "and no figure left on it")
    }
}
