import XCTest
@testable import Sufra

/// جدول حساب الضابط على الورق: الكلام والأرقام اللي بيتطبعوا، من غير UIKit.
///
/// التست ده جوّه البوابة (`tools/gate/files.txt`) عشان الغلطة اللي وقّعت الران #581 ماتفوتش تاني:
/// سطر «المتبقي» بيتطبع بالكلام («عليه 300» / «له 70» / «خالص») مش برقم مجرّد، وأي قارئ بيعامله
/// كرقم بياخد صفر.
///
/// كل الأرقام هنا من `BalanceEngine.accounts` على فيكستشر JSON — مش `standing` مبني بالإيد.
final class StatementTableTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// الصف اللي المحرّك بيحسبه للضابط o1 — نفس اللي الشاشة والورق بيقروا منه.
    private func engineRow(_ json: String) throws -> AccountRow {
        let d = try doc(json)
        return try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" },
                             "المحرّك ماطلّعش صف لـo1")
    }

    /// حساب مفتوح: أكله ٦٠٠ (وجبة واحدة)، مدفوع ٢٠٠، أساسي مدفوع ١٠٠ → الرصيد ٣٠٠.
    private let openAccount = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "pays":[{"o":"o1","a":200,"d":"2026-12-12","at":1765500000000}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
               "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
    """

    /// حساب مقفول بتصفية مدفوعة: مدفوع ٧٠٠ على ٦٠٠، أساسي ١٠٠، رجع له ٢٠٠ → الرصيد صفر.
    private let closedAccount = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "pays":[{"o":"o1","a":700,"d":"2026-12-12","at":1765500000000}],
     "settle":[{"id":"s1","o":"o1","n":"محمود","net":-200,"feePaid":100,
                "d":"2026-12-20","paid":true}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
               "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
    """

    /// مدفوع أكتر من أكله وبلا أساسي مدفوع: الرصيد بالسالب (له).
    private let creditAccount = """
    {"per":3,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود"}],
     "pays":[{"o":"o1","a":700,"d":"2026-12-12","at":1765500000000}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
               "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
    """

    /// وجبة مدعومة: أكله مابيتحسبش في «أكله»، ونصيبه منها (`share`) أكبر من نثرياته (`nc`)،
    /// فسطر «أكل مدعوم موزع» بيطلع = `share − nc`.
    private let subsidisedAccount = """
    {"per":3,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود"}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,"sub":true,
               "eaters":["o1"],"ings":[{"n":"أرز","s":"b","q":4,"p":150}]}]}
    """

    private func label(_ row: StatementPaper.Row) -> String {
        row.cells.first?.runs.first?.text ?? ""
    }

    private func printed(_ row: StatementPaper.Row) -> String {
        row.cells.last?.runs.first?.text ?? ""
    }

    private func line(_ table: StatementPaper.Table, _ name: String) throws -> StatementPaper.Row {
        try XCTUnwrap(table.rows.first { label($0) == name }, "مفيش سطر «\(name)» في الجدول")
    }

    /// مجموع كل الصفوف اللي قبل صف معيّن — يعني الجدول بيتجمع صف صف، مش رقم واحد.
    private func sumBefore(_ table: StatementPaper.Table, _ name: String) throws -> Double {
        var sum = 0.0
        for row in table.rows {
            if label(row) == name { return sum }
            sum += StatementCellText.number(printed(row))
        }
        XCTFail("مفيش سطر «\(name)» في الجدول")
        return .nan
    }

    /// الرصيد الموجب: «عليه 300» — بالكلام، والرقم جوّاه.
    func testTheStandingLinePrintsWhatHeOwesInWords() throws {
        let r = try engineRow(openAccount)
        XCTAssertEqual(r.standing, 300, accuracy: 0.001, "٦٠٠ − ٢٠٠ − ١٠٠ من المحرّك")
        let table = StatementTableBuilder.accountTable(r)
        let last = try XCTUnwrap(table.rows.last)
        XCTAssertEqual(label(last), "المتبقي", "آخر سطر في الجدول")
        XCTAssertEqual(last.total, true, "سطر إجمالي")
        XCTAssertEqual(printed(last), "عليه 300", "الخلية بتتطبع بالكلام مش برقم مجرّد")
        XCTAssertEqual(last.cells.last?.runs.first?.tone, .owed, "أحمر: اللي عليه")
        XCTAssertEqual(StatementCellText.number(printed(last)), r.standing, accuracy: 0.01,
                       "والقارئ بيرجّع الرصيد نفسه")
    }

    /// الرصيد السالب: «له …» بنغمة تانية.
    func testTheStandingLinePrintsWhatIsHisInWords() throws {
        let r = try engineRow(creditAccount)
        XCTAssertLessThan(r.standing, -0.005, "الفيكستشر لازم يطلّع رصيد بالسالب")
        let table = StatementTableBuilder.accountTable(r)
        let last = try XCTUnwrap(table.rows.last)
        XCTAssertEqual(label(last), "المتبقي")
        XCTAssertEqual(printed(last), "له " + NumberText.plain(-r.standing))
        XCTAssertEqual(last.cells.last?.runs.first?.tone, .credit)
        XCTAssertEqual(StatementCellText.number(printed(last)), -r.standing, accuracy: 0.01)
    }

    /// الحساب المقفول: «خالص»، وبلا نغمة.
    func testAClosedAccountPrintsKhalesWithNoTone() throws {
        let r = try engineRow(closedAccount)
        XCTAssertEqual(r.standing, 0, accuracy: 0.001, "مقفول")
        XCTAssertEqual(r.takenBack, 200, accuracy: 0.001, "المحرّك بيحسب اللي رجع له")
        let table = StatementTableBuilder.accountTable(r)
        let last = try XCTUnwrap(table.rows.last)
        XCTAssertEqual(printed(last), "خالص")
        XCTAssertNil(last.cells.last?.runs.first?.tone)
        XCTAssertEqual(StatementCellText.number(printed(last)), 0, accuracy: 0.01)
    }

    /// **الجمع فعلًا:** صفوف الجدول بتتجمع، والمجموع بيوصل لسطر «الإجمالي»، وبعد الخصومات
    /// بيوصل للرصيد اللي المحرّك بيحسبه.
    func testTheTableRowsAddUpToTheStandingLine() throws {
        let r = try engineRow(openAccount)
        let table = StatementTableBuilder.accountTable(r)
        let sum = try sumBefore(table, "الإجمالي")
        let total = StatementCellText.number(printed(try line(table, "الإجمالي")))
        XCTAssertEqual(sum, total, accuracy: 0.01, "مجموع الصفوف = الإجمالي")

        let paid = StatementCellText.number(printed(try line(table, "المدفوع")))
        let fee = StatementCellText.number(printed(try line(table, "أساسي الميس المدفوع (يخصم)")))
        let standing = StatementCellText.number(printed(try XCTUnwrap(table.rows.last)))
        XCTAssertEqual(total - paid - fee, standing, accuracy: 0.01,
                       "الإجمالي − المدفوع − الأساسي = الرصيد المطبوع")
        XCTAssertEqual(standing, r.standing, accuracy: 0.01, "والمطبوع = رصيد المحرّك")
    }

    /// الحساب المقفول: نفس الجمع، وبسطر «اللي أخده وقت التصفية» اللي بيرجّعه للصفر.
    func testTheClosedAccountRowsAddUpWithTheTakenBackLine() throws {
        let r = try engineRow(closedAccount)
        let table = StatementTableBuilder.accountTable(r)
        let total = StatementCellText.number(printed(try line(table, "الإجمالي")))
        let paid = StatementCellText.number(printed(try line(table, "المدفوع")))
        let fee = StatementCellText.number(printed(try line(table, "أساسي الميس المدفوع (يخصم)")))
        let took = StatementCellText.number(printed(try line(table, "اللي أخده وقت التصفية")))
        XCTAssertEqual(took, r.takenBack, accuracy: 0.01, "السطر بيطبع اللي المحرّك بيحسبه")
        let standing = StatementCellText.number(printed(try XCTUnwrap(table.rows.last)))
        XCTAssertEqual(total - paid - fee + took, standing, accuracy: 0.01,
                       "العمود بيوصل للرصيد بسطر التصفية")
        XCTAssertEqual(standing, r.standing, accuracy: 0.01)
    }

    /// سطر «اللي أخده وقت التصفية» بيظهر لما يكون فيه مبلغ، ومابيظهرش وهو صفر.
    func testTheTakenBackLineAppearsOnlyWhenThereIsSomethingToTake() throws {
        let open = StatementTableBuilder.accountTable(try engineRow(openAccount))
        XCTAssertNil(open.rows.first { label($0) == "اللي أخده وقت التصفية" }, "صفر مايعملش سطر")
        let closed = StatementTableBuilder.accountTable(try engineRow(closedAccount))
        XCTAssertNotNil(closed.rows.first { label($0) == "اللي أخده وقت التصفية" })
    }

    /// **صف «أكل مدعوم»:** بيطلع لما `share > nc`، بقيمته من المحرّك (`share − nc`)، ومحسوب
    /// جوّه الإجمالي — من غيره المجموع بيقف ناقص بالمبلغ ده بالظبط.
    func testTheSubsidisedMealIsItsOwnRowAndCountsInTheTotal() throws {
        let r = try engineRow(subsidisedAccount)
        XCTAssertGreaterThan(r.share - r.nc, 0.005,
                             "الفيكستشر لازم يطلّع نصيب المدعوم أكبر من النثريات")
        let table = StatementTableBuilder.accountTable(r)
        let row = try line(table, "أكل مدعوم موزع")
        XCTAssertEqual(StatementCellText.number(printed(row)), r.share - r.nc, accuracy: 0.01,
                       "السطر = share − nc من المحرّك")
        let total = StatementCellText.number(printed(try line(table, "الإجمالي")))
        let sum = try sumBefore(table, "الإجمالي")
        XCTAssertEqual(sum, total, accuracy: 0.01, "مجموع الصفوف = الإجمالي، والمدعوم جوّاه")
        XCTAssertEqual(total - (sum - StatementCellText.number(printed(row))), r.share - r.nc,
                       accuracy: 0.01, "من غير سطر المدعوم المجموع بيقف ناقص بقيمته")
        XCTAssertEqual(StatementCellText.number(printed(try XCTUnwrap(table.rows.last))),
                       r.standing, accuracy: 0.01, "والمتبقي = رصيد المحرّك")
    }

    /// **حارس النص غير المفهوم:** القارئ بيرجّع `nan` مش صفر، فالفشل بيبان بدل ما يتخفي.
    func testAnUnreadableCellReadsAsNaN() {
        XCTAssertTrue(StatementCellText.number("؟؟").isNaN, "نص مش مفهوم = nan، مش صفر")
        XCTAssertTrue(StatementCellText.number("").isNaN, "خلية فاضية = nan")
        XCTAssertTrue(StatementCellText.number("عليه ").isNaN, "الكلمة بلا رقم = nan")
        XCTAssertEqual(StatementCellText.number("عليه 300"), 300, accuracy: 0.001)
        XCTAssertEqual(StatementCellText.number("له 70"), 70, accuracy: 0.001)
        XCTAssertEqual(StatementCellText.number("خالص"), 0, accuracy: 0.001)
        XCTAssertEqual(StatementCellText.number("1,250"), 1250, accuracy: 0.001)
        XCTAssertFalse(StatementCellText.number("عليه 300").isNaN, "الرقم المقروء مش nan")
    }
}
