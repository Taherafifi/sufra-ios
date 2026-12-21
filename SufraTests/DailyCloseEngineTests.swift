import XCTest
@testable import Sufra

/// قفل اليوم كوحدة: the day's close out of the model, so its arithmetic can be read and tested
/// without a session. The rules are the ones the screen has always had — a difference worth writing
/// has to be allocated before the day is recorded, the allocation goes on the men as custody rows,
/// and a day has one record.
final class DailyCloseEngineTests: XCTestCase {

    private let today = "2026-12-17"
    private let now: Double = 1_766_000_000_000

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    /// A drawer of 1000 carried in, and two officers on the roll: the expected cash is the book's own
    /// figure, so a count of 1000 matches it and a count of 960 is forty short.
    private let fixture = """
    {"per":3,"perStart":"2026-12-01","cash0":1000,"ob":1000,
     "officers":[{"id":"o1","name":"سيد","req":100},{"id":"o2","name":"كريم","req":100}]}
    """

    private func result(_ json: String, count: Double?, allocation: [String: Double] = [:],
                        who: String = "طاهر") throws -> Result<DailyCloseEngine.Plan,
                                                                   DailyCloseEngine.Refusal> {
        let d = try doc(json)
        return DailyCloseEngine.plan(doc: d, raw: try raw(json), today: today, who: who,
                                     count: count, allocation: allocation,
                                     stockValue: StockEngine.compute(d).totalValue, now: now)
    }

