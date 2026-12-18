import XCTest
@testable import Sufra

/// التسليم: a handover that moves no money is not a handover, and an empty recipient is not the
/// drawer.
///
/// Both used to be written: zero went in as a handover with a record and no movement, and a blank
/// recipient fell into the «رجعت للخزنة» branch, so a field nobody filled put the money back in the
/// till by itself.
final class HandoverRulesTests: XCTestCase {

    func testZeroHandoverIsRefused() {
        let problem = HandoverRules.problem(from: "أحمد", to: "الخزنة", given: 0)
        XCTAssertEqual(problem, "اكتب المبلغ اللي اتسلّم — التسليم بصفر ما بينقلش فلوس.")
    }

    func testNegativeHandoverIsRefused() {
        XCTAssertNotNil(HandoverRules.problem(from: "أحمد", to: "الخزنة", given: -40))
    }

    func testEmptyRecipientIsRefused() {
        let problem = HandoverRules.problem(from: "أحمد", to: "   ", given: 60)
        XCTAssertEqual(problem, "اختار مين استلم — الخزنة اختيار، مش خانة فاضية.")
    }

    func testEmptySenderIsRefused() {
        XCTAssertNotNil(HandoverRules.problem(from: "", to: "الخزنة", given: 60))
    }

    func testHandingToHimselfIsRefused() {
        XCTAssertNotNil(HandoverRules.problem(from: "أحمد", to: "أحمد", given: 60))
    }

    /// The refusal is not silence: a real handover passes, to the drawer and to a person.
    func testRealHandoversPass() {
        XCTAssertNil(HandoverRules.problem(from: "أحمد", to: "الخزنة", given: 60))
        XCTAssertNil(HandoverRules.problem(from: "أحمد", to: "محمود", given: 60))
        XCTAssertNil(HandoverRules.problem(from: "الخزنة", to: "أحمد", given: 100))
    }

    // MARK: what the engine writes
    //
    // These read `HandoverEngine.movements`, which needs the balance engine: they run in CI only.

    func testNoCustodyRowIsWrittenForARefusedHandover() {
        XCTAssertTrue(HandoverEngine.movements(from: "أحمد", to: "الخزنة", given: 0,
                                               day: "2026-12-18", period: 3).isEmpty)
        XCTAssertTrue(HandoverEngine.movements(from: "أحمد", to: "", given: 60,
                                               day: "2026-12-18", period: 3).isEmpty)
    }

    func testARealHandoverMovesTheMoneyWhereItSays() throws {
        let back = try XCTUnwrap(HandoverEngine.movements(from: "أحمد", to: "الخزنة", given: 60,
                                                          day: "2026-12-18", period: 3).first)
        XCTAssertEqual(back["k"] as? String, "ret")
        XCTAssertEqual(back["who"] as? String, "أحمد")
        XCTAssertEqual((back["a"] as? Double) ?? -1, 60, accuracy: 0.001)

        let toPerson = try XCTUnwrap(HandoverEngine.movements(from: "أحمد", to: "محمود", given: 60,
                                                              day: "2026-12-18", period: 3).first)
        XCTAssertEqual(toPerson["k"] as? String, "tr")
        XCTAssertEqual(toPerson["to"] as? String, "محمود")

        let fromDrawer = try XCTUnwrap(HandoverEngine.movements(from: "الخزنة", to: "أحمد", given: 100,
                                                                day: "2026-12-18", period: 3).first)
        XCTAssertEqual(fromDrawer["k"] as? String, "adv")
        XCTAssertEqual(fromDrawer["who"] as? String, "أحمد")
    }
}
