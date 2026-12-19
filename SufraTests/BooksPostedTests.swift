import XCTest
@testable import Sufra

/// بند ١٢٤ — الشريحة الأولى: الدفتر بيتولّد من المستند، والدرج في الدفتر هو الدرج اللي التطبيق كله
/// بيقراه.
///
/// الدفاتر كانت دفتر يدوي: المشتريات والوجبات والهالك والغاز ماكانوش بيوصلوا ليه، فالفرق كان مجموع
/// اللي المستند عمله بره الدفتر.
final class BooksPostedTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// كاش افتتاحي ٥٠٠٠، شراء ٤٠٠ (دفع ٣٠٠)، عهدة ٢٠٠ لمحمود، رجوع ٥٠، دفعة ١٠٠، مصروف ٧٠،
    /// وأساسي ٧٥٠ في الدرج.
    private let busy = """
    {"per":3,"cash0":5000,
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":400,"paid":300,
              "who":"مورد","p":3,"d":"2026-12-02"}],
     "cl":[{"id":"c1","k":"adv","who":"محمود","a":200,"d":"2026-12-03","p":3},
           {"id":"c2","k":"ret","who":"محمود","a":50,"d":"2026-12-04","p":3}],
     "pays":[{"id":"p1","o":"o1","n":"سيد","a":100,"d":"2026-12-05","r":"الخزنة"}],
     "sp":[{"id":"s1","who":"مورد","a":70,"d":"2026-12-06","p":3}],
     "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}]}
    """

    /// الدرج في الدفتر = الدرج في التطبيق، بالقروش.
    func testTheJournalsDrawerIsTheAppsDrawer() throws {
        let d = try doc(busy)
        XCTAssertEqual(BooksEngine.postedCash(d), FinanceEngine.cash(d), accuracy: 0.011,
                       "the journal's cash must be the same drawer, or it is a second opinion")
        XCTAssertEqual(FinanceEngine.cash(d), 5330, accuracy: 0.011,
                       "5,000 − 300 paid + 750 fee − 200 out + 50 back + 100 in − 70 spent")
    }

    /// وكل قيد في الدفتر متوازن: اللي عليه = اللي له.
    func testEveryPostedEntryBalances() throws {
        let d = try doc(busy)
        let entries = BooksEngine.posted(d)
        XCTAssertFalse(entries.isEmpty)
        XCTAssertTrue(BooksEngine.unbalanced(entries).isEmpty,
                      BooksEngine.unbalanced(entries).map { $0.t }.joined(separator: " · "))
    }

    /// مستند فاضي مابيعملش قيود: صفر مش قيد.
    func testAnEmptyDocumentPostsNothing() throws {
        let d = try doc("""
        {"per":3,"cash0":0}
        """)
        XCTAssertTrue(BooksEngine.posted(d).isEmpty)
        XCTAssertEqual(BooksEngine.postedCash(d), 0, accuracy: 0.001)
    }
}

/// الشريحة ٢: رصيد البضاعة في الدفتر = قيمة المخزون اللي التطبيق بيقراها.
final class BooksStockSliceTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testTheJournalsShelfIsTheAppsShelf() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "buys":[{"id":"b1","item":"سكر","unit":"كيلو","qty":5,"total":100,"paid":100,
                  "who":"مورد","p":3,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-03","t":"l","name":"غدا","total":96,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","use":3,"q":3,"p":96}]}],
         "officers":[{"id":"o1","name":"محمود"}]}
        """)
        let shelf = StockEngine.storeLines(d).totalValue
        var posted = 0.0
        for e in BooksEngine.posted(d) {
            for line in e.dr where line.account == BooksEngine.stock { posted += line.amount }
            for line in e.cr where line.account == BooksEngine.stock { posted -= line.amount }
        }
        XCTAssertEqual(posted, shelf, accuracy: 0.02,
                       "the journal's بضاعة must be the shelf the rest of the app reads")
        XCTAssertTrue(BooksEngine.unbalanced(BooksEngine.posted(d)).isEmpty)
    }
}

/// الشريحة ٣: النثريات والغاز — كل واحد في حسابه، مش على رف المخزون.
final class BooksMiscGasSliceTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func balance(_ d: BattalionData, _ account: String) -> Double {
        var total = 0.0
        for e in BooksEngine.posted(d) {
            for line in e.dr where line.account == account { total += line.amount }
            for line in e.cr where line.account == account { total -= line.amount }
        }
        return total
    }

    /// نثريات اتشرت بـ١٠٠ واتستهلك منها ٦٠: حساب النثريات = ٤٠، والمخزون ما اتلمسش.
    func testIncidentalsGoToTheirOwnAccount() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "buys":[{"id":"b1","item":"صابون","unit":"قطعة","qty":10,"total":100,"paid":100,
                  "k":"m","cu":"محمود","p":3,"d":"2026-12-02"}],
         "mrem":{"b|صابون":4}}
        """)
        XCTAssertEqual(balance(d, BooksEngine.misc), 40, accuracy: 0.02,
                       "100 bought less 60 used = 40 still there")
        XCTAssertEqual(balance(d, BooksEngine.stock), 0, accuracy: 0.02,
                       "an incidental is not on the shelf")
        XCTAssertTrue(BooksEngine.unbalanced(BooksEngine.posted(d)).isEmpty)
    }

    /// أنبوبة بـ٤٠٠ اتوزّعت كلها: حساب الغاز = ٠، والمستهلك ٤٠٠ على الضباط.
    func testGasHasItsOwnAccountAndEmptiesWhenDistributed() throws {
        let d = try doc("""
        {"per":3,"cash0":1000,
         "buys":[{"id":"b1","item":"أنبوبة","unit":"قطعة","qty":1,"total":400,"paid":400,
                  "k":"gas","who":"مورد الغاز","p":3,"d":"2026-12-02"}],
         "gasCylinders":[{"id":"g1","costCents":40000,"remainingCents":0,"closed":true,
                          "waiting":false,"source":"b"}]}
        """)
        XCTAssertEqual(balance(d, BooksEngine.gas), 0, accuracy: 0.02,
                       "the cylinder holds nothing, so its account holds nothing")
        XCTAssertEqual(balance(d, BooksEngine.stock), 0, accuracy: 0.02)
        XCTAssertTrue(BooksEngine.unbalanced(BooksEngine.posted(d)).isEmpty)
    }
}
