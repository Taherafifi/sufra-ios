import XCTest
import UIKit
@testable import Sufra

/// الكشف على الورق: the tables have to add up, a row has to stay whole, and a page has to know
/// whether it is a continuation.
final class StatementPaperTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let fixture = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","ph":"01001234567"},{"id":"o2","name":"سيد","ph":"0100"}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":450,"paid":450,"who":"مورد","p":3,"d":"2026-12-03"}],
     "mst":{"b|صابون":{"src":"b","item":"صابون","unit":"علبة","q":4,"v":80}},
     "mrem":{"b|صابون":0},
     "pays":[{"o":"o1","a":200,"d":"2026-12-12","at":1765500000000}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,"at":1765800000000,
               "eaters":["o1","o2"],"g":{"n":2,"mode":"o","host":"o1"},
               "ings":[{"n":"أرز","s":"b","q":4,"p":45}]},
              {"id":"m2","date":"2026-12-06","t":"b","name":"فطار","total":120,
               "eaters":["o1","o2"],"ings":[{"n":"أرز","s":"b","q":2,"p":60}]}]}
    """

    private func paper(_ d: BattalionData) throws -> (row: AccountRow, blocks: [StatementPaper.Block]) {
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "طاهر", issued: "17/12/2026 08:17 ص"))
        return (row, blocks)
    }

    private func tables(_ blocks: [StatementPaper.Block]) -> [StatementPaper.Table] {
        blocks.compactMap { block in
            if case .table(let table) = block { return table }
            return nil
        }
    }

    private func lastCell(_ row: StatementPaper.Row) -> String {
        row.cells.last?.runs.first?.text ?? ""
    }

    /// The column at the foot of the meal table is the sum of the rows above it, and it is also
    /// what «أكله» says. A table whose column disagrees with the figure it prints is worse than no
    /// table at all.
    func testTheMealColumnAddsUpToWhatHeAte() throws {
        let (row, blocks) = try paper(doc(fixture))
        let meals = try XCTUnwrap(tables(blocks).first)
        let parts = meals.rows.dropLast()
        let printed = parts.reduce(0.0) { total, line in
            total + (Double(lastCell(line)) ?? 0)
        }
        XCTAssertEqual(printed, row.own, accuracy: 0.01, "the نصيبه column reaches أكله")
        XCTAssertEqual(lastCell(try XCTUnwrap(meals.rows.last)), NumberText.plain(row.own))
    }

    /// The account table's last row is the same figure the officer's screen shows, and it says
    /// which way the money goes.
    func testTheAccountTableEndsOnTheStandingFigure() throws {
        let (row, blocks) = try prepared(fixture)
        // the account table is the only one with no header row
        let account = try XCTUnwrap(tables(blocks).first { $0.header == nil })
        let last = try XCTUnwrap(account.rows.last)
        XCTAssertEqual(last.cells.first?.runs.first?.text, "المتبقي")
        XCTAssertTrue(last.total)
        let text = lastCell(last)
        let expected = row.standing > 0.005 ? "عليه " + NumberText.plain(row.standing)
            : row.standing < -0.005 ? "له " + NumberText.plain(-row.standing) : "خالص"
        XCTAssertEqual(text, expected)
    }

    private func prepared(_ json: String) throws -> (row: AccountRow, blocks: [StatementPaper.Block]) {
        try paper(doc(json))
    }

    private func isRow(_ piece: StatementPaper.Piece) -> Bool {
        if case .row = piece { return true }
        return false
    }

    private func isHeader(_ piece: StatementPaper.Piece) -> Bool {
        if case .header = piece { return true }
        return false
    }

    private func manyMeals(_ count: Int) throws -> BattalionData {
        let meals = (1...count).map { index in
            """
            {"id":"x\(index)","date":"2026-12-\(String(format: "%02d", 1 + index % 16))","t":"l",
             "name":"وجبة \(index)","total":\(100 + index),"eaters":["o1","o2"],
             "ings":[{"n":"أرز","s":"b","q":1,"p":\(100 + index)}]}
            """
        }
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"},{"id":"o2","name":"سيد","ph":"0100"}],
         "meals":[\(meals.joined(separator: ","))]}
        """
        return try doc(json)
    }

    /// A row is never cut in half: every row the sheet builds is drawn whole on exactly one page,
    /// and no page carries more than the sheet's height.
    func testARowIsNeverSplitAcrossPages() throws {
        let (_, blocks) = try paper(manyMeals(40))
        let pages = StatementPaper.paginate(blocks)
        XCTAssertGreaterThan(pages.count, 1, "forty meals do not fit one page")
        let rowsOnSheet = tables(blocks).reduce(0) { $0 + $1.rows.count }
        XCTAssertEqual(pages.flatMap { $0 }.filter(isRow).count, rowsOnSheet)
        for page in pages {
            let used = page.reduce(0) { $0 + $1.height }
            XCTAssertLessThanOrEqual(used, StatementPaper.contentBottom - StatementPaper.margin + 0.5)
        }
    }

    /// A table that runs onto another page repeats its column headers there.
    func testAContinuationPageRepeatsItsColumnHeaders() throws {
        let (_, blocks) = try paper(manyMeals(40))
        let pages = StatementPaper.paginate(blocks)
        XCTAssertGreaterThan(pages.count, 1)
        for page in pages.dropFirst() {
            XCTAssertTrue(page.first.map(isHeader) ?? false,
                          "a continuation page opened with no column headers")
        }
    }

    func testThePdfIsARealPdf() throws {
        let (row, blocks) = try paper(doc(fixture))
        let data = StatementDocument.pdf(doc: try doc(fixture), row: row,
                                         name: row.name,
                                         meta: .init(issuer: "طاهر", issued: "17/12/2026 08:17 ص"))
        XCTAssertGreaterThan(data.count, 600)
        XCTAssertEqual(String(data: data.prefix(5), encoding: .ascii), "%PDF-")
        XCTAssertFalse(blocks.isEmpty)
    }

    /// The date and the time of day print the way the web prints them.
    func testTheStampAndTheClockReadLikeTheWeb() {
        XCTAssertEqual(StatementDocument.day("2026-12-03"), "03/12/2026")
        XCTAssertEqual(StatementDocument.clock(nil), "", "no clock means no line, not a note about it")
        XCTAssertFalse(StatementDocument.clock(1765800000000).isEmpty)
    }

    /// رقم آخر خلية في الصف. «المتبقي» مش رقم مجرّد: `StatementDocument.standingCell` بيطبعه
    /// «عليه 300» أو «له 70» أو «خالص»، فالكلمة بتتشال قبل القراءة. وأي حاجة تانية مابتتقراش
    /// بترجع `nan` مش صفر — الصفر ده اللي خلّى ٣٠٠ تطبع ٠ وتست كامل يفشل (ران #581).
    private func printed(_ row: StatementPaper.Row) -> Double {
        var text = lastCell(row).replacingOccurrences(of: ",", with: "")
        for prefix in ["عليه ", "له "] where text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
        }
        if text == "خالص" { return 0 }
        return Double(text) ?? .nan
    }

    /// اللي رجع له وقت ما تصفيته اتدفعت: سطر مستقل على الورق بنفس اسم الشاشة، ورقمه هو اللي
    /// المحرّك بيحسبه — الضابط بيوازن صفوف الورق مع «المتبقي»، فسطر ناقص معناه فرق مش مفهوم.
    func testThePaperShowsWhatHeTookBackWhenTheSettleWasPaid() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "settle":[{"id":"s1","o":"o1","n":"محمود","net":-300,"d":"2026-12-20","paid":true}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.takenBack, 300, accuracy: 0.001, "المحرّك بيحسب ٣٠٠")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let account = try XCTUnwrap(tables(blocks).first { $0.header == nil })
        let labels = account.rows.compactMap { $0.cells.first?.runs.first?.text }
        let line = try XCTUnwrap(account.rows.first { $0.cells.first?.runs.first?.text == "اللي أخده وقت التصفية" },
                                 "السطر موجود باسمه: \(labels)")
        XCTAssertEqual(printed(line), 300, accuracy: 0.01, "ونفس رقم المحرّك")
    }

    /// وبيغيب لما يكون صفر — مفيش صف بصفر على كشف بيتسلّم.
    func testTheTakenBackRowIsAbsentWhenItIsZero() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.takenBack, 0, accuracy: 0.001, "مفيش تصفية مدفوعة")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let account = try XCTUnwrap(tables(blocks).first { $0.header == nil })
        XCTAssertNil(account.rows.first { $0.cells.first?.runs.first?.text == "اللي أخده وقت التصفية" },
                     "مفيش سطر بصفر")
    }

    /// الحساب **المفتوح**: صفوف الجدول بتوصل لآخر صف، والرصيد مش صفر.
    ///
    /// `standing = total − paid − feePaid` (من `BalanceEngine.accounts`)، ومفيش سطر «اللي أخده
    /// وقت التصفية» لأنه مالوش وجود في حساب مفتوح — والتست ده بيفشل لو السطر ظهر فيه.
    func testTheAccountTableOfAnOpenAccountAddsUpToItsLastRow() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "pays":[{"o":"o1","a":200,"d":"2026-12-12","at":1765500000000}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.feePaid, 100, accuracy: 0.001, "the fee is on his account")
        XCTAssertEqual(row.takenBack, 0, accuracy: 0.001, "مفيش تصفية مدفوعة")
        XCTAssertEqual(row.standing, 300, accuracy: 0.001, "٦٠٠ − ٢٠٠ − ١٠٠: الرصيد مش صفر")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let account = try XCTUnwrap(tables(blocks).first { $0.header == nil })
        func value(_ label: String) throws -> Double {
            let line = try XCTUnwrap(account.rows.first { $0.cells.first?.runs.first?.text == label },
                                     "no row named \(label)")
            return printed(line)
        }
        XCTAssertEqual(try value("أكله"), row.own, accuracy: 0.01)
        XCTAssertEqual(try value("الإجمالي"), row.total, accuracy: 0.01)
        XCTAssertEqual(try value("المدفوع"), row.paid, accuracy: 0.01)
        XCTAssertEqual(try value("أساسي الميس المدفوع (يخصم)"), row.feePaid, accuracy: 0.01)
        // الحساب المفتوح مالوش سطر تصفية: ظهوره هنا عيب
        XCTAssertNil(account.rows.first { $0.cells.first?.runs.first?.text == "اللي أخده وقت التصفية" },
                     "الحساب المفتوح مالوش سطر «اللي أخده وقت التصفية»")
        let total = try value("الإجمالي")
        let paid = try value("المدفوع")
        let fee = try value("أساسي الميس المدفوع (يخصم)")
        XCTAssertEqual(total - paid - fee, row.standing, accuracy: 0.01,
                       "العمود بيوصل لـ«المتبقي» من غير أي سطر تصفية")
        XCTAssertEqual(try value("المتبقي"), row.standing, accuracy: 0.01,
                       "والرقم المطبوع تحت العمود هو الرصيد نفسه")
        XCTAssertEqual(account.rows.last?.cells.first?.runs.first?.text, "المتبقي")
    }

    /// الحساب **المقفول** (تصفية مدفوعة): «اللي أخده وقت التصفية» هو السطر اللي بيقفل الحساب.
    ///
    /// العلاقة، مستخرجة من المحرّك مش منقولة: `standing = total − paid − feePaid + takenBack`.
    /// في `BalanceEngine` الحساب المقفول `standing = 0`، و`net` بتاع التصفية = `balance − feePaid`،
    /// والسالب منه هو اللي بيتدفع له — فالسطر **بيتضاف** مش بيتطرح، وهو اللي بيرجّع الصفر.
    func testTheAccountTableOfAClosedAccountAddsUpToItsLastRow() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "pays":[{"o":"o1","a":700,"d":"2026-12-12","at":1765500000000}],
         "settle":[{"id":"s1","o":"o1","n":"محمود","net":-200,"feePaid":100,
                    "d":"2026-12-20","paid":true}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.feePaid, 100, accuracy: 0.001)
        XCTAssertEqual(row.takenBack, 200, accuracy: 0.001,
                       "دفع ٧٠٠ على ٦٠٠ ورسوم ١٠٠: الميس بيرجّعله ٢٠٠ — فرق موجب مش صفر")
        XCTAssertEqual(row.standing, 0, accuracy: 0.001, "حساب مقفول")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let account = try XCTUnwrap(tables(blocks).first { $0.header == nil })
        func value(_ label: String) throws -> Double {
            let line = try XCTUnwrap(account.rows.first { $0.cells.first?.runs.first?.text == label },
                                     "no row named \(label)")
            return printed(line)
        }
        // **السطر جزء من الحساب:** لو اتشال، `value` بترمي «no row named»، والسلسلة تحت مابتوصلش
        XCTAssertEqual(try value("اللي أخده وقت التصفية"), row.takenBack, accuracy: 0.01,
                       "السطر بيطبع اللي المحرّك بيحسبه")
        let total = try value("الإجمالي")
        let paid = try value("المدفوع")
        let fee = try value("أساسي الميس المدفوع (يخصم)")
        let took = try value("اللي أخده وقت التصفية")
        XCTAssertEqual(total - paid - fee + took, row.standing, accuracy: 0.01,
                       "العمود بيوصل لـ«المتبقي» بسطر اللي أخده")
        XCTAssertEqual(total - paid - fee + took, try value("المتبقي"), accuracy: 0.01,
                       "والرقم المطبوع تحت العمود هو نفسه")
        XCTAssertEqual(lastCell(try XCTUnwrap(account.rows.last)), "خالص",
                       "حساب مقفول: خلية «المتبقي» نفسها «خالص» — الصفر مش قراءة فاشلة")
        XCTAssertEqual(try value("المتبقي"), 0, accuracy: 0.01, "حساب مقفول: خالص")
        XCTAssertEqual(account.rows.last?.cells.first?.runs.first?.text, "المتبقي")
    }

    /// The guest a man hosts is charged at the guest's own share, the figure his account is
    /// charged with. His own share times the number of guests is not that figure: the last eater
    /// takes the odd piastres, so 320 over three portions is 106.66 and 106.68, and charging him
    /// 106.68 twice puts two piastres on the meal that it never cost.
    func testAHostedGuestIsChargedAtTheGuestsShare() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":320,
                   "eaters":["o2","o1"],"g":{"n":1,"mode":"o","host":"o1"}}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.own, 213.34, accuracy: 0.001, "106.68 for his portion and 106.66 for the guest")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let meals = try XCTUnwrap(tables(blocks).first)
        let line = try XCTUnwrap(meals.rows.first)
        XCTAssertEqual(printed(line), row.own, accuracy: 0.001,
                       "the row is the figure his account is charged with")
    }

    /// A guest on a man's account is charged to him even when he was not at the table: his account
    /// carries it, so the paper carries a row for it. Without the row the column reached zero while
    /// the total under it said 150.
    func testAMealHeOnlyHostedStillHasARow() throws {
        let json = """
        {"per":3,"fee":100,"cash0":1000,
         "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":300,
                   "eaters":["o2"],"g":{"n":1,"mode":"o","host":"o1"}}]}
        """
        let d = try doc(json)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        XCTAssertEqual(row.own, 150, accuracy: 0.001, "the guest's half of a two-portion meal")
        let blocks = StatementDocument.blocks(doc: d, row: row, name: row.name,
                                              meta: .init(issuer: "", issued: "x"))
        let meals = try XCTUnwrap(tables(blocks).first)
        XCTAssertEqual(meals.rows.count, 2, "the meal and its total")
        XCTAssertEqual(printed(try XCTUnwrap(meals.rows.first)), 150, accuracy: 0.001)
    }
}

