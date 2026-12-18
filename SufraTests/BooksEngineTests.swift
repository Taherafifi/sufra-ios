import XCTest
@testable import Sufra

/// حركة جديدة: the fourteen movement types the web app offers, each one turned into its two
/// sides. The arithmetic is the web app's own bkBuild, with two additions named at the tests
/// that turn on them: the odd piastre a share cannot divide goes to the Mays's loss so the
/// entry balances, and the gas account is credited with what the officers were actually charged.
final class BooksEngineTests: XCTestCase {

    private func input(officer: String = "", who: String = "", item: String = "",
                       amount: Double = 0, eaters: [String] = [], guests: Double = 0,
                       counted: Double = 0) -> BooksEngine.Input {
        BooksEngine.Input(officer: officer, who: who, item: item, amount: amount,
                          eaters: eaters, guests: guests, countedCash: counted)
    }

    private func sides(_ built: BooksEngine.Built) -> ([String], [String]) {
        (built.dr.map { $0.account }, built.cr.map { $0.account })
    }

    // MARK: the fourteen types

    func testTheTypeListIsTheWebAppsFourteen() {
        let labels = BooksEngine.kinds.map { $0.label }
        XCTAssertEqual(labels.count, 14)
        XCTAssertEqual(labels, [
            "أساسي الميس مستحق على ضابط", "دفعة من ضابط",
            "شراء كاش من الخزنة", "شراء آجل على مورد", "شراء من عهدة", "سداد لمورد",
            "عهدة خارجة من الخزنة", "عهدة راجعة للخزنة",
            "وجبة", "أنبوبة غاز كاش", "غاز مستهلك",
            "هالك", "عجز على عسكري", "جرد الخزنة"
        ])
    }

    func testOfficerAndCashTypes() {
        let bas = BooksEngine.build("bas", input(officer: "محمود", amount: 750))
        XCTAssertEqual(bas.title, "أساسي الميس محمود مستحق")
        XCTAssertEqual(sides(bas).0, ["ضابط:محمود"])
        XCTAssertEqual(sides(bas).1, ["أساسي الميس"])
        XCTAssertEqual(bas.debitTotal, 750, accuracy: 0.001)

        let pay = BooksEngine.build("pay", input(officer: "أحمد", amount: 100))
        XCTAssertEqual(sides(pay).0, ["الخزنة"])
        XCTAssertEqual(sides(pay).1, ["ضابط:أحمد"])
    }

    func testPurchaseTypes() {
        let cashBuy = BooksEngine.build("buyc", input(item: "أرز", amount: 300))
        XCTAssertEqual(sides(cashBuy).0, ["بضاعة"])
        XCTAssertEqual(sides(cashBuy).1, ["الخزنة"])

        let credit = BooksEngine.build("buycr", input(who: "مورد الفراخ", item: "فراخ", amount: 400))
        XCTAssertEqual(sides(credit).1, ["مورد:مورد الفراخ"])

        let custody = BooksEngine.build("buycu", input(who: "عبدالوهاب", item: "طماطم", amount: 200))
        XCTAssertEqual(sides(custody).0, ["بضاعة"])
        XCTAssertEqual(sides(custody).1, ["عهد:عبدالوهاب"])
    }

    func testSupplierAndCustodyTypes() {
        let spay = BooksEngine.build("spay", input(who: "مورد الفراخ", amount: 150))
        XCTAssertEqual(sides(spay).0, ["مورد:مورد الفراخ"])
        XCTAssertEqual(sides(spay).1, ["الخزنة"])

        let out = BooksEngine.build("cuout", input(who: "عبدالوهاب", amount: 500))
        XCTAssertEqual(sides(out).0, ["عهد:عبدالوهاب"])
        XCTAssertEqual(sides(out).1, ["الخزنة"])

        let back = BooksEngine.build("cuin", input(who: "عبدالوهاب", amount: 120))
        XCTAssertEqual(sides(back).0, ["الخزنة"])
        XCTAssertEqual(sides(back).1, ["عهد:عبدالوهاب"])
    }

