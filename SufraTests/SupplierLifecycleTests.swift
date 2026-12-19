import XCTest
@testable import Sufra

/// بند ٦٣: المورد — قرار طاهر: الاسم يتغيّر عادي، والمسح الكامل لو مالوش حركات، واللي له مشتريات
/// قديمة بيتأرشف: بيختفي من قايمة الاختيار وتاريخه يفضل باسمه.
final class SupplierLifecycleTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    /// مورد عليه ٤٠٠ من مشتريات، ودفع له ١٠٠، وعليه دين افتتاحي ٥٠.
    private let withHistory = """
    {"per":3,"cash0":1000,
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":400,"paid":0,
              "who":"مورد الأرز","p":3,"d":"2026-12-02"}],
     "sp":[{"id":"s1","who":"مورد الأرز","a":100,"d":"2026-12-03","p":3},
           {"id":"s2","who":"مورد الأرز","a":999,"d":"2026-12-04","p":3,"k":"settle","why":"تصفية"}],
     "odebt":[{"who":"مورد الأرز","a":50,"d":"2026-12-01"}]}
    """

    /// مورد اتكتب بالغلط: صف واحد بلا فلوس ولا حركات.
    private let empty = """
    {"per":3,"cash0":1000,"odebt":[{"who":"مورد غلط","a":0}]}
    """

    // MARK: rename

    func testRenamingRewritesEveryRowAndTheDebtIsTheSame() throws {
        let before = try doc(try raw(withHistory))
        let owedBefore = BalanceEngine.debts(before)["مورد الأرز"] ?? 0
        XCTAssertEqual(owedBefore, 350, accuracy: 0.001, "400 + 50 − 100")

        let after = try doc(try XCTUnwrap(SupplierEngine.renamed(try raw(withHistory),
                                                                 from: "مورد الأرز", to: "مورد الرز")))
        XCTAssertEqual(BalanceEngine.debts(after)["مورد الرز"] ?? 0, 350, accuracy: 0.001,
                       "the same money under the right name")
        XCTAssertNil(BalanceEngine.debts(after)["مورد الأرز"], "and nothing left under the old one")
        XCTAssertEqual(after.buys.count, 1, "the purchase is still there")
        XCTAssertEqual(after.supplierDebts.count, 1)
    }

    /// سطر التصفية باسم ضابط، مش باسم مورد: لو الضابط اسمه زي اسم المورد، التغيير ما بيلمسوش.
    func testRenamingDoesNotTouchASettlesOwnLine() throws {
        let after = try doc(try XCTUnwrap(SupplierEngine.renamed(try raw(withHistory),
                                                                 from: "مورد الأرز", to: "مورد الرز")))
        let settleLine = try XCTUnwrap(after.spends.first { $0.k == "settle" })
        XCTAssertEqual(settleLine.who, "مورد الأرز", "an officer's settle keeps his own name")
        let ordinary = try XCTUnwrap(after.spends.first { $0.k != "settle" })
        XCTAssertEqual(ordinary.who, "مورد الرز")
    }

    func testRenamingOntoAnotherSupplierIsRefused() throws {
        let json = """
        {"per":3,"odebt":[{"who":"مورد أ","a":100},{"who":"مورد ب","a":200}]}
        """
        XCTAssertNotNil(SupplierEngine.renameProblem(try raw(json), from: "مورد أ", to: "مورد ب"),
                        "two debts becoming one would add two suppliers' money together silently")
        XCTAssertNotNil(SupplierEngine.renameProblem(try raw(json), from: "مورد أ", to: "  "))
        XCTAssertNil(SupplierEngine.renameProblem(try raw(json), from: "مورد أ", to: "مورد ج"))
    }

    // MARK: delete

    func testASupplierWithNoMovementsIsDeleted() throws {
        let after = try XCTUnwrap(SupplierEngine.deleted(try raw(empty), name: "مورد غلط"))
        XCTAssertTrue(((after["odebt"] as? [[String: Any]]) ?? []).isEmpty, "the row goes")
        let d = try doc(after)
        XCTAssertNil(BalanceEngine.debts(d)["مورد غلط"], "and the name is gone from the books")
        XCTAssertFalse(SupplierEngine.isSupplier(after, "مورد غلط"))
    }

    func testASupplierWithMovementsIsNotDeletedAndIsPointedAtTheArchive() throws {
        let problem = SupplierEngine.deleteProblem(try raw(withHistory), name: "مورد الأرز")
        XCTAssertNotNil(problem, "his purchases would be left with no name")
        XCTAssertTrue(problem?.contains("أرشفه") ?? false, "and the refusal says what to do instead")
        XCTAssertNil(SupplierEngine.deleted(try raw(withHistory), name: "مورد الأرز"))
    }

    // MARK: archive

    func testArchivingHidesHimFromThePickerAndKeepsHisMoneyAndHisHistory() throws {
        let rawDoc = try raw(withHistory)
        let archived = try XCTUnwrap(SupplierEngine.archivedDoc(rawDoc, name: "مورد الأرز"))
        let d = try doc(archived)

        XCTAssertEqual(BalanceEngine.debts(d)["مورد الأرز"] ?? 0, 350, accuracy: 0.001,
                       "the money is still owed after he is archived")
        XCTAssertEqual(d.buys.count, 1, "and his purchases still carry his name")
        XCTAssertTrue(SupplierEngine.isArchived(archived, "مورد الأرز"))

        let picker = SpendEngine.supplierNames(d, archived: SupplierEngine.archived(archived))
        XCTAssertFalse(picker.contains("مورد الأرز"), "he is not offered to pay again")
        let openPicker = SpendEngine.supplierNames(d, archived: [])
        XCTAssertTrue(openPicker.contains("مورد الأرز"),
                      "and it is the archive that hid him, not an empty debt")
    }

    func testASupplierWithNothingInTheBooksIsNotArchivedHeIsDeleted() throws {
        let problem = SupplierEngine.archiveProblem(try raw(empty), name: "مورد غلط")
        XCTAssertNotNil(problem)
        XCTAssertTrue(problem?.contains("امسحه") ?? false)
        XCTAssertNil(SupplierEngine.archivedDoc(try raw(empty), name: "مورد غلط"))
    }

    func testUnarchivingBringsHimBack() throws {
        let archived = try XCTUnwrap(SupplierEngine.archivedDoc(try raw(withHistory), name: "مورد الأرز"))
        let back = try XCTUnwrap(SupplierEngine.restoredDoc(archived, name: "مورد الأرز"))
        XCTAssertFalse(SupplierEngine.isArchived(back, "مورد الأرز"))
        let d = try doc(back)
        XCTAssertTrue(SpendEngine.supplierNames(d, archived: SupplierEngine.archived(back))
            .contains("مورد الأرز"))
    }
}
