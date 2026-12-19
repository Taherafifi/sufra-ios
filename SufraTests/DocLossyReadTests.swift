import XCTest
@testable import Sufra

/// The document keeps what it holds (items 77ب، 77ج، 113).
///
/// Two losses are pinned here. A row that is not an object made `as? [[String: Any]] ?? []` fail on
/// the whole array, so the next write put its one row where every row used to be. A row that does
/// not decode made `try? … ?? []` empty the whole array, so the account read zero over a document
/// that still held the money. Neither may happen again, and neither may happen quietly.
final class DocLossyReadTests: XCTestCase {

    private func data(_ json: String) -> Data { Data(json.utf8) }

    private func document(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: data(json))
    }

    /// A map of figures where one entry is text: a figure is read by the one reader, and an entry
    /// that is not a figure is counted as rejected instead of becoming a zero nobody wrote.
    func testAMapEntryThatIsNotAFigureIsCountedNotZeroed() throws {
        let json = #"{"a": 40, "b": "١٢", "c": "مفيش", "d": "1.234,5"}"#
        let map = try JSONDecoder().decode(LooseMap.self, from: data(json))
        XCTAssertEqual(map.values["a"], 40)
        XCTAssertEqual(map.values["b"], 12, "Arabic digits are the same figure")
        XCTAssertNil(map.values["c"], "text is not a figure, and it is not zero")
        XCTAssertNil(map.values["d"], "the European order is refused here too")
        XCTAssertEqual(map.rejected, 2, "both entries are counted, not swallowed")
    }

    // MARK: 264 — a figure written as text goes through the one reader

    /// The field the models read through `Loose.optionalDouble`.
    private struct Figure: Decodable {
        let n: Double?
        enum CodingKeys: String, CodingKey { case n }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            n = Loose.optionalDouble(c, .n)
        }
    }

    private func figure(_ json: String) throws -> Double? {
        try JSONDecoder().decode(Figure.self, from: data(json)).n
    }

    /// A figure the document wrote as text is read by the same reader a box uses: the Arabic digits
    /// fold, the thousands marks are checked, and `1.234,5` is refused instead of guessed.
    func testAFigureWrittenAsTextIsReadByTheOneReader() throws {
        XCTAssertEqual(try figure(#"{"n":"١٢٠"}"#), 120)
        XCTAssertEqual(try figure(#"{"n":"1,234.5"}"#), 1234.5)
        XCTAssertEqual(try figure(#"{"n":1200}"#), 1200, "a plain number is unchanged")
    }

    /// Text that is not a figure is absent, not zero: the document never said zero, and the old
    /// reader invented one (items 44، 264).
    func testTextThatIsNotAFigureIsAbsentAndNotZero() throws {
        XCTAssertNil(try figure(#"{"n":"مفيش"}"#))
        XCTAssertNil(try figure(#"{"n":"1.234,5"}"#), "the European order is refused here too")
        XCTAssertNil(try figure(#"{"n":""}"#))
        XCTAssertEqual(try figure(#"{"n":"0"}"#), 0, "a written zero is still a figure")
    }

    // MARK: 77ب — an array read row by row

    func testAReadableArrayGivesEveryRow() {
        let read = DocRows.read([["id": "a"], ["id": "b"]])
        XCTAssertEqual(read.rows.count, 2)
        XCTAssertEqual(read.rejected, 0)
    }

    func testOneEntryThatIsNotARowIsCountedAndTheRestKept() {
        let read = DocRows.read([["id": "a"], NSNull(), ["id": "b"]])
        XCTAssertEqual(read.rows.count, 2, "the two rows that are rows are still read")
        XCTAssertEqual(read.rejected, 1, "the entry that is not a row is counted, not swallowed")
    }

    /// The guard every writer now uses: an array it cannot read whole is an array it must not write.
    func testAWriterRefusesAnArrayItCannotReadWhole() {
        XCTAssertNil(DocRows.writable([["id": "a"], NSNull()]),
                     "writing over this array would drop a row nobody could read")
        XCTAssertEqual(DocRows.writable([["id": "a"], ["id": "b"]])?.count, 2)
        XCTAssertEqual(DocRows.writable(nil)?.count, 0, "a missing array is an empty one, not a refusal")
    }

    /// What the day close does now: a ledger with a `null` in it is refused whole, never read as
    /// the single row it could still parse.
    func testTheDayCloseRefusesALedgerWithANullRatherThanWritingOverIt() {
        let doc: [String: Any] = [
            "days": [["d": "2026-12-18", "cash": 900.0], NSNull()],
            "cl": [["id": "c1", "a": 40.0]]
        ]
        XCTAssertNil(DocRows.writable(doc, "days"))
        XCTAssertEqual(DocRows.read(doc, "days").rows.count, 1)
        XCTAssertEqual(DocRows.read(doc, "days").rejected, 1)
        XCTAssertEqual(DocRows.writable(doc, "cl")?.count, 1, "the clean array is untouched by the bad one")
    }

    // MARK: 77ج — a bad row costs its own row, never the array

    func testOneBadRowDoesNotEmptyTheArray() throws {
        let doc = try document("""
        {"buys":[{"id":"b1","item":"لحمة","total":100},"oops"]}
        """)
        XCTAssertEqual(doc.allBuys.count, 1, "the good purchase survives the bad row next to it")
        XCTAssertEqual(doc.allBuys.first?.total, 100)
        XCTAssertEqual(doc.rejectedRows, 1, "and the bad row is counted")
    }

    func testAMissingArrayIsStillEmptyAndCountsNothing() throws {
        let doc = try document("{}")
        XCTAssertEqual(doc.buys.count, 0)
        XCTAssertEqual(doc.rejectedRows, 0, "a document that simply has no array is not a warning")
    }

    func testATextAmountIsRead() throws {
        let doc = try document("""
        {"cash0":"1200","buys":[{"id":"b1","total":"٤٥٠٫٥","qty":"3","paid":"1,000"}]}
        """)
        XCTAssertEqual(doc.cash0, 1200, accuracy: 0.001)
        XCTAssertEqual(doc.allBuys.first?.total ?? 0, 450.5, accuracy: 0.001,
                       "an amount written in Arabic-Indic digits is the amount")
        XCTAssertEqual(doc.allBuys.first?.qty ?? 0, 3, accuracy: 0.001)
        XCTAssertEqual(doc.allBuys.first?.paid ?? 0, 1000, accuracy: 0.001)
    }

    func testAMapOfFiguresKeepsTheTextEntries() throws {
        let doc = try document("""
        {"used":{"محمود":40,"سيد":"12"}}
        """)
        XCTAssertEqual(doc.used["محمود"] ?? 0, 40, accuracy: 0.001)
        XCTAssertEqual(doc.used["سيد"] ?? 0, 12, accuracy: 0.001)
    }

    func testAFlagWrittenAsOneIsTrue() throws {
        let doc = try document("""
        {"gasCylinders":[{"id":"g1","closed":1,"waiting":"0"},{"id":"g2","closed":0,"waiting":true}]}
        """)
        XCTAssertEqual(doc.gasCylinders.count, 2)
        XCTAssertTrue(doc.gasCylinders[0].closed, "1 is how the document writes a flag that is on")
        XCTAssertFalse(doc.gasCylinders[0].waiting)
        XCTAssertFalse(doc.gasCylinders[1].closed)
        XCTAssertTrue(doc.gasCylinders[1].waiting)
    }

    func testAMealFlagWrittenAsANumberIsTrue() throws {
        let doc = try document("""
        {"meals":[{"id":"m1","sub":1,"total":"300"},{"id":"m2","sub":0}]}
        """)
        XCTAssertEqual(doc.meals.count, 2)
        XCTAssertTrue(doc.meals[0].sub)
        XCTAssertFalse(doc.meals[1].sub)
        XCTAssertEqual(doc.meals[0].total, 300, accuracy: 0.001)
    }

    /// Every row type the account reads, one row each: the document decodes whole, and nothing is
    /// counted as unreadable.
    func testEveryRowTypeDecodesAndCountsNothing() throws {
        let doc = try document("""
        {"ost":[{}],"buys":[{}],"waste":[{}],"meals":[{}],"pays":[{}],"settle":[{}],"sp":[{}],
         "cl":[{}],"officers":[{}],"deps":[{}],"offGone":[{}],"short":[{}],"days":[{}],
         "odebt":[{}],"odue":[{}],"ogas":[{}],"gasCylinders":[{}],"iss":[{}],"leaves":[{}],
         "hand":[{}],"log":[{}]}
        """)
        XCTAssertEqual(doc.opening.count, 1)
        XCTAssertEqual(doc.allBuys.count, 1)
        XCTAssertEqual(doc.waste.count, 1)
        XCTAssertEqual(doc.meals.count, 1)
        XCTAssertEqual(doc.pays.count, 1)
        XCTAssertEqual(doc.settles.count, 1)
        XCTAssertEqual(doc.spends.count, 1)
        XCTAssertEqual(doc.custodies.count, 1)
        XCTAssertEqual(doc.officers.count, 1)
        XCTAssertEqual(doc.deposits.count, 1)
        XCTAssertEqual(doc.gone.count, 1)
        XCTAssertEqual(doc.shortages.count, 1)
        XCTAssertEqual(doc.days.count, 1)
        XCTAssertEqual(doc.supplierDebts.count, 1)
        XCTAssertEqual(doc.officerDues.count, 1)
        XCTAssertEqual(doc.oldGas.count, 1)
        XCTAssertEqual(doc.gasCylinders.count, 1)
        XCTAssertEqual(doc.issues.count, 1)
        XCTAssertEqual(doc.leaves.count, 1)
        XCTAssertEqual(doc.handovers.count, 1)
        XCTAssertEqual(doc.log.count, 1)
        XCTAssertEqual(doc.rejectedRows, 0)
    }

    /// The same bytes read twice give the same figures: the reader keeps no state between reads.
    /// A map whose values are records, read entry by entry (item 77ج): one entry that is not a
    /// record costs its own entry, never the map.
    func testAMapOfRecordsKeepsTheEntriesThatRead() throws {
        let doc = try document("""
        {"mst":{"rice":{"item":"رز","q":5,"v":40},"oil":"oops"},
         "att":{"2026-12-18|lunch":{"e":["a","b"],"g":2}}}
        """)
        XCTAssertEqual(doc.miscStock.count, 1, "the entry that reads survives the one that does not")
        XCTAssertEqual(doc.miscStock["rice"]?.qty ?? -1, 5, accuracy: 0.001)
        XCTAssertEqual(doc.attendance.count, 1)
        XCTAssertEqual(doc.attendance["2026-12-18|lunch"]?.guests ?? -1, 2, accuracy: 0.001)
        XCTAssertEqual(doc.rejectedRows, 1, "the entry that is not a record is counted")
    }

    func testTheSameDocumentReadsTheSameTwice() throws {
        let json = """
        {"cash0":"1200","buys":[{"id":"b1","total":"٤٥٠٫٥"},{"id":"b2","total":10}],
         "meals":[{"id":"m1","sub":1,"total":"300"},"bad"],
         "used":{"محمود":"40"},"days":[{"d":"2026-12-18","cash":900}]}
        """
        let first = try document(json)
        let second = try document(json)
        XCTAssertEqual(first.cash0, second.cash0)
        XCTAssertEqual(first.allBuys.map(\.total), second.allBuys.map(\.total))
        XCTAssertEqual(first.meals.map(\.total), second.meals.map(\.total))
        XCTAssertEqual(first.used, second.used)
        XCTAssertEqual(first.days.count, second.days.count)
        XCTAssertEqual(first.rejectedRows, second.rejectedRows)
        XCTAssertEqual(first.rejectedRows, 1, "the one bad meal row is the only thing lost")
    }
}
