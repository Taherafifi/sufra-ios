import XCTest
@testable import Sufra

/// إرسال الكشوف: the per-officer mark the month close reads. One stamp per officer, kept when
/// another is marked, and the count that tells him who is still owed a statement.
final class StatementsEngineTests: XCTestCase {

    private func officers(_ json: String) throws -> [Officer] {
        try JSONDecoder().decode([Officer].self, from: Data(json.utf8))
    }

    private let two = """
    [{"id":"o1","name":"محمود","ph":"0100"},{"id":"o2","name":"سيد","ph":""}]
    """


    // MARK: - جدول التكافؤ: الشاشة والورق على نفس أرقام المحرّك (docs/EQUIVALENCE-TABLE.md)

    private func row(own: Double = 300, nc: Double = 200, gas: Double = 50,
                     share: Double = 260, opening: Double = 40, paid: Double = 100,
                     feePaid: Double = 20, takenBack: Double = 0,
                     standing: Double = 100) -> AccountRow {
        let total = own + nc + opening
        return AccountRow(officerID: "o1", name: "محمود", own: own, meals: own, gas: gas, nc: nc,
                          share: share, opening: opening, paid: paid, total: total,
                          balance: total - paid, feePaid: feePaid, takenBack: takenBack,
                          standing: standing)
    }

    /// شرط الناظر الأول: «أكل مدعوم» = `share − nc` سطر مستقل على الشاشة، مش مدموج في صف تاني.
    func testTheSubsidisedMealIsItsOwnLineOnTheScreen() {
        let lines = StatementEngine.lines(row(nc: 200, share: 260))
        let line = lines.first { $0.label == "نصيب المدعوم" }
        XCTAssertNotNil(line, "السطر موجود باسمه: \(lines.map { $0.label })")
        XCTAssertEqual(line?.value ?? -1, 60, accuracy: 0.001, "share − nc = 260 − 200")
        XCTAssertEqual(line?.isTotal, false, "جزء مش إجمالي")
    }

    /// الورق بيجمع النثريات والغاز في رقم واحد (`row.nc`)، والشاشة بتفصلهم سطرين — والمجموع لازم
    /// يرجع نفس الرقم، وإلا يبقى الورق والشاشة بيقولوا حاجتين.
    func testTheScreensIncidentalsPlusGasAreThePapersSingleFigure() {
        let r = row(nc: 200, gas: 50)
        let lines = StatementEngine.lines(r)
        let incidentals = lines.first { $0.label == "نثرياته" }?.value ?? -1
        let gas = lines.first { $0.label == "غازُه" }?.value ?? -1
        XCTAssertEqual(incidentals, 150, accuracy: 0.001, "نثرياته بلا غاز")
        XCTAssertEqual(gas, 50, accuracy: 0.001)
        XCTAssertEqual(incidentals + gas, r.nc, accuracy: 0.001, "والمجموع = رقم الورق")
    }

    /// كل صف في الشاشة بياخد رقمه من المحرّك، مش من حساب تاني: الإجمالي، المدفوع، الرسوم،
    /// اللي أخده وقت التصفية، والمتبقي.
    func testEveryScreenLineCarriesTheEngineFigure() {
        let r = row(paid: 100, feePaid: 20, takenBack: 30, standing: -70)
        let lines = StatementEngine.lines(r)
        XCTAssertEqual(lines.first { $0.label == "الإجمالي" }?.value ?? -1, r.total, accuracy: 0.001)
        XCTAssertEqual(lines.first { $0.label == "المدفوع" }?.value ?? -1, r.paid, accuracy: 0.001)
        XCTAssertEqual(lines.first { $0.label == "أساسي الميس اللي دفعه" }?.value ?? -1, r.feePaid, accuracy: 0.001)
        XCTAssertEqual(lines.first { $0.label == "اللي أخده وقت التصفية" }?.value ?? -1, r.takenBack, accuracy: 0.001,
                       "السطر اللي الورق مالوش مقابل — مسجّل «ناقص» في الجدول")
        XCTAssertEqual(lines.first { $0.label == "المتبقي له" }?.value ?? -1, 70, accuracy: 0.001,
                       "له: القيمة المطلقة، والورق بيكتبها بالكلام")
        XCTAssertEqual(lines.first { $0.label == "رصيد مرحّل ومبالغ افتتاحية" }?.value ?? -1, r.opening, accuracy: 0.001)
    }