    func testGasWasteAndShortageTypes() {
        let buy = BooksEngine.build("gasbuy", input(amount: 300))
        XCTAssertEqual(sides(buy).0, ["غاز"])
        XCTAssertEqual(sides(buy).1, ["الخزنة"])

        let use = BooksEngine.build("gasuse", input(amount: 120, eaters: ["أحمد", "محمود", "كريم"]))
        XCTAssertEqual(sides(use).0, ["ضابط:أحمد", "ضابط:محمود", "ضابط:كريم"])
        XCTAssertEqual(use.dr.first?.amount ?? 0, 40, accuracy: 0.001)
        XCTAssertEqual(sides(use).1, ["غاز"])
        XCTAssertTrue(use.balanced)

        let waste = BooksEngine.build("waste", input(item: "طماطم", amount: 40))
        XCTAssertEqual(sides(waste).0, ["خسائر"])
        XCTAssertEqual(sides(waste).1, ["بضاعة"])

        let short = BooksEngine.build("short", input(who: "ابراهيم", amount: 100))
        XCTAssertEqual(sides(short).0, ["عسكري:ابراهيم"])
        XCTAssertEqual(sides(short).1, ["الخزنة"])
    }

    // MARK: meals

    /// 900 over three officers and two guests: 180 each for the men, and the guests' 360 on the
    /// Mays. The food left stock at 900, so the two sides are equal.
    func testAMealSplitsOverEveryoneWhoAte() {
        let meal = BooksEngine.build("meal", input(item: "غدا", amount: 900,
                                                   eaters: ["أحمد", "محمود", "كريم"], guests: 2))
        XCTAssertEqual(meal.dr.count, 4)
        XCTAssertEqual(meal.dr.first?.amount ?? 0, 180, accuracy: 0.001)
        XCTAssertEqual(meal.dr.last?.account, "خسائر")
        XCTAssertEqual(meal.dr.last?.amount ?? 0, 360, accuracy: 0.001)
        XCTAssertEqual(meal.creditTotal, 900, accuracy: 0.001)
        XCTAssertTrue(meal.balanced)
    }

    /// A share that does not divide leaves an odd piastre, and the last officer takes it:
    /// «القرش ده عادي اخر واحد ياخده». The shares add up to the cost, so the entry still balances
    /// and nothing lands on the Mays.
    func testAnOddPiastreGoesToTheLastOfficerAndTheEntryStillBalances() {
        let meal = BooksEngine.build("meal", input(item: "غدا", amount: 100,
                                                   eaters: ["أحمد", "محمود", "كريم"]))
        XCTAssertEqual(meal.dr.count, 3, "no loss line: the officers carry the whole cost")
        XCTAssertEqual(meal.dr[0].amount, 33.33, accuracy: 0.001)
        XCTAssertEqual(meal.dr[1].amount, 33.33, accuracy: 0.001)
        XCTAssertEqual(meal.dr[2].account, "ضابط:كريم")
        XCTAssertEqual(meal.dr[2].amount, 33.34, accuracy: 0.001)
        XCTAssertEqual(meal.debitTotal, 100, accuracy: 0.001)
        XCTAssertTrue(meal.balanced)
        XCTAssertEqual(meal.creditTotal, 100, accuracy: 0.001)
    }

    /// The same rule for the gas a meal drew: the last man carries the odd piastre, and the
    /// cylinder's account is cleared by exactly the value that was consumed.
    func testGasConsumedPutsItsOddPiastreOnTheLastMan() {
        let use = BooksEngine.build("gasuse", input(amount: 100, eaters: ["أحمد", "محمود", "كريم"]))
        XCTAssertEqual(use.dr.count, 3)
        XCTAssertEqual(use.dr[0].amount, 33.33, accuracy: 0.001)
        XCTAssertEqual(use.dr[1].amount, 33.33, accuracy: 0.001)
        XCTAssertEqual(use.dr[2].amount, 33.34, accuracy: 0.001)
        XCTAssertEqual(use.cr.first?.amount ?? 0, 100, accuracy: 0.001, "the whole value consumed")
        XCTAssertTrue(use.balanced)
    }

