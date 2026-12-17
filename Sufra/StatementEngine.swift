import Foundation
import UIKit

/// كشف الحساب: what one officer owes, line by line, in the order the screen shows it.
/// The figures are the ones BalanceEngine already settles; this only names them and adds
/// them up for the paper he takes away.
enum StatementEngine {

    struct Line {
        let label: String
        let value: Double
        /// a running total rather than one of the parts
        let isTotal: Bool
    }

    struct MealLine {
        let date: String
        let name: String
        let amount: Double
    }

    /// المتبقي على الضباط and المستحق للضباط: only the positive balances are owed to the
    /// Mays, and only the negative ones are owed by it.
    static func totals(_ accounts: Accounts) -> (due: Double, credit: Double) {
        var due = 0.0
        var credit = 0.0
        for row in accounts.rows {
            if row.standing > 0 { due += row.standing }
            if row.standing < 0 { credit += -row.standing }
        }
        return (due, credit)
    }

    static func lines(_ row: AccountRow) -> [Line] {
        [
            Line(label: "أكله", value: row.own, isTotal: false),
            // two lines, not one: the incidentals never included his gas, and a statement that
            // says «نثرياته وغازُه» over a single figure invites the reader to check it against
            // the incidentals screen and find a different number
            Line(label: "نثرياته", value: row.incidentals, isTotal: false),
            Line(label: "غازُه", value: row.gas, isTotal: false),
            Line(label: "نصيب المدعوم", value: row.share - row.nc, isTotal: false),
            Line(label: "رصيد مرحّل ومبالغ افتتاحية", value: row.opening, isTotal: false),
            Line(label: "الإجمالي", value: row.total, isTotal: true),
            // المدفوع is a summary line, not one of the parts: the parts above add up to
            // الإجمالي, and the balance is what is left after this is taken off it
            Line(label: "المدفوع", value: row.paid, isTotal: true),
            // the fee is a prepayment against what he consumed, so it is a line of its own: without
            // it the statement's parts could not reach the figure at the bottom, and the paper he
            // takes away is the one that has to agree with the manager's screen
            Line(label: "أساسي الميس اللي دفعه", value: row.feePaid, isTotal: true),
            // what he took back when his settle was paid, on the same account: without it the parts
            // and the payments stop short of the figure at the bottom by the payout
            Line(label: "اللي أخده وقت التصفية", value: row.takenBack, isTotal: true),
            Line(label: row.standing >= 0 ? "المتبقي عليه" : "المتبقي له", value: abs(row.standing), isTotal: true)
        ]
    }

    /// Every meal he carries a share of, oldest first, with his own amount on it — and the guests he
    /// hosted as a line of their own, the same row صفحة الضابط adds. Without it «وجباته» stops short of
    /// «أكله» by exactly the guest he hosted, on the one document that leaves the building.
    static func meals(_ doc: BattalionData, officerID: String) -> [MealLine] {
        var out: [MealLine] = []
        let his = doc.meals.filter { $0.eaters.contains(officerID) }.sorted { $0.date < $1.date }
        for meal in his {
            let share = meal.sub ? 0 : MealEngine.share(meal, for: officerID)
            out.append(MealLine(date: meal.date, name: meal.name, amount: share))
            if let g = meal.guest, g.mode == "o", g.host == officerID, !meal.sub {
                let extra = ((MealEngine.guestCost(meal)) * 100).rounded() / 100
                if extra > 0 {
                    out.append(MealLine(date: meal.date,
                                        name: "ضيوف على حسابك (" + NumberText.plain(g.n) + ")",
                                        amount: extra))
                }
            }
        }
        return out
    }

}