    /// كارت التقفيل فيه رقمين مختلفين اسمهم «مرحّل»، ومينفعش يتخلطوا:
    ///
    /// ١. **المرحّل الداخل** — `card.carried`، ومصدره `BattalionData.carried` (مفتاح `ob` في الملف)،
    ///    يعني «رصيد مرحّل من الشهر اللي فات (فلوس الميس)»: رقم التقفيل اللي قبله هو اللي كتبه،
    ///    ومالوش أي علاقة بباقي غاز أو نثريات الشهر ده.
    /// ٢. **غاز ونثريات الشهر ده** — سطرين مستقلين في ليّا («غاز متبقي في الأنبوبة» و«نثريات
    ///    متبقية»)، وبيتحوّلوا لمرحّل الشهر الجاي وقت التقفيل: `MonthCloseEngine` بيحسب المرحّل
    ///    الجديد = كاش + بضاعة + نثريات + غاز + عهد + عجز + اللي على الناس − الموردين.
    ///
    /// فالفيكستشر ده مرحّله الداخل ٢٥٠ (مش ٩٠ + ٤٠)، والغاز والنثريات باينين بسطرين في ليّا.
    func testTheClosingCardKeepsTheCarriedApartFromTheGasAndMisc() throws {
        let json = """
        {"per":3, "perStart":"2026-12-01", "cash0":0, "ob":250,
         "officers":[{"id":"o1","name":"محمود"}],
         "mst":{"b|صابون":{"src":"b","item":"صابون","unit":"قطعه","q":5,"v":100}},
         "mrem":{"b|صابون":2},
         "gasCylinders":[{"closed":false,"remainingCents":9000}]}
        """
        let d = try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        let c = BalanceEngine.closingCard(d, stockValue: StockEngine.compute(d).totalValue, counted: nil)
        let gas = BalanceEngine.gasBalance(d)
        XCTAssertEqual(gas, 90, accuracy: 0.01, "باقي الأنبوبة")
        let misc = BalanceEngine.recon(d, stockValue: StockEngine.compute(d).totalValue).miscRemaining
        XCTAssertEqual(misc, 40, accuracy: 0.01, "٢ من ٥ صابون")
        XCTAssertEqual(c.carried, 250, accuracy: 0.01,
                       "المرحّل الداخل = `ob` اللي في الملف، مش غاز + نثريات (٩٠ + ٤٠)")
        let gasLine = c.liyya.first { $0.label.contains("غاز") }
        XCTAssertNotNil(gasLine, "الغاز سطر في ليّا: \(c.liyya.map { $0.label })")
        XCTAssertEqual(gasLine?.value ?? -1, 90, accuracy: 0.01)
        let miscLine = c.liyya.first { $0.label.contains("نثريات") }
        XCTAssertNotNil(miscLine, "النثريات سطر في ليّا: \(c.liyya.map { $0.label })")
        XCTAssertEqual(miscLine?.value ?? -1, 40, accuracy: 0.01)
    }

