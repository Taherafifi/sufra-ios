import XCTest
@testable import Sufra

/// The demo book has to open as a working mess. It is the first thing a new manager sees, so the
/// close card must balance and «مراجعة الأرقام» must show nothing he has to fix — a wall of red he
/// did not cause teaches him the app is broken. The two العهدة lines are informational and stay.
///
/// The document conserves value on its own: every meal is priced against the stock it drew, every
/// purchase, waste row, custody and shortage is backed by money or goods, and المرحّل is the mess's
/// own money at the start (cash 12,000 + opening stock 320 + opening gas 150 + opening incidentals
/// 100 + the cylinder 90 + carried balances 15 + dues 15 + a departed man's debt 75 + the opening
/// shortage 100 − the supplier debt 600 = 12,265). Nothing is reverse-engineered to make the card
/// close: if a row stops conserving value, the difference below stops being zero.
///
/// The printed report carries every term of the card and every finding the review makes, so a
/// failure says which term moved. `expectedToFail` stays as the switch for the day the demo needs
/// diagnosing again.
final class DemoDataTests: XCTestCase {

    private let expectedToFail = false

    func testTheDemoBookBalances() {
        let d = DemoData.doc()
        let stock = StockEngine.compute(d).totalValue
        let card = BalanceEngine.closingCard(d, stockValue: stock, counted: nil)
        let report = Self.report(card, stock: stock, cash: FinanceEngine.cash(d))
        print(report)
        let check = { XCTAssertTrue(card.balances, report) }
        if expectedToFail {
            XCTExpectFailure("the demo document does not balance yet", strict: false, failingBlock: check)
        } else {
            check()
        }
    }

    func testTheDemoReviewIsClean() {
        // the day the app itself calls today: the review's drawer check only reads a day record
        // whose date is today, so any other date audits a demo with its closed day left out
        let findings = AuditEngine.findings(DemoData.doc(), today: DemoData.today)
        // the custody lines are the mess owing a man for what he paid out of his pocket: true of
        // this demo, and informational. Everything else is a fault the manager did not cause — and the
        // demo document carries no hand-typed figure, so nothing is exempted for one.
        let blocking = findings.filter { !$0.id.hasPrefix("audit:custody:") }
        var lines: [String] = ["مراجعة الأرقام: \(findings.count) finding(s)، \(blocking.count) غير العهدة"]
        for f in findings {
            lines.append("مراجعة | " + f.severity + " | " + f.id + " | " + f.title)
        }
        let report = lines.joined(separator: "\n")
        print(report)
        let check = { XCTAssertTrue(blocking.isEmpty, report) }
        if expectedToFail {
            XCTExpectFailure("the demo review is not clean yet", strict: false, failingBlock: check)
        } else {
            check()
        }
    }

    /// الحالة الهادية في «المراقبة» (`MonitorView.swift:125-140` و`:180-187`) مش بتترسم غير لما
    /// `findings` تبقى فاضية، والديمو العادي فيه تنبيهات مقصودة. `DemoData.quiet` بيقفلهم من غير
    /// ما يلمس `document` — والتست ده بيثبّت إنه قفلهم فعلًا، وإن أي تنبيه جديد يظهر في الديمو
    /// بيتقال بالاسم هنا بدل ما يخفي الفرع الهادي في تست واجهة.
    func testTheQuietDemoHasNoMonitorFindings() {
        let findings = MonitorEngine.findings(DemoData.quietDoc(), today: DemoData.today)
        let names = findings.map { $0.id + " (" + $0.severity + "): " + $0.title }.joined(separator: " · ")
        XCTAssertTrue(findings.isEmpty, "الديمو الهادي لسه فيه تنبيهات: " + names)
    }

    /// Every term the card uses, one line each, so the build log alone is enough to correct the
    /// document: both sides line by line, the difference, and the identity's own terms.
    private static func report(_ card: ClosingCard, stock: Double, cash: Double) -> String {
        var out: [String] = []
        out.append("ليّا " + NumberText.plain(card.liyyaTotal)
            + " | عليّا " + NumberText.plain(card.aleyyaTotal)
            + " | فلوس الميس " + NumberText.plain(card.mess))
        out.append("الفرق " + NumberText.plain(card.difference)
            + " | بضاعة " + NumberText.plain(stock)
            + " | كاش الدفتر " + NumberText.plain(cash))
        out.append("أساسي " + NumberText.plain(card.collected)
            + " + مرحّل " + NumberText.plain(card.carried)
            + " − هالك " + NumberText.plain(card.wasteLoss)
            + " − ضيوف " + NumberText.plain(card.freeGuests)
            + " = " + NumberText.plain(card.mineTotal))
        out.append("هالك موزّع على الوجبات " + NumberText.plain(card.wasteDistributed))
        for l in card.liyya { out.append("ليّا | " + l.label + " | " + NumberText.plain(l.value)) }
        for l in card.aleyya { out.append("عليّا | " + l.label + " | " + NumberText.plain(l.value)) }
        for l in card.custody { out.append("عهدة | " + l.label + " | " + NumberText.plain(l.value)) }
        return out.joined(separator: "\n")
    }
}