    func testAMealNeedsSomeoneWhoAte() {
        let meal = BooksEngine.build("meal", input(item: "غدا", amount: 900))
        XCTAssertFalse(meal.ok)
        XCTAssertEqual(meal.error, "اختار مين أكل")
    }

    // MARK: the drawer count

    func testCountingTheDrawerPostsTheDifferenceEitherWay() {
        let short = BooksEngine.build("count", input(amount: 450, counted: 500))
        XCTAssertEqual(short.title, "عجز جرد 50")
        XCTAssertEqual(sides(short).0, ["خسائر"])
        XCTAssertEqual(sides(short).1, ["الخزنة"])
        XCTAssertEqual(short.debitTotal, 50, accuracy: 0.001)

        let over = BooksEngine.build("count", input(amount: 520, counted: 500))
        XCTAssertEqual(over.title, "زيادة جرد 20")
        XCTAssertEqual(sides(over).0, ["الخزنة"])
        XCTAssertEqual(sides(over).1, ["زيادة:جرد"])

        let same = BooksEngine.build("count", input(amount: 500, counted: 500))
        XCTAssertFalse(same.ok)
        XCTAssertEqual(same.error, "العدّ مطابق للمسجل، مفيش حركة")
    }

    /// Zero is a count. A drawer emptied out against a book of 500 is a 500 shortage, and refusing
    /// the zero left a month that opened with an empty drawer unable to record any count at all.
    func testAZeroCountPostsTheShortageItFinds() {
        let emptied = BooksEngine.build("count", input(amount: 0, counted: 500))
        XCTAssertTrue(emptied.ok, emptied.error)
        XCTAssertEqual(emptied.title, "عجز جرد 500")
        XCTAssertEqual(emptied.debitTotal, 500, accuracy: 0.001)

        // an empty drawer that matches an empty book moves nothing, and says so
        let matches = BooksEngine.build("count", input(amount: 0, counted: 0))
        XCTAssertFalse(matches.ok)
        XCTAssertEqual(matches.error, "العدّ مطابق للمسجل، مفيش حركة")

        // a count below zero is not a drawer
        let negative = BooksEngine.build("count", input(amount: -5, counted: 500))
        XCTAssertFalse(negative.ok)
        XCTAssertEqual(negative.error, "اكتب اللي عدّيته")
    }

    func testEveryTypeBalances() {
        let cases: [(String, BooksEngine.Input)] = [
            ("bas", input(officer: "أحمد", amount: 750)),
            ("pay", input(officer: "أحمد", amount: 100)),
            ("buyc", input(item: "أرز", amount: 300)),
            ("buycr", input(who: "مورد", item: "فراخ", amount: 400)),
            ("buycu", input(who: "عبدالوهاب", item: "طماطم", amount: 200)),
            ("spay", input(who: "مورد", amount: 150)),
            ("cuout", input(who: "عبدالوهاب", amount: 500)),
            ("cuin", input(who: "عبدالوهاب", amount: 120)),
            ("meal", input(item: "غدا", amount: 900, eaters: ["أحمد", "محمود"], guests: 1)),
            ("gasbuy", input(amount: 300)),
            ("gasuse", input(amount: 121, eaters: ["أحمد", "محمود", "كريم"])),
            ("waste", input(item: "طماطم", amount: 40)),
            ("short", input(who: "ابراهيم", amount: 100)),
            ("count", input(amount: 450, counted: 500))
        ]
        for (key, i) in cases {
            let built = BooksEngine.build(key, i)
            XCTAssertTrue(built.ok, "\(key) refused: \(built.error)")
            XCTAssertTrue(built.balanced, "\(key): \(built.debitTotal) vs \(built.creditTotal)")
        }
    }

