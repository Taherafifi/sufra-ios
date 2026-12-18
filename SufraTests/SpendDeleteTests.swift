import XCTest
@testable import Sufra

/// مصروف: taking a line back out. It goes to the bin so it can be brought back, and a line from a
/// closed period is not deleted from here — the web app refuses it the same way.
final class SpendDeleteTests: XCTestCase {

    private let doc: [String: Any] = [
        "per": 3,
        "sp": [["id": "s1", "who": "مورد اللحوم", "a": 300.0, "d": "2026-12-10", "p": 3],
               ["id": "s2", "who": "مورد الأرز", "a": 50.0, "d": "2026-12-11", "p": 3]]
    ]

    func testOnlyTheNamedLineIsTakenOut() throws {
        let after = try? XCTUnwrap(SpendEngine.removed(doc, id: "s1", label: "سداد مورد اللحوم 300", at: 1000))
        let rows = after?["sp"] as? [[String: Any]] ?? []
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?["id"] as? String, "s2", "the other line is untouched")
    }

    /// It is not gone for good: the row is kept in the bin with its label, so the trash screen can
    /// show it and put it back.
    func testTheLineIsKeptInTheBin() throws {
        let after = try? XCTUnwrap(SpendEngine.removed(doc, id: "s1", label: "سداد مورد اللحوم 300", at: 1000))
        let trash = after?["trash"] as? [[String: Any]] ?? []
        XCTAssertEqual(trash.count, 1)
        XCTAssertEqual(trash.first?["kind"] as? String, "spend")
        XCTAssertEqual(trash.first?["label"] as? String, "سداد مورد اللحوم 300")
        XCTAssertEqual(trash.first?["id"] as? String, "s1")
        XCTAssertEqual((trash.first?["row"] as? [String: Any])?["who"] as? String, "مورد اللحوم")
        XCTAssertEqual((trash.first?["at"] as? NSNumber)?.doubleValue, 1000)
    }

    /// A line that is not there changes nothing, rather than writing an empty list over the book.
    func testDeletingALineThatIsNotThereChangesNothing() throws {
        let after = try? XCTUnwrap(SpendEngine.removed(doc, id: "nope", label: "x", at: 1000))
        XCTAssertEqual((after?["sp"] as? [[String: Any]])?.count, 2)
        XCTAssertNil(after?["trash"])
    }

    /// A list with an entry that is not a row is not written over: the spend stays where it is and
    /// the write does not happen (item 77ب).
    func testAListWithAnEntryNobodyCanReadIsNotWrittenOver() {
        var broken = doc
        broken["sp"] = [["id": "s1", "who": "مورد", "a": 300.0], NSNull()] as [Any]
        XCTAssertNil(SpendEngine.removed(broken, id: "s1", label: "x", at: 1000))
    }

    /// A line from a closed period is that month's record.
    func testAClosedPeriodLineCannotBeDeletedHere() throws {
        let d = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":4,"sp":[{"id":"s1","who":"مورد","a":300,"d":"2026-12-10","p":3},
                       {"id":"s2","who":"مورد","a":50,"d":"2026-12-11","p":4}]}
        """.utf8))
        XCTAssertEqual(d.spends.count, 2)
        XCTAssertEqual(SpendEngine.deleteProblem(d.spends[0], currentPeriod: d.per),
                       "السطر ده من فترة مقفولة، ومينفعش يتمسح من هنا.")
        XCTAssertNil(SpendEngine.deleteProblem(d.spends[1], currentPeriod: d.per))
    }

    /// A name that is not a supplier is a payable too: a plumber or a worker takes money out of the
    /// drawer, and the books record it under his name without inventing a debt for him.
    func testAPaymentToSomeoneWhoIsNotASupplierIsRecorded() throws {
        XCTAssertNil(SpendEngine.payProblem(supplier: "سباك", amount: 120))
        var withPay = doc
        var rows = withPay["sp"] as? [[String: Any]] ?? []
        rows.append(SpendEngine.row(who: "سباك", amount: 120, date: "2026-12-12",
                                    period: 3, id: "s3", at: 1000))
        withPay["sp"] = rows
        let json = try JSONSerialization.data(withJSONObject: withPay)
        let decoded = try JSONDecoder().decode(BattalionData.self, from: json)

        // he has paid both of them in full and paid the plumber, so nothing is owed on any of the
        // three: a name with nothing owed on it is not offered as a supplier
        XCTAssertTrue(SpendEngine.supplierNames(decoded).isEmpty,
                      "names already paid owe nothing, so none is offered as a supplier")
        XCTAssertLessThan(BalanceEngine.debts(decoded)["سباك"] ?? 0, 0,
                          "the money is recorded out of the drawer, not as a debt the mess owes")
    }

    /// A payment is recorded against a supplier the books already carry, with money still owed on
    /// him — never against a typed name that owes nothing, which is what turned a spend into a
    /// «دفعت أكتر من المستحق» finding.
    func testOnlySuppliersWithMoneyOwedAreOffered() throws {
        let d = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"odebt":[{"who":"مورد اللحوم","a":600},{"who":"مورد مسدد","a":0}],
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":350,"paid":100,"who":"مورد الأرز","p":3}]}
        """.utf8))
        XCTAssertEqual(SpendEngine.supplierNames(d), ["مورد الأرز", "مورد اللحوم"])
        XCTAssertFalse(SpendEngine.supplierNames(d).contains("مورد مسدد"),
                       "a supplier with nothing owed is not offered")
    }

    /// And the form will not save without one of them, or without an amount.
    func testAPaymentNeedsASupplierAndAnAmount() {
        XCTAssertEqual(SpendEngine.payProblem(supplier: "", amount: 300), "اكتب اسم اللي اتدفع له")
        XCTAssertEqual(SpendEngine.payProblem(supplier: "مورد", amount: 0), "اكتب المبلغ")
        XCTAssertNil(SpendEngine.payProblem(supplier: "مورد", amount: 300))
    }
}