    func testTheStampIsADateAndTime() {
        let stamp = StatementsEngine.stamp(Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(stamp.count, 16, stamp)
        XCTAssertTrue(stamp.contains(" "), stamp)
        XCTAssertEqual(stamp.prefix(4), "2027", "the year comes first, so it sorts")
    }

    func testOneMarkDoesNotDisturbAnother() throws {
        let first = StatementsEngine.marked(["sent": ["o2": "2026-12-15 09:00"]],
                                            officerID: "o1", stamp: "2026-12-16 10:00")
        let map = StatementsEngine.sent(first)
        XCTAssertEqual(map["o1"], "2026-12-16 10:00")
        XCTAssertEqual(map["o2"], "2026-12-15 09:00", "the other officer keeps his")
    }

    /// The count is the officers whose statement has no mark, and «تمام» when there are none left.
    func testTheCountIsWhatIsStillOwed() throws {
        let roll = try officers(two)
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: [:]).map { $0.id }, ["o1", "o2"])
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: [:]), "2 لسه")
        let partly = ["o1": "2026-12-16 10:00"]
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: partly).map { $0.id }, ["o2"])
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: partly), "1 لسه")
        let all = ["o1": "2026-12-16 10:00", "o2": "2026-12-16 10:00"]
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: all), "تمام — كل الكشوف اتبعتت")
    }

    /// A mark is one officer's, and it can be taken back without touching anyone else's.
    func testAMarkIsOneOfficersAndCanBeTakenBack() throws {
        let roll = try officers(two)
        let one = StatementsEngine.marked([:], officerID: "o1", stamp: "2026-12-16 11:00")
        XCTAssertEqual(StatementsEngine.sent(one).count, 1)
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(one)).map { $0.id },
                       ["o2"])

        let second = StatementsEngine.marked(one, officerID: "o2", stamp: "2026-12-16 11:30")
        XCTAssertEqual(StatementsEngine.sent(second)["o1"], "2026-12-16 11:00")
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(second)).count, 0)

        let back = StatementsEngine.cleared(second, officerID: "o2")
        XCTAssertEqual(StatementsEngine.sent(back)["o1"], "2026-12-16 11:00")
        XCTAssertNil(StatementsEngine.sent(back)["o2"])
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(back)).map { $0.id },
                       ["o2"])
    }

    /// A document with no marks at all, and one whose marks are not text, read as empty.
    func testADocumentWithoutMarksReadsEmpty() {
        XCTAssertTrue(StatementsEngine.sent([:]).isEmpty)
        XCTAssertTrue(StatementsEngine.sent(["sent": ["o1": 5]]).isEmpty)
    }

    /// Two officers with the same name get two files. One file for both meant the second write
    /// replaced the first, and both rows went on pointing at it.
    func testTwoOfficersWithTheSameNameGetTwoFiles() {
        let first = StatementsEngine.fileName(name: "محمود", officerID: "o1")
        let second = StatementsEngine.fileName(name: "محمود", officerID: "o2")
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(first.hasPrefix("كشف-محمود"), first)
        XCTAssertTrue(first.hasSuffix(".pdf"), first)
        XCTAssertEqual(StatementsEngine.fileName(name: "محمود", officerID: "o1"), first,
                       "the same officer always lands on the same file")
        XCTAssertFalse(StatementsEngine.fileName(name: "أ/ب", officerID: "o1").contains("/"),
                       "a slash in a name is not a folder")
    }

    // MARK: - a mark only stands for the statement it was built on

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let month = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}]}
    """

    private let monthWithAPayment = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "pays":[{"id":"p1","o":"o1","a":100,"d":"2026-12-16"}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"]}]}
    """

    /// A mark stops counting when the figures it was built on move: the close's step would
    /// otherwise say a statement went out for numbers nobody has seen.
    func testAMarkGoesStaleWhenTheFiguresChange() throws {
        let before = try doc(month)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first { $0.officerID == "o1" })
        let mark = StatementsEngine.mark(stamp: "2026-12-16 10:00",
                                         fingerprint: StatementsEngine.fingerprint(row))
        let raw = StatementsEngine.marked([:], officerID: "o1", stamp: mark)
        XCTAssertTrue(StatementsEngine.isCurrent(StatementsEngine.sent(raw)["o1"],
                                                 fingerprint: StatementsEngine.fingerprint(row)))
        XCTAssertEqual(StatementsEngine.current(raw, rows: [row]).count, 1)
        XCTAssertEqual(StatementsEngine.display(mark), "2026-12-16 10:00", "the row still shows a date")

        let after = try doc(monthWithAPayment)
        let moved = try XCTUnwrap(BalanceEngine.accounts(after).rows.first { $0.officerID == "o1" })
        XCTAssertNotEqual(StatementsEngine.fingerprint(moved), StatementsEngine.fingerprint(row),
                          "a payment moved his account")
        XCTAssertFalse(StatementsEngine.isCurrent(StatementsEngine.sent(raw)["o1"],
                                                  fingerprint: StatementsEngine.fingerprint(moved)))
        XCTAssertTrue(StatementsEngine.current(raw, rows: [moved]).isEmpty,
                      "the mark is not this statement's")
    }

    /// A mark written before fingerprints existed carries none, and reads stale rather than green.
    func testAMarkWithNoFingerprintReadsStale() throws {
        let row = try XCTUnwrap(BalanceEngine.accounts(try doc(month)).rows.first { $0.officerID == "o1" })
        XCTAssertFalse(StatementsEngine.isCurrent("2026-12-16 10:00",
                                                  fingerprint: StatementsEngine.fingerprint(row)))
        XCTAssertFalse(StatementsEngine.isCurrent(nil, fingerprint: StatementsEngine.fingerprint(row)))
        XCTAssertTrue(StatementsEngine.current(["sent": ["o1": "2026-12-16 10:00"]],
                                               rows: [row]).isEmpty)
    }
}