    /// A count that matches the book writes the day with nothing to allocate: no custody row, no
    /// log line, and the difference at zero.
    func testAMatchingCountWritesTheDayWithNoAllocation() throws {
        let plan = try result(fixture, count: 1000).get()
        XCTAssertEqual(plan.days.count, 1, "one day, one record")
        XCTAssertEqual(plan.record["d"] as? String, today)
        XCTAssertEqual(plan.record["cnt"] as? Double ?? -1, 1000, accuracy: 0.001)
        XCTAssertEqual(plan.record["dg"] as? Double ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(plan.record["gap"] as? Double ?? -1, 0, accuracy: 0.001, "the card still balances")
        XCTAssertEqual(plan.record["by"] as? String, "طاهر")
        XCTAssertTrue(plan.custodies.isEmpty, "nothing to put on anybody")
        XCTAssertTrue(plan.log.isEmpty)
        XCTAssertEqual(plan.count ?? -1, 1000, accuracy: 0.001)
    }

    func testTheRefusalNamesWhatIsStillUnallocated() throws {
        guard case .failure(let why) = try result(fixture, count: 960) else {
            return XCTFail("a short count with no allocation was accepted")
        }
        XCTAssertEqual(why.why, "التوزيع مش مظبوط — الباقي 40 جنيه لازم يتوزّع")

        guard case .failure(let part) = try result(fixture, count: 960, allocation: ["سيد": 30]) else {
            return XCTFail("a partial allocation was accepted")
        }
        XCTAssertTrue(part.why.contains("الباقي 10"), part.why)
    }

    /// The allocation is written on the men as a custody row, and the card balances afterwards
    /// because the shortage now sits on somebody.
    func testTheAllocationIsWrittenOnTheMen() throws {
        let plan = try result(fixture, count: 960, allocation: ["سيد": 40]).get()
        XCTAssertEqual(plan.custodies.count, 1)
        let row = try XCTUnwrap(plan.custodies.first)
        XCTAssertEqual(row["k"] as? String, "adv", "a shortage is an advance the man owes")
        XCTAssertEqual(row["who"] as? String, "سيد")
        XCTAssertEqual(row["a"] as? Double ?? -1, 40, accuracy: 0.001)
        XCTAssertEqual(row["d"] as? String, today)
        XCTAssertEqual(row["by"] as? String, "طاهر")
        XCTAssertEqual(row["note"] as? String, "عجز عدّ الخزنة")
        XCTAssertEqual(plan.record["dg"] as? Double ?? -1, -40, accuracy: 0.001)
        XCTAssertEqual(plan.record["gap"] as? Double ?? -1, 0, accuracy: 0.001, "the row explains the difference")
        let spread = try XCTUnwrap(plan.record["sgs"] as? [[String: Any]])
        XCTAssertEqual(spread.count, 1)
        XCTAssertEqual(spread.first?["who"] as? String, "سيد")
        XCTAssertEqual(plan.log, "عجز عدّ الخزنة 40 جنيه — اتوزّع: سيد 40")
    }

    /// «الميس» in the allocation is the manager's own name on the row, the way the screen shows it.
    func testTheMessItselfIsWrittenUnderTheManagersName() throws {
        let plan = try result(fixture, count: 960, allocation: ["الميس": 40], who: "طاهر").get()
        XCTAssertEqual(plan.custodies.first?["who"] as? String, "طاهر")
    }

    /// Closing the same day twice leaves one record, replaced, not two.
    func testASecondCloseOfTheSameDayReplacesItsRecord() throws {
        let withADay = """
        {"per":3,"perStart":"2026-12-01","cash0":1000,"ob":1000,
         "officers":[{"id":"o1","name":"سيد","req":100},{"id":"o2","name":"كريم","req":100}],
         "days":[{"d":"2026-12-17","at":1,"cash":1000,"gap":0,"n":0,"cnt":1000}]}
        """
        let plan = try result(withADay, count: 1000).get()
        XCTAssertEqual(plan.days.count, 1, "one day, one record")
        XCTAssertEqual(plan.days.first?["at"] as? Double ?? -1, now, accuracy: 0.5, "and it is the new one")
    }

    /// No count at all is a day closed without a drawer figure: the record says so instead of
    /// pretending the drawer was counted at zero.
    func testADayWithoutACountRecordsNoFigure() throws {
        let plan = try result(fixture, count: nil).get()
        XCTAssertNil(plan.count)
        XCTAssertTrue(plan.record["cnt"] is NSNull, "no count, not a count of zero")
        XCTAssertTrue(plan.record["dg"] is NSNull)
        XCTAssertTrue(plan.custodies.isEmpty)
    }

    // MARK: - عجز فوق الألف (ران #298)

    /// A drawer of 63,629 and a count of 1,000: the gap is the 63,629 the screen left unallocated
    /// in run #298, with the split already pressed.
    private let bigFixture = """
    {"per":3,"perStart":"2026-12-01","cash0":64629,"ob":64629,
     "officers":[{"id":"o1","name":"سيد","req":100},{"id":"o2","name":"كريم","req":100}]}
    """

    /// The block writes `Theme.number`, so its shares arrive as «31,815». Read with `Double` that is
    /// `nil` and the allocation counts as zero; read with the one reader it is the gap itself.
    func testABigShortageIsReadFromTheTextTheBlockWrites() throws {
        let allocation = ["سيد": NumberText.plain(31_815), "كريم": NumberText.plain(31_814)]
        XCTAssertEqual(allocation["سيد"], "31,815", "the block's own text carries the separator")

        // الدليل إن الشكل القديم كان بيقرا صفر: Double على نفس النص = nil
        XCTAssertNil(Double("31,815"))

        XCTAssertEqual(DailyCloseEngine.allocationTotal(allocation), 63_629, accuracy: 0.005)
        XCTAssertEqual(DailyCloseEngine.remaining(deficit: -63_629, allocation: allocation),
                       0, accuracy: 0.005)
        XCTAssertTrue(DailyCloseEngine.allowsClose(deficit: -63_629, allocation: allocation),
                      "«اقفل اليوم» لازم يبقى متاح بعد التوزيع")
    }

    /// And the day is closed for real with that allocation: the record carries the 63,629 gap, two
    /// custody rows are written, and the card balances afterwards.
    func testTheDayClosesWithABigShortageAllocated() throws {
        let allocation = ["سيد": NumberText.plain(31_815), "كريم": NumberText.plain(31_814)]
        let numbers = allocation.mapValues { NumberField.read($0).value ?? 0 }
        XCTAssertEqual(numbers.values.reduce(0, +), 63_629, accuracy: 0.005,
                       "the same numbers the close sends to the engine")

        let plan = try result(bigFixture, count: 1_000, allocation: numbers).get()
        XCTAssertEqual(plan.record["dg"] as? Double ?? -1, -63_629, accuracy: 0.005)
        XCTAssertEqual(plan.custodies.count, 2, "every pound of the gap sits on a man")
        XCTAssertEqual(plan.custodies.compactMap { $0["a"] as? Double }.reduce(0, +),
                       63_629, accuracy: 0.005)
        XCTAssertEqual(plan.record["gap"] as? Double ?? -1, 0, accuracy: 0.005,
                       "the day is closed and the card balances")
        XCTAssertEqual(plan.days.count, 1, "one day, one record")
        XCTAssertEqual(plan.record["d"] as? String, today)
    }

    /// Half of a big gap is not a close: the button stays shut, so a half allocation cannot be
    /// mistaken for a finished one.
    func testHalfOfABigShortageKeepsTheDayOpen() {
        let allocation = ["سيد": NumberText.plain(31_815)]
        XCTAssertFalse(DailyCloseEngine.allowsClose(deficit: -63_629, allocation: allocation))
        XCTAssertEqual(DailyCloseEngine.remaining(deficit: -63_629, allocation: allocation),
                       31_814, accuracy: 0.005)
    }
}
