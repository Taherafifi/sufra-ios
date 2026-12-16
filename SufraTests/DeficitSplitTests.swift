import XCTest
@testable import Sufra

/// Splitting a day's cash difference. The shares must add up to the difference exactly,
/// and the leftover piastres must not land on the same officer every time.
final class DeficitSplitTests: XCTestCase {

    private let officers = ["محمود", "سيد", "كريم"]

    func testSharesAddUpToTheDifferenceExactly() throws {
        for amount in [10.0, 0.07, 1.0, 33.33, 100.01] {
            for count in 1...7 {
                let names = (0..<count).map { "o\($0)" }
                let shares = DeficitSplit.even(amount, over: names)
                XCTAssertEqual(shares.count, count)
                let total = shares.reduce(0.0) { $0 + $1.amount }
                XCTAssertEqual(total, amount, accuracy: 0.0001, "\(amount) over \(count) must add up")
                for share in shares {
                    XCTAssertEqual((share.amount * 100).rounded(), share.amount * 100, accuracy: 0.0001,
                                   "every share is a whole number of piastres")
                }
            }
        }
    }

    func testSharesDifferByAtMostOnePiastre() throws {
        let shares = DeficitSplit.even(10, over: officers, seed: 0)
        let values = shares.map { $0.amount }
        XCTAssertEqual(values.max()! - values.min()!, 0.01, accuracy: 0.0001)
        XCTAssertEqual(values.filter { $0 == 3.34 }.count, 1)
        XCTAssertEqual(values.filter { $0 == 3.33 }.count, 2)
    }

    /// The bug this replaces: the web app gave the leftover piastre to the last name every
    /// single day. Over a run of days it has to move.
    func testTheLeftoverPiastreDoesNotStickToOneOfficer() throws {
        var takers: Set<String> = []
        for day in 1...6 {
            let seed = DeficitSplit.seed(for: "2026-12-\(String(format: "%02d", day))")
            let shares = DeficitSplit.even(10, over: officers, seed: seed)
            let taker = try XCTUnwrap(shares.max { $0.amount < $1.amount }?.name)
            takers.insert(taker)
            XCTAssertEqual(shares.map { $0.name }.sorted(), officers.sorted(), "everyone is still in the split")
        }
        XCTAssertEqual(takers.count, officers.count, "over six days each officer takes the extra piastre")
    }

    func testTheSameDayAlwaysGivesTheSameAnswer() throws {
        let seed = DeficitSplit.seed(for: "2026-12-15")
        let a = DeficitSplit.even(10, over: officers, seed: seed)
        let b = DeficitSplit.even(10, over: officers, seed: seed)
        XCTAssertEqual(a.map { $0.name }, b.map { $0.name })
        XCTAssertEqual(a.map { $0.amount }, b.map { $0.amount })
    }

    func testAnEvenDivisionLeavesNoLeftover() throws {
        let shares = DeficitSplit.even(9, over: officers, seed: 3)
        XCTAssertEqual(shares.map { $0.amount }, [3, 3, 3])
    }

    func testOneOfficerTakesTheWholeDifference() throws {
        let shares = DeficitSplit.even(7.25, over: ["محمود"])
        XCTAssertEqual(shares.count, 1)
        XCTAssertEqual(shares[0].amount, 7.25, accuracy: 0.0001)
    }

    func testNoOfficersMeansNothingToSplit() throws {
        XCTAssertTrue(DeficitSplit.even(10, over: []).isEmpty)
    }

    func testTheSignOfTheDifferenceIsIgnored() throws {
        let positive = DeficitSplit.even(10, over: officers, seed: 2)
        let negative = DeficitSplit.even(-10, over: officers, seed: 2)
        XCTAssertEqual(positive.map { $0.amount }, negative.map { $0.amount })
    }

    /// The seed the closing screen passes: a real date, not a guess.
    func testSeedComesFromTheDate() throws {
        XCTAssertEqual(DeficitSplit.seed(for: "2026-12-15"), 15 + 12 * 31)
        XCTAssertEqual(DeficitSplit.seed(for: ""), 0)
    }
}
