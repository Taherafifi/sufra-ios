import XCTest
@testable import Sufra

/// غاز الأنابيب: the two rules the database enforces, checked before the write so a refusal is a
/// sentence in Arabic with a way out. Nothing here ever writes a difference: a cylinder whose
/// figures do not add up is named with its amounts, and the man decides.
final class GasGuardTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    /// A cylinder whose cost is not what is left plus what the meals took is named, with the three
    /// figures and the difference, and the sentence ends at the screen that can fix it.
    func testACylinderThatDoesNotAddUpIsNamed() throws {
        let r = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":6000,"costCents":20000}],
         "meals":[{"id":"m1","gasCylinder":"c1","gasCents":9000}]}
        """)
        let hit = try XCTUnwrap(GasGuard.breaks(r).first)
        XCTAssertEqual(hit.cost, 200, accuracy: 0.001)
        XCTAssertEqual(hit.remaining, 60, accuracy: 0.001)
        XCTAssertEqual(hit.charged, 90, accuracy: 0.001)
        XCTAssertEqual(hit.difference, 50, accuracy: 0.001)
        XCTAssertTrue(hit.text.contains("200"), hit.text)
        XCTAssertTrue(hit.text.contains("50"), "the amount that would settle it: \(hit.text)")
        XCTAssertTrue(hit.text.contains("رجّع توزيع الغاز"), "and where to go: \(hit.text)")
    }

    /// A month that closed keeps its charges in the archive, so the cylinder still adds up the day
    /// after the close — the archived meals count.
    func testTheArchivedChargesCount() throws {
        let r = try raw("""
        {"per":4,
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":11000,"costCents":20000}],
         "arch":[{"id":"m1","gasCylinder":"c1","gasCents":9000}]}
        """)
        XCTAssertTrue(GasGuard.breaks(r).isEmpty)
    }

    /// A closed cylinder is not exempt: the database runs the same rule over every cylinder that
    /// carries a cost, so one closed with its remainder written to zero is a break, and the app has
    /// to say so rather than let the server refuse it later.
    func testAClosedCylinderMustStillAddUp() throws {
        let r = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0,"costCents":20000},
                         {"id":"c2","closed":false,"remainingCents":20000,"costCents":20000}]}
        """)
        let hit = try XCTUnwrap(GasGuard.breaks(r).first)
        XCTAssertEqual(hit.cylinderID, "c1")
        XCTAssertEqual(hit.difference, 200, accuracy: 0.001)
    }

    /// The parking helper is wired into the save (item 27): the database counts `waiting` as open,
    /// and a waiting cylinder keeps its whole value, so the gas balance is exactly the same after
    /// the save parks it.
    func testAnExtraLiveCylinderIsParkedAndNothingMoves() throws {
        let r = try raw("""
        {"per":3,"cash0":0,
         "gasCylinders":[{"id":"a","closed":false,"remainingCents":12000,"costCents":20000},
                         {"id":"b","closed":false,"remainingCents":30000,"costCents":30000}]}
        """)
        let parked = try XCTUnwrap(GasGuard.parked(r))
        // The one in use is the one that was open first, not the last row in the document: the
        // extra cylinders are the later buys, and parking the first one would take the gas away
        // from the meals drawing on it and start a cylinder nobody has touched. So b is the one
        // that waits and a stays live — the same rule the item-27 fix put in `dropFirst`.
        XCTAssertEqual(parked.ids, ["b"], "the cylinder bought later is the one that waits")
        let before = try doc(r)
        let after = try doc(parked.doc)
        XCTAssertEqual(BalanceEngine.gasBalance(after), BalanceEngine.gasBalance(before),
                       accuracy: 0.001, "no pound moves: the parked cylinder still counts")
        XCTAssertEqual(BalanceEngine.gasBalance(after), 420, accuracy: 0.001)
        XCTAssertEqual(GasSource.active(after)?.id, "a")
    }

    /// Parking is never silent: the notice names the cylinders that are waiting their turn, and the
    /// suffix is what the screens show, not the whole id.
    func testTheParkedNoteNamesTheCylinders() {
        let note = GasGuard.parkedNote(["cyl-0001-abcd", "cyl-0002-wxyz"])
        XCTAssertTrue(note.contains("abcd"), note)
        XCTAssertTrue(note.contains("wxyz"), note)
        XCTAssertTrue(note.contains("مستنية دورها"), note)
        XCTAssertTrue(note.contains("رصيد الغاز"), "and says no money moved: \(note)")
    }

    /// A meal that names a cylinder and carries no `gasCents` yet is a mark, not money: parking that
    /// cylinder would leave the mark pointing at a waiting one, which the database refuses. The save
    /// asks this before it parks anything.
    func testACylinderTheMealsAreStillMarkedOnIsCounted() throws {
        let r = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"a","closed":false,"remainingCents":12000,"costCents":20000},
                         {"id":"b","closed":false,"remainingCents":30000,"costCents":30000}],
         "meals":[{"id":"m1","gasCylinder":"b"},{"id":"m2","gasCylinder":"b"},
                  {"id":"m3","gasCylinder":"a","gasCents":9000}]}
        """)
        let marked = GasGuard.pending(r)
        XCTAssertEqual(marked["b"], 2, "two meals are marked on b and their gas was never spread")
        XCTAssertNil(marked["a"], "a meal whose gas was spread is money, not a mark")
    }

    /// The third refusal the database can send: a parked cylinder with meals still waiting on it, or
    /// no active cylinder at all. Both get a sentence that names what is wrong and where to fix it.
    func testAnUnsettledCylinderIsAnsweredInArabic() throws {
        let message = "new row violates check constraint \"gas_unsettled_not_open\""
        let parkedWithMeals = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":20000,"costCents":20000},
                         {"id":"c2","closed":false,"waiting":true,"remainingCents":30000,"costCents":30000}],
         "meals":[{"id":"m1","gasCylinder":"c2"}]}
        """)
        let first = try XCTUnwrap(GasGuard.refusal(message, raw: parkedWithMeals))
        XCTAssertTrue(first.contains("c2"), "the cylinder is named: \(first)")
        XCTAssertTrue(first.contains("غاز الأنبوبة"), "and the screen that fixes it: \(first)")

        let noActive = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0,"costCents":0},
                         {"id":"c2","closed":false,"waiting":true,"remainingCents":30000,"costCents":30000}]}
        """)
        let second = try XCTUnwrap(GasGuard.refusal(message, raw: noActive))
        XCTAssertTrue(second.contains("مفيش أنبوبة شغالة"), second)
    }

    /// And the server's own refusal of either rule comes back as Arabic with the figures, never as
    /// the database's words.
    func testAGasRefusalIsAnsweredInArabic() throws {
        let r = try raw("""
        {"per":3,
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":6000,"costCents":20000}],
         "meals":[{"id":"m1","gasCylinder":"c1","gasCents":9000}]}
        """)
        let message = "new row for relation \"battalion_data\" violates check constraint \"gas_conservation\""
        let text = try XCTUnwrap(GasGuard.refusal(message, raw: r))
        XCTAssertTrue(text.contains("مش متوازن"), text)
        XCTAssertNil(GasGuard.refusal("some other failure", raw: r))

        let open = try XCTUnwrap(GasGuard.refusal("violates check constraint \"gas_multiple_open\"", raw: r))
        XCTAssertTrue(open.contains("أكتر من أنبوبة"), open)
    }
}
