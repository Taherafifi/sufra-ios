import XCTest
@testable import Sufra

/// تذكير الأنبوبة: the counter, the learned life and the reset, the way the web app keeps them
/// (index.html:1244-1249).
final class GasReminderTests: XCTestCase {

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

    /// The counter is the meals recorded after the stamp, and a meal with no stamp of its own is
    /// not counted.
    func testTheCounterCountsMealsRecordedAfterTheStamp() throws {
        let d = try doc("""
        {"per":3,"gasRem":{"at":1000,"life":0,"snooze":0},
         "meals":[{"id":"m1","date":"2026-12-01","total":100,"eaters":["o1"],"at":500},
                  {"id":"m2","date":"2026-12-02","total":100,"eaters":["o1"],"at":1000},
                  {"id":"m3","date":"2026-12-03","total":100,"eaters":["o1"],"at":2000},
                  {"id":"m4","date":"2026-12-04","total":100,"eaters":["o1"]}]}
        """)
        XCTAssertEqual(GasReminderEngine.count(d), 2, "m2 at the stamp and m3 after it")
        XCTAssertEqual(GasReminderEngine.state(d).n, 2)
    }

    /// 20 and 25 meals until a cylinder's life is learned, then 80% of it and the life itself.
    func testTheThresholdsComeFromTheLearnedLife() throws {
        XCTAssertEqual(GasReminderEngine.thresholds(life: 0).t1, 20)
        XCTAssertEqual(GasReminderEngine.thresholds(life: 0).t2, 25)
        XCTAssertEqual(GasReminderEngine.thresholds(life: 30).t1, 24)
        XCTAssertEqual(GasReminderEngine.thresholds(life: 30).t2, 30)
        // a short life still leaves room between the two
        XCTAssertEqual(GasReminderEngine.thresholds(life: 4).t1, 3)
        XCTAssertEqual(GasReminderEngine.thresholds(life: 4).t2, 4)
    }

    /// The reminder is quiet below the first threshold, asks at it, and says the cylinder is done
    /// at the second; «لسه شغالة» keeps it quiet until the next round number.
    func testTheLevelAndTheSnooze() throws {
        func withMeals(_ n: Int, snooze: Double = 0) -> String {
            let meals = (0..<n).map { "{\"id\":\"m\($0)\",\"date\":\"2026-12-02\",\"total\":10,\"eaters\":[\"o1\"],\"at\":5000}" }
            return "{\"per\":3,\"gasRem\":{\"at\":1000,\"life\":0,\"snooze\":\(snooze)},\"meals\":[\(meals.joined(separator: ","))]}"
        }
        XCTAssertEqual(GasReminderEngine.state(try doc(withMeals(19))).level, 0)
        XCTAssertFalse(GasReminderEngine.state(try doc(withMeals(19))).shown)
        XCTAssertEqual(GasReminderEngine.state(try doc(withMeals(20))).level, 1)
        XCTAssertTrue(GasReminderEngine.state(try doc(withMeals(20))).shown)
        XCTAssertEqual(GasReminderEngine.state(try doc(withMeals(25))).level, 2)
        // pushed away to 30: quiet at 25, back at 30
        XCTAssertFalse(GasReminderEngine.state(try doc(withMeals(25, snooze: 30))).shown)
        XCTAssertTrue(GasReminderEngine.state(try doc(withMeals(30, snooze: 30))).shown)
        XCTAssertEqual(GasReminderEngine.next(22, 25), 25, "below the threshold, quiet until it")
        XCTAssertEqual(GasReminderEngine.next(25, 25), 30, "at the threshold, the next ten")
        XCTAssertEqual(GasReminderEngine.next(30, 25), 40, "a round number itself still moves on")
        XCTAssertEqual(GasReminderEngine.next(31, 25), 40)
    }

