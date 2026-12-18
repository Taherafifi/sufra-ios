import XCTest
@testable import Sufra

/// الضباط: what the Mays asks, what he paid, and what that means for his account.
final class RosterEngineTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let fixture = """
    {"per":3,"fee":100,"cash0":0,
     "officers":[{"id":"o1","name":"محمود","dep":40,"req":100,"ph":"01000000001"},
                 {"id":"o2","name":"سيد","dep":150,"req":100},
                 {"id":"o3","name":"كريم"}],
         "deps":[{"o":"o1","a":40,"cash":true,"folded":false,"d":"2026-12-02"},
                  {"o":"o2","a":150,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}],
     "leaves":[{"o":"o1","from":"2026-12-14","to":"2026-12-16","note":"إجازة سنوية"}]}
    """

    func testRequiredFallsBackToTheBattalionDefault() throws {
        let d = try doc(fixture)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        XCTAssertEqual(rows[0].required, 100, accuracy: 0.001)
        XCTAssertEqual(rows[2].required, 100, accuracy: 0.001, "no figure of his own, so the default applies")
    }

    func testShortfallIsWhatIsMissingFromTheMais() throws {
        let d = try doc(fixture)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        XCTAssertEqual(rows[0].shortfall, 60, accuracy: 0.001)
        XCTAssertEqual(rows[0].overpaid, 0, accuracy: 0.001)
        XCTAssertEqual(rows[1].shortfall, 0, accuracy: 0.001)
        XCTAssertEqual(rows[1].overpaid, 50, accuracy: 0.001, "paid more than asked")
        XCTAssertEqual(rows[2].shortfall, 100, accuracy: 0.001, "paid nothing")
        XCTAssertEqual(RosterEngine.totalShortfall(d), 160, accuracy: 0.001)
        XCTAssertEqual(RosterEngine.totalOverpaid(d), 50, accuracy: 0.001)
    }

    /// أساسي الميس is a prepayment, not a debt: what he paid is a credit against what he consumed,
    /// so what is left is his balance minus the fee he paid — the same figure the settle sheet acts on.
    func testOwedIsTheBalanceMinusTheFeeHePaid() throws {
        let d = try doc(fixture)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        let mahmoud = rows[0]
        XCTAssertEqual(mahmoud.owed, mahmoud.balance - 40, accuracy: 0.001)
        XCTAssertEqual(mahmoud.shortfall, 60, accuracy: 0.001,
                       "the shortfall is information about his أساسي, not a charge on top")

        let settle = SettleEngine.line(officerID: mahmoud.id, name: mahmoud.name,
                                       balance: mahmoud.balance, feePaid: 40, feeRequired: 100,
                                       periodStart: "", today: "")
        XCTAssertEqual(settle.net, mahmoud.owed, accuracy: 0.001,
                       "الضباط and the settle sheet cannot disagree about what he owes")
    }

    /// Under half a pound is settled: he paid his 100 and ate exactly 100, so nothing is left.
    func testUnderHalfAPoundIsSettled() throws {
        let d = try doc("""
        {"per":3,"fee":100,"officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"]}]}
        """)
        let row = try XCTUnwrap(RosterEngine.rows(d, today: "").first)
        XCTAssertEqual(row.balance, 100, accuracy: 0.001)
        XCTAssertEqual(row.owed, 0, accuracy: 0.001)
        XCTAssertEqual(row.status, .settled)
        XCTAssertEqual(row.statusText, "مسدّد ✓")
    }

    /// And the man who paid his أساسي and ate nothing is owed it back: the fee is a prepayment.
    func testAFullFeeWithNothingEatenIsOwedBack() throws {
        let d = try doc("""
        {"per":3,"fee":100,"officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """)
        let row = try XCTUnwrap(RosterEngine.rows(d, today: "").first)
        XCTAssertEqual(row.owed, -100, accuracy: 0.001)
        XCTAssertEqual(row.status, .credit(100))
    }

    func testEatingWithoutPayingIsMarked() throws {
        let d = try doc(fixture)
        let rows = RosterEngine.rows(d, today: "2026-12-20")
        XCTAssertTrue(rows[0].eatsNotPaid, "he ate and still owes 60 of his mais")
        XCTAssertFalse(rows[2].eatsNotPaid, "he owes too, but he did not eat")
    }

    func testLeaveCoversItsOwnDaysOnly() throws {
        let d = try doc(fixture)
        XCTAssertNotNil(RosterEngine.onLeave(d, officerID: "o1", date: "2026-12-15"))
        XCTAssertNil(RosterEngine.onLeave(d, officerID: "o1", date: "2026-12-17"))
        XCTAssertNil(RosterEngine.onLeave(d, officerID: "o2", date: "2026-12-15"))
        let rows = RosterEngine.rows(d, today: "2026-12-15")
        XCTAssertTrue(rows[0].onLeaveToday)
        XCTAssertEqual(rows[0].leaveNote, "إجازة سنوية")
        // he stays on the list: an officer away is marked, never hidden
        XCTAssertEqual(rows.count, 3)
    }

    func testBulkTextTurnsIntoOfficers() throws {
        let parsed = RosterEngine.parseBulk("""
        محمود علي, 01000000001

        سيد حسن
          كريم فتحي , 01100000003
        """)
        XCTAssertEqual(parsed.count, 3)
        XCTAssertEqual(parsed[0].name, "محمود علي")
        XCTAssertEqual(parsed[0].phone, "01000000001")
        XCTAssertEqual(parsed[1].name, "سيد حسن")
        XCTAssertEqual(parsed[1].phone, "")
        XCTAssertEqual(parsed[2].name, "كريم فتحي")
        XCTAssertEqual(parsed[2].phone, "01100000003")
    }

    /// The comma he actually types: `،` is the Arabic one, and it has to cut the phone off the
    /// name the same way the ASCII comma does (item 111).
    func testTheArabicCommaSeparatesThePhoneToo() {
        let parsed = RosterEngine.parseBulk("أحمد علي، ٠١٠٠٠٠٠٠٠٠١\nسيد حسن، 01100000002")
        XCTAssertEqual(parsed.count, 2)
        XCTAssertEqual(parsed[0].name, "أحمد علي")
        XCTAssertEqual(parsed[0].phone, "01000000001", "Arabic-Indic digits are the same number")
        XCTAssertEqual(parsed[1].name, "سيد حسن")
        XCTAssertEqual(parsed[1].phone, "01100000002")
    }

    func testAColumnPastedOutOfASheetSplitsOnTheTab() {
        let parsed = RosterEngine.parseBulk("كريم فتحي\t01000000003")
        XCTAssertEqual(parsed.count, 1)
        XCTAssertEqual(parsed[0].name, "كريم فتحي")
        XCTAssertEqual(parsed[0].phone, "01000000003")
    }

    func testTheAsciiCommaStillWorksAndASpacedNumberIsCleaned() {
        let parsed = RosterEngine.parseBulk("محمد سيد, 010 0000-0004")
        XCTAssertEqual(parsed.count, 1)
        XCTAssertEqual(parsed[0].name, "محمد سيد")
        XCTAssertEqual(parsed[0].phone, "01000000004", "spaces and dashes from a copied number are dropped")
    }

    func testALineWithNoNameAddsNobody() {
        XCTAssertTrue(RosterEngine.parseBulk("، 01000000005").isEmpty)
    }

    func testAnEmptyBoxAddsNobody() throws {
        XCTAssertTrue(RosterEngine.parseBulk("").isEmpty)
        XCTAssertTrue(RosterEngine.parseBulk("\n\n   \n").isEmpty)
    }
}