// MARK: - ١٦٥ — شكل الورقة: هيدر الجدول وارتفاع العنوان

extension StatementPaperTests {

    private func table(header: Bool, rows: Int, label: String) -> StatementPaper.Table {
        StatementPaper.Table(
            fractions: [0.55, 0.45],
            header: header ? [StatementPaper.Cell("بند"), StatementPaper.Cell("مبلغ")] : nil,
            rows: (0..<rows).map { index in
                StatementPaper.Row([StatementPaper.Cell("\(label) \(index)"),
                                    StatementPaper.Cell("\(index * 10)")])
            })
    }

    /// صفحة صفوفها كلها من جدول مالوش هيدر مالهاش هيدر خالص — مش هيدر الجدول اللي قبله.
    func testAContinuationPageNeverBorrowsAnotherTablesHeader() {
        let pages = StatementPaper.paginate([.table(table(header: true, rows: 40, label: "نثريات")),
                                             .table(table(header: false, rows: 80, label: "حساب"))])
        XCTAssertGreaterThan(pages.count, 2, "الورقة لازم تتقسم لصفحتين على الأقل")

        var pagesOfHeaderlessRows = 0
        for page in pages {
            let tables = page.compactMap { piece -> StatementPaper.Table? in
                if case .row(_, let table) = piece { return table }
                return nil
            }
            let headers = page.filter { piece in
                if case .header = piece { return true }
                return false
            }
            guard !tables.isEmpty, tables.allSatisfy({ $0.header == nil }) else { continue }
            pagesOfHeaderlessRows += 1
            XCTAssertTrue(headers.isEmpty, "صفوف جدول بلا هيدر ما بتاخدش هيدر جدول تاني")
        }
        XCTAssertGreaterThan(pagesOfHeaderlessRows, 0, "الحالة لازم تكون حصلت فعلاً")
    }