    // MARK: reading the journal back

    /// The journal is read from the document in the shape the web app writes it, and the
    /// balances come out with the same signs the web app's bkSnap uses.
    func testReadingTheJournalBack() {
        let raw: [String: Any] = [
            "books": [
                "open": true,
                "entries": [
                    ["id": "e1", "d": "2026-12-01", "t": "كاش أول المدة",
                     "dr": [[BooksEngine.cash, 1000]], "cr": [[BooksEngine.equity, 1000]], "tag": "open"],
                    ["id": "e2", "d": "2026-12-02", "t": "أساسي الميس أحمد مستحق",
                     "dr": [[BooksEngine.officerPrefix + "أحمد", 750]],
                     "cr": [[BooksEngine.deposits, 750]], "tag": "ui"],
                    ["id": "e3", "d": "2026-12-03", "t": "دفعة من أحمد",
                     "dr": [[BooksEngine.cash, 100]], "cr": [[BooksEngine.officerPrefix + "أحمد", 100]], "tag": "ui"],
                    ["id": "e4", "d": "2026-12-04", "t": "عهدة لعبدالوهاب",
                     "dr": [[BooksEngine.custodyPrefix + "عبدالوهاب", 500]],
                     "cr": [[BooksEngine.cash, 500]], "tag": "ui"]
                ]
            ]
        ]
        XCTAssertTrue(BooksEngine.isOpen(raw))
        XCTAssertEqual(BooksEngine.entries(raw).count, 4)
        XCTAssertEqual(BooksEngine.balance(raw, BooksEngine.cash), 600, accuracy: 0.001)

        let snap = BooksEngine.snapshot(raw)
        XCTAssertEqual(snap.cash, 600, accuracy: 0.001)
        XCTAssertEqual(snap.custody, 500, accuracy: 0.001)
        XCTAssertEqual(snap.deposits, 750, accuracy: 0.001)
        XCTAssertEqual(snap.equity, 1000, accuracy: 0.001)
        XCTAssertEqual(snap.owedByOfficers, 650, accuracy: 0.001)   // 750 due less the 100 he paid
        XCTAssertEqual(snap.held, 1100, accuracy: 0.001)            // 600 in the box + 500 out on custody
        XCTAssertEqual(snap.claims, 650, accuracy: 0.001)
        XCTAssertEqual(snap.inflow, 1750, accuracy: 0.001)          // deposits 750 + equity 1000
        XCTAssertEqual(snap.difference, 0, accuracy: 0.001)
    }

    func testFlowReadsTheDrawerFirst() {
        let out = BooksEngine.build("cuout", input(who: "عبدالوهاب", amount: 500))
        let flow = BooksEngine.flow(BooksEngine.Entry(id: "", d: "", t: "", tag: "",
                                                      dr: out.dr, cr: out.cr))
        XCTAssertTrue(flow.from.hasPrefix("الخزنة"), flow.from)
        XCTAssertTrue(flow.to.contains("عهدة عبدالوهاب"), flow.to)

        let incoming = BooksEngine.build("pay", input(officer: "أحمد", amount: 100))
        let inFlow = BooksEngine.flow(BooksEngine.Entry(id: "", d: "", t: "", tag: "",
                                                        dr: incoming.dr, cr: incoming.cr))
        XCTAssertTrue(inFlow.to.hasPrefix("الخزنة"), inFlow.to)
    }

    func testAClosedJournalIsNotOpen() {
        XCTAssertFalse(BooksEngine.isOpen([:]))
        XCTAssertFalse(BooksEngine.isOpen(["books": ["open": false, "entries": []]]))
    }
}
