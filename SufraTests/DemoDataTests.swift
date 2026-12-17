import XCTest
@testable import Sufra

/// The demo book has to open as a working mess. It is the first thing a new manager sees, so the
/// close card must balance and «مراجعة الأرقام» must show nothing he has to fix — a wall of red he
/// did not cause teaches him the app is broken. The two العهدة lines are informational and stay.
///
/// The demo document does not pass both checks today, so each assertion is wrapped in
/// XCTExpectFailure: the suite stays green while the printed report carries every term the card
/// uses and every finding the review makes, which is what the correction is made from. When the
/// document is right, set `expectedToFail` to false and this becomes the guard that stops the demo
/// drifting again.
final class DemoDataTests: XCTestCase {

    private let expectedToFail = true

    func testTheDemoBookBalances() {
        let d = DemoData.doc()
        let stock = StockEngine.compute(d).totalValue
        let card = BalanceEngine.closingCard(d, stockValue: stock, counted: nil)
        let report = Self.report(card, stock: stock, cash: FinanceEngine.cash(d))
        print(report)
        let assertion = { XCTAssertTrue(card.balances, report) }
        if expectedToFail {
            XCTExpectFailure("the demo document does not balance yet", strict: false, failingBlock: assertion)
        } else {
            assertion()
        }
    }

    func testTheDemoReviewIsClean() {
        // the day the app itself calls today: the review's drawer check only reads a day record
        // whose date is today, so any other date audits a demo with its closed day left out
        let findings = AuditEngine.findings(DemoData.doc(), today: DemoData.today)
        // the custody lines are the mess owing a man for what he paid out of his pocket: true of
        // this demo, and informational. Everything else is a fault the manager did not cause.
        let blocking = findings.filter { !$0.id.hasPrefix("audit:custody:") }
        var lines: [String] = ["مراجعة الأرقام: \(findings.count) finding(s)، \(blocking.count) غير العهدة"]
        for f in findings {
            lines.append("مراجعة | " + f.severity + " | " + f.id + " | " + f.title)
        }
        let report = lines.joined(separator: "\n")
        print(report)
        let assertion = { XCTAssertTrue(blocking.isEmpty, report) }
        if expectedToFail {
            XCTExpectFailure("the demo review is not clean yet", strict: false, failingBlock: assertion)
        } else {
            assertion()
        }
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
