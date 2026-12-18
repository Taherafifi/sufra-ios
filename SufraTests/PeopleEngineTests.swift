import XCTest
@testable import Sufra

/// حساب الأشخاص is keyed by who the man is, not by the name written next to him (item 13).
///
/// Two officers can carry one name. Before this, the screen kept one row per name and hung the first
/// officer's account on it, so the second man's money was invisible. Now each man is his own row, and
/// a name two officers share is refused by name rather than guessed.
final class PeopleEngineTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testTwoOfficersWithTheSameNameAreTwoRows() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"أحمد محمد"},{"id":"o2","name":"أحمد محمد"}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"ings":[]},
                  {"id":"m2","date":"2026-12-03","total":300,"eaters":["o2"],"ings":[]}]}
        """)
        let rows = PeopleEngine.rows(d)
        let o1 = try XCTUnwrap(rows.first { $0.id == "o1" })
        let o2 = try XCTUnwrap(rows.first { $0.id == "o2" })
        XCTAssertEqual(o1.account, 100, accuracy: 0.01)
        XCTAssertEqual(o2.account, 300, accuracy: 0.01, "the second man's account is his own")
        XCTAssertEqual(rows.filter { $0.name == "أحمد محمد" }.count, 3,
                       "two men plus one refusal row for the shared name")
        let refusal = try XCTUnwrap(rows.first { $0.id == "ambiguous:أحمد محمد" })
        XCTAssertFalse(refusal.refusal.isEmpty, "a shared name says so instead of guessing")
        XCTAssertEqual(refusal.account, 0, "no account is hung on a shared name")
    }

    func testEachManCarriesHisOwnCustody() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"سيد"},{"id":"o2","name":"كريم"}],
         "cl":[{"id":"c1","k":"adv","who":"سيد","a":120,"d":"2026-12-02","p":3},
               {"id":"c2","k":"adv","who":"كريم","a":80,"d":"2026-12-03","p":3}]}
        """)
        let rows = PeopleEngine.rows(d)
        XCTAssertEqual(rows.first { $0.id == "o1" }?.custody ?? 0, 120, accuracy: 0.01)
        XCTAssertEqual(rows.first { $0.id == "o2" }?.custody ?? 0, 80, accuracy: 0.01)
    }

    /// Someone the document names who is not on the roll keeps his own row: a soldier's meal is not
    /// turned into an officer's account.
    func testANonOfficerKeepsHisOwnRow() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"سيد"}],
         "cl":[{"id":"c1","k":"adv","who":"عسكري الصالة","a":50,"d":"2026-12-02","p":3}]}
        """)
        let rows = PeopleEngine.rows(d)
        let soldier = try XCTUnwrap(rows.first { $0.id == "name:عسكري الصالة" })
        XCTAssertEqual(soldier.custody, 50, accuracy: 0.01)
        XCTAssertEqual(soldier.account, 0, "he is not on the roll, so he has no officer account")
    }
}
