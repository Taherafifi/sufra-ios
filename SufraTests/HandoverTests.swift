import XCTest
@testable import Sufra

/// تسليم: the movement records the money that actually moved, and nothing else. What he did not hand
/// over is still in his hand — that is exactly where the claim on him sits — so it is written on the
/// movement's own note and never as a second advance, which charged him the same pounds twice: once
/// as custody he never gave up and once as a shortage he owes.
final class HandoverTests: XCTestCase {

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    /// He holds 100, hands over 60, and is 40 short: his custody reads 40, not 80.
    func testAShortHandoverLeavesOnlyTheShortfallInHisHand() throws {
        let held: [[String: Any]] = [["k": "adv", "who": "محمود", "a": 100.0, "d": "2026-12-02", "p": 3]]
        let note = HandoverEngine.shortfallNote(expected: 100, given: 60, reason: "نايم")
        let moved = HandoverEngine.movements(from: "محمود", to: "الخزنة", given: 60,
                                             day: "2026-12-10", period: 3, shortfallNote: note)
        let d = try doc(["per": 3, "cash0": 0, "cl": held + moved])

        XCTAssertEqual(BalanceEngine.custodyBalance(d, "محمود"), 40, accuracy: 0.001,
                       "nothing in his hand but the 40 he still owes")
        XCTAssertEqual(BalanceEngine.custodyHeld(d), 40, accuracy: 0.001,
                       "and «عهد بره الخزنة» on the card is the same 40")
        XCTAssertEqual(d.custodies.filter { $0.who == "محمود" }.count, 2,
                       "one advance and one hand-back: the shortfall is not a third row")

        let back = try XCTUnwrap(moved.first)
        XCTAssertEqual(back["a"] as? Double ?? 0, 60, accuracy: 0.001,
                       "the row carries what moved, not what was expected")
        let written = back["note"] as? String ?? ""
        XCTAssertTrue(written.contains("عجز 40"), "and says what was short: \(written)")
        XCTAssertTrue(written.contains("نايم"), "and why: \(written)")
    }

    /// A handover between two people moves the custody once, out of one hand and into the other.
    func testAHandoverBetweenTwoPeopleMovesItOnce() throws {
        let d = try doc(["per": 3, "cash0": 0,
                         "cl": HandoverEngine.movements(from: "محمود", to: "سيد", given: 60,
                                                       day: "2026-12-10", period: 3)])
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "محمود"), -60, accuracy: 0.001,
                       "the 60 left his hand")
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "سيد"), 60, accuracy: 0.001,
                       "and arrived in the other's")
        XCTAssertEqual(BalanceEngine.custodyHeld(d), 0, accuracy: 0.001,
                       "the mess holds the same money it held before")
    }

    /// Money handed out of the drawer is an advance on the man who took it, and it leaves the till.
    func testMoneyOutOfTheDrawerIsAnAdvanceOnTheMan() throws {
        let d = try doc(["per": 3, "cash0": 500,
                         "cl": HandoverEngine.movements(from: "الخزنة", to: "سيد", given: 60,
                                                       day: "2026-12-10", period: 3)])
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "سيد"), 60, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(d), 440, accuracy: 0.001, "and it left the till")
    }
}
