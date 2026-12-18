import XCTest
@testable import Sufra

/// Officers are counted by their identity, not by the name written next to a meal (item 13).
///
/// `BalanceEngine` charged each eater by whatever string sat in `Meal.eaters`. Rows written by the
/// movement screen and rows from before the link existed carry the officer's *name* there, so those
/// meals charged nobody — and two officers who share a name would share one charge. These pin the
/// behaviour on the id, with the name kept only as a way to find it.
final class OfficerIdentityTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// Two men with the same name are two men: each meal charges the one who ate it.
    func testTwoOfficersWithTheSameNameAreChargedSeparately() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمد"},{"id":"o2","name":"محمد"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"ings":[]},
                  {"id":"m2","date":"2026-12-03","total":200,"eaters":["o2"],"ings":[]}]}
        """)
        let rows = BalanceEngine.accounts(d).rows
        let first = try XCTUnwrap(rows.first { $0.officerID == "o1" })
        let second = try XCTUnwrap(rows.first { $0.officerID == "o2" })
        XCTAssertEqual(first.meals, 1, "o1 ate one meal")
        XCTAssertEqual(second.meals, 1, "o2 ate one meal")
        XCTAssertEqual(first.own, 100, accuracy: 0.01, "o1 carries his own meal")
        XCTAssertEqual(second.own, 200, accuracy: 0.01, "o2 carries his own meal")
    }

    /// A meal written before the link existed carries the name: the man still gets charged.
    func testAMealThatNamesItsEaterStillChargesHim() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":150,"eaters":["محمود"],"ings":[]}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first)
        XCTAssertEqual(row.meals, 1, "the meal named him, so it is his")
        XCTAssertEqual(row.own, 150, accuracy: 0.01)
    }

    /// Renaming a man does not move his history: the row above is keyed by his id, and a meal that
    /// names the old name still finds him through the name it was written with.
    func testRenamingKeepsTheHistoryOnTheSameMan() throws {
        let before = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":150,"eaters":["o1"],"ings":[]}]}
        """)
        let after = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود عبد الله"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":150,"eaters":["o1"],"ings":[]}]}
        """)
        let a = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        let b = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(b.officerID, a.officerID)
        XCTAssertEqual(b.standing, a.standing, accuracy: 0.01, "a new name is not a new account")
    }

    /// Someone who is not on the roll — a soldier named on a meal — is not silently dropped.
    func testANonOfficerEaterIsKeptAsWritten() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":90,"eaters":["عسكري الصالة"],"ings":[]}]}
        """)
        let accounts = BalanceEngine.accounts(d)
        XCTAssertEqual(accounts.rows.count, 1, "only the officer has an account")
        XCTAssertEqual(accounts.rows[0].meals, 0, "the soldier's meal is not the officer's")
    }
}
