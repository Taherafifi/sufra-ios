import XCTest
@testable import Sufra

/// جدول حساب الضابط على الورق: الكلام والأرقام اللي بيتطبعوا، من غير UIKit.
///
/// التست ده جوّه البوابة (`tools/gate/files.txt`) عشان الغلطة اللي وقّعت الران #581 ماتفوتش تاني:
/// سطر «المتبقي» بيتطبع بالكلام («عليه 300» / «له 70» / «خالص») مش برقم مجرّد، وأي قارئ بيعامله
/// كرقم بياخد صفر.
final class StatementTableTests: XCTestCase {

    /// صف ضابط بالأرقام اللي المحرّك بيعطيها: `standing = total − paid − feePaid + takenBack`.
    private func row(own: Double = 600, nc: Double = 0, share: Double = 0, opening: Double = 0,
                     paid: Double = 200, feePaid: Double = 100, takenBack: Double = 0) -> AccountRow {
        let total = own + nc + opening
        return AccountRow(officerID: "o1", name: "محمود", own: own, meals: own, gas: 0, nc: nc,
                          share: share, opening: opening, paid: paid, total: total,
                          balance: total - paid, feePaid: feePaid, takenBack: takenBack,
                          standing: total - paid - feePaid + takenBack)
    }

    private func cellText(_ row: StatementPaper.Row) -> String {
        row.cells.last?.runs.first?.text ?? ""
    }

    /// الرصيد الموجب: «عليه 300» — بالكلام، والرقم جوّاه.
    func testTheStandingLinePrintsWhatHeOwesInWords() {
        let r = row(own: 600, paid: 200, feePaid: 100)
        XCTAssertEqual(r.standing, 300, accuracy: 0.001)
        let table = StatementTableBuilder.accountTable(r)
        let last = table.rows.last
        XCTAssertEqual(last?.cells.first?.runs.first?.text, "المتبقي", "آخر سطر في الجدول")
        XCTAssertEqual(last?.total, true, "سطر إجمالي")
        XCTAssertEqual(cellText(table.rows[table.rows.count - 1]), "عليه 300",
                       "الخلية بتتطبع بالكلام مش برقم مجرّد")
        XCTAssertEqual(last?.cells.last?.runs.first?.tone, .owed, "أحمر: اللي عليه")
    }

    /// الرصيد السالب: «له 70» — نفس السطر بالكلمة التانية والنغمة التانية.
    func testTheStandingLinePrintsWhatIsHisInWords() {
        let r = row(own: 600, paid: 700, feePaid: 0, takenBack: 0)
        XCTAssertEqual(r.standing, -100, accuracy: 0.001)
        let table = StatementTableBuilder.accountTable(r)
        XCTAssertEqual(cellText(table.rows[table.rows.count - 1]), "له 100")
        XCTAssertEqual(table.rows.last?.cells.last?.runs.first?.tone, .credit)
    }

    /// الحساب المقفول: «خالص»، وبلا نغمة.
    func testAClosedAccountPrintsKhalesWithNoTone() {
        let r = row(own: 600, paid: 700, feePaid: 100, takenBack: 200)
        XCTAssertEqual(r.standing, 0, accuracy: 0.001, "مقفول")
        let table = StatementTableBuilder.accountTable(r)
        XCTAssertEqual(cellText(table.rows[table.rows.count - 1]), "خالص")
        XCTAssertNil(table.rows.last?.cells.last?.runs.first?.tone)
    }

    /// العمود بيوصل لآخر سطر: الإجمالي − المدفوع − الأساسي + اللي أخده = الرصيد المطبوع.
    func testTheColumnAddsUpToTheLastRow() {
        let open = row(own: 600, paid: 200, feePaid: 100)
        let closed = row(own: 600, paid: 700, feePaid: 100, takenBack: 200)
        for r in [open, closed] {
            let table = StatementTableBuilder.accountTable(r)
            let labels = table.rows.compactMap { $0.cells.first?.runs.first?.text }
            XCTAssertEqual(labels.first, "أكله")
            XCTAssertEqual(labels.last, "المتبقي")
            let total = StatementTableBuilder.accountTable(r).rows
                .first { $0.cells.first?.runs.first?.text == "الإجمالي" }
            XCTAssertNotNil(total, "سطر الإجمالي موجود")
            let printed = cellText(table.rows[table.rows.count - 1])
            let number = Double(printed
                .replacingOccurrences(of: "عليه ", with: "")
                .replacingOccurrences(of: "له ", with: "")
                .replacingOccurrences(of: "خالص", with: "0")) ?? .nan
            XCTAssertEqual(number, abs(r.standing), accuracy: 0.01,
                           "الرقم اللي في آخر سطر هو الرصيد: \(printed)")
        }
    }

    /// سطر «اللي أخده وقت التصفية» بيظهر لما يكون فيه مبلغ، ومابيظهرش وهو صفر.
    func testTheTakenBackLineAppearsOnlyWhenThereIsSomethingToTake() {
        let withIt = StatementTableBuilder.accountTable(
            row(own: 600, paid: 700, feePaid: 100, takenBack: 200))
        XCTAssertEqual(withIt.rows.first { $0.cells.first?.runs.first?.text == "اللي أخده وقت التصفية" }?
                        .cells.last?.runs.first?.text, "200")
        let withoutIt = StatementTableBuilder.accountTable(
            row(own: 600, paid: 200, feePaid: 100, takenBack: 0))
        XCTAssertNil(withoutIt.rows.first { $0.cells.first?.runs.first?.text == "اللي أخده وقت التصفية" },
                     "صفر مايعملش سطر")
    }
}
