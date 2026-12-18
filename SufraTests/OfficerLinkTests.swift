import XCTest
@testable import Sufra

/// A custody or a shortage row keeps its man when he changes his name (item 13, the `oid` link).
///
/// New rows write the officer's id next to his name; old rows carry only the name. The readers take
/// either, and a name that belongs to more than one officer is never guessed onto one of them.
final class OfficerLinkTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testACustodyWithTheLinkStaysOnItsOfficerAfterARename() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"سيد أحمد"}],
         "cl":[{"id":"c1","oid":"o1","k":"adv","who":"سيد","a":120,"d":"2026-12-02","p":3}]}
        """)
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "o1"), 120, accuracy: 0.01,
                       "the row names his id, so a new name does not move his money")
    }

    func testAnOldCustodyWithOnlyTheNameStillCounts() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"سيد"}],
         "cl":[{"id":"c1","k":"adv","who":"سيد","a":120,"d":"2026-12-02","p":3}]}
        """)
        XCTAssertEqual(BalanceEngine.custodyBalance(d, "سيد"), 120, accuracy: 0.01)
    }

    func testAShortageWithTheLinkStaysOnItsOfficer() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"كريم"}],
         "short":[{"from":"كريم","oid":"o1","total":100,"pays":[],"got":[]}]}
        """)
        XCTAssertEqual(PeopleEngine.goods(d, "o1"), 100, accuracy: 0.01)
    }

    /// The link a new row writes is the officer's id only when the name is his alone.
    func testTheLinkIsOnlyWrittenForAnUnambiguousName() throws {
        let one = try doc("""
        {"per":3,"cash0":0,"officers":[{"id":"o1","name":"سيد"}]}
        """)
        XCTAssertEqual(BalanceEngine.officerID(for: "سيد", in: one), "o1")

        let two = try doc("""
        {"per":3,"cash0":0,"officers":[{"id":"o1","name":"سيد"},{"id":"o2","name":"سيد"}]}
        """)
        XCTAssertEqual(BalanceEngine.officerID(for: "سيد", in: two), "",
                       "a shared name writes no link rather than a guess")

        XCTAssertEqual(BalanceEngine.officerID(for: "حد مش في القايمة", in: one), "")
    }
}