    /// A change after three meals or more teaches the life; fewer does not. The stamp moves and
    /// the reminder is quiet again either way.
    func testAChangeTeachesTheLifeAndMovesTheStamp() throws {
        let json = """
        {"per":3,"gasRem":{"at":1000,"life":0,"snooze":40},
         "meals":[{"id":"m1","date":"2026-12-02","total":10,"eaters":["o1"],"at":2000},
                  {"id":"m2","date":"2026-12-03","total":10,"eaters":["o1"],"at":3000},
                  {"id":"m3","date":"2026-12-04","total":10,"eaters":["o1"],"at":4000}]}
        """
        let d = try doc(json)
        let changed = try decode(try XCTUnwrap(GasReminderEngine.changed(try raw(json), doc: d, at: 9000,
                                                                       day: "2026-12-17")))
        XCTAssertEqual(changed.gasReminder?.life ?? -1, 3, accuracy: 0.001, "three meals teach the life")
        XCTAssertEqual(changed.gasReminder?.at ?? -1, 9000, accuracy: 0.001)
        XCTAssertEqual(changed.gasReminder?.snooze ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(GasReminderEngine.count(changed), 0, "and the count starts again")

        let two = """
        {"per":3,"gasRem":{"at":1000,"life":0,"snooze":0},
         "meals":[{"id":"m1","date":"2026-12-02","total":10,"eaters":["o1"],"at":2000},
                  {"id":"m2","date":"2026-12-03","total":10,"eaters":["o1"],"at":3000}]}
        """
        let small = try decode(GasReminderEngine.resetting(try raw(two), doc: try doc(two), at: 9000))
        XCTAssertEqual(small.gasReminder?.life ?? -1, 0, accuracy: 0.001, "two meals do not")
        XCTAssertEqual(small.gasReminder?.at ?? -1, 9000, accuracy: 0.001)
    }

    /// A month close clears the meals, so the counter reads zero; the learned life is left alone.
    func testACloseResetsTheCounterAndLeavesTheLifeAlone() throws {
        let json = """
        {"per":3,"perStart":"2026-12-01","cash0":0,"gasRem":{"at":1000,"life":22,"snooze":0},
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"at":2000},
                  {"id":"m2","date":"2026-12-03","total":100,"eaters":["o1"],"at":3000}]}
        """
        let before = try doc(json)
        XCTAssertEqual(GasReminderEngine.count(before), 2)
        let folded = try XCTUnwrap(MonthCloseEngine.fold(try raw(json), doc: before,
                                                         today: "2026-12-17", label: "شهر 3"))
        let after = try decode(folded)
        XCTAssertEqual(GasReminderEngine.count(after), 0, "the meals are gone, so the counter is zero")
        XCTAssertEqual(after.gasReminder?.life ?? -1, 22, accuracy: 0.001, "and the learned life stays")
        XCTAssertEqual(after.gasReminder?.at ?? -1, 1000, accuracy: 0.001, "the stamp is untouched")
    }

    /// The stamp goes through the one reader (item 264): a stamp written in Arabic digits is a
    /// stamp, and a stamp the reader refuses is not «stamped at zero» — the counter starts instead
    /// of a refused figure standing in for a real one.
    func testTheStampIsReadByTheOneReader() throws {
        let arabic = try raw(#"{"per":3,"gasRem":{"at":"٢٠٠٠","life":0,"snooze":0}}"#)
        XCTAssertNil(GasReminderEngine.started(arabic, at: 5000),
                     "a stamp written in Arabic digits is a stamp: the counter is already started")
        let european = try raw(#"{"per":3,"gasRem":{"at":"1.234,5","life":0,"snooze":0}}"#)
        XCTAssertNotNil(GasReminderEngine.started(european, at: 5000),
                        "a stamp the reader refuses is not a stamp at zero: the counter starts")
        let none = try raw(#"{"per":3}"#)
        XCTAssertNotNil(GasReminderEngine.started(none, at: 5000))
    }

}