    /// صفحة صفوفها من جدول ليه هيدر: الهيدر اللي فوقها هو هيدره هو.
    func testAContinuationPageRepeatsItsOwnHeader() {
        let pages = StatementPaper.paginate([.table(table(header: true, rows: 80, label: "نثريات"))])
        XCTAssertGreaterThan(pages.count, 1)
        for page in pages.dropFirst() {
            let headers = page.compactMap { piece -> [StatementPaper.Cell]? in
                if case .header(let cells, _) = piece { return cells }
                return nil
            }
            XCTAssertEqual(headers.count, 1, "كل صفحة متابعة بتبدأ بهيدر واحد")
            XCTAssertEqual(headers.first?.first?.runs.first?.text, "بند")
        }
    }

    /// عنوان طويل بيلف سطرين بياخد ارتفاعه، مش ارتفاع سطر واحد.
    func testALongSectionTitleTakesTheHeightItNeeds() {
        let short = StatementPaper.Piece.h2("قفل الشهر")
        let long = StatementPaper.Piece.h2(String(repeating: "قفل الشهر والترحيل والكشوف ", count: 6))
        XCTAssertGreaterThan(long.height, short.height, "العنوان الطويل ما بيركبش على اللي تحته")
    }

    /// ملاحظة طويلة بتاخد ارتفاعها هي كمان.
    func testALongNoteTakesTheHeightItNeeds() {
        let short = StatementPaper.Piece.note("ملاحظة", green: false)
        let long = StatementPaper.Piece.note(String(repeating: "ملاحظة طويلة على الورقة ", count: 12),
                                             green: false)
        XCTAssertGreaterThan(long.height, short.height)
    }
}
