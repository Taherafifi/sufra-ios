import XCTest
@testable import Sufra

/// The pools spread by the month — النثريات and الأكل المدعوم — follow the days a man was here: a
/// full share is the pool over the men on the books, a man who joined mid-month takes his days of
/// one, and what his days do not cover stays with the men who were there all month.
final class JoinShareTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let five = """
    {"per":3,"perStart":"2026-12-01","fee":100,"cash0":0,
     "officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب"},{"id":"o3","name":"ج"},
                 {"id":"o4","name":"د"},{"id":"o5","name":"ه"}],
     "buys":[{"id":"b1","item":"صابون","unit":"علبة","qty":1,"total":80,"paid":80,"k":"m","p":3,"d":"2026-12-02"}]}
    """

    /// Nobody joined mid-month: the split is the plain one, piastre for piastre.
    func testWithNoJoinerTheSplitIsThePlainOne() throws {
        let d = try doc(five)
        let ids = d.officers.map { $0.id }
        let weights = ids.reduce(into: [String: Double]()) { $0[$1] = 1 }
        let weighted = BooksEngine.weightedPiastreShares(80, ids: ids, weights: weights)
        let plain = BooksEngine.piastreShares(80, count: ids.count)
        for (i, id) in ids.enumerated() {
            XCTAssertEqual(weighted[id] ?? -1, plain[i], accuracy: 0.001)
        }
        XCTAssertEqual(weighted.values.reduce(0, +), 80, accuracy: 0.001)
    }

    /// Joined on the 15th of a period that opened on the 1st and has run to the 21st: seven of the
    /// twenty-one days it actually ran, so a third of a full share — not 17/31 of a calendar month.
    /// The five who were there all along take the rest, and the pool still adds up to itself.
    func testAMidMonthJoinerTakesHisDaysOfAFullShare() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01","fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب"},{"id":"o3","name":"ج"},
                     {"id":"o4","name":"د"},{"id":"o5","name":"ه"},
                     {"id":"o6","name":"و","from":"2026-12-15"}],
         "buys":[{"id":"b1","item":"صابون","unit":"علبة","qty":1,"total":80,"paid":80,"k":"m","p":3,"d":"2026-12-02"}]}
        """)
        let accounts = BalanceEngine.accounts(d, today: "2026-12-21")
        let byID = Dictionary(uniqueKeysWithValues: accounts.rows.map { ($0.officerID, $0.nc) })
        XCTAssertEqual(byID["o6"] ?? -1, 4.44, accuracy: 0.005, "7/21 of a full share")
        XCTAssertEqual(byID["o1"] ?? -1, 15.11, accuracy: 0.005)
        XCTAssertEqual(byID.values.reduce(0, +), 80, accuracy: 0.005, "the pool still adds up")
        XCTAssertGreaterThan(byID["o1"] ?? 0, 80.0 / 6.0, "the men who stayed carry his uncovered days")
    }

    /// The days he served move money between the men and never out of the pool: a joiner with no
    /// days at all leaves the whole pool with the men who were there.
    func testAJoinerWithNoDaysLeavesThePoolToTheOthers() throws {
        let ids = ["o1", "o2", "o3"]
        let shares = BooksEngine.weightedPiastreShares(90, ids: ids, weights: ["o1": 1, "o2": 1, "o3": 0])
        XCTAssertEqual(shares["o3"] ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(shares["o1"] ?? 0, 45, accuracy: 0.001)
        XCTAssertEqual(shares.values.reduce(0, +), 90, accuracy: 0.001)
    }

    /// Meal-borne costs are not touched by this rule: a man's own meal, its gas and the waste over
    /// the meals still follow what he actually ate.
    func testMealCostsStillFollowWhatHeAte() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01","fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب","from":"2026-12-20"}],
         "meals":[{"id":"m1","d":"2026-12-05","t":"l","eaters":["o1"],"total":60}]}
        """)
        let accounts = BalanceEngine.accounts(d)
        let o2 = accounts.rows.first { $0.officerID == "o2" }
        XCTAssertEqual(o2?.own ?? -1, 0, accuracy: 0.001, "he ate nothing")
        let o1 = accounts.rows.first { $0.officerID == "o1" }
        XCTAssertEqual(o1?.own ?? -1, 60, accuracy: 0.001)
    }
}
