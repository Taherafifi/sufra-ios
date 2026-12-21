import Foundation

/// One meal as the officer sees it on his own page. Same rows the web app puts
/// in a published statement: his share of each meal he ate, plus any guests he
/// hosted, which are charged to him on top.
struct OfficerMealRow {
    let d: String
    let typeLabel: String
    let name: String
    let amount: Double
    let at: Double?
    let isGuest: Bool
}

struct OfficerPaymentRow {
    let amount: Double
    let d: String
    /// Where the money went: «الخزنة» or the man who took it. The row prints this instead of the
    /// date, which the sentence under the list already carries.
    let receivedBy: String
    let at: Double?
}

/// A deficit or surplus recorded against him when a day's count was off.
struct OfficerCustodyRow {
    let d: String
    let amount: Double
    let isShort: Bool
    let by: String
    let note: String
}

struct OfficerPage {
    let name: String
    let balance: Double
    /// his own food
    let own: Double
    /// his share of the indirect costs: consumed incidentals and distributed waste, no gas
    let indirect: Double
    /// what his own meals drew from the cylinder, kept apart from the incidentals
    let gas: Double
    /// the subsidised-meal share added on top of the indirect share
    let subsidy: Double
    let opening: Double
    let paid: Double
    /// What the mess paid him back when his settle was paid.
    let takenBack: Double
    /// أساسي الميس اللي دفعه فعلاً: a prepayment against what he consumed, so the figure above is
    /// net of it and this line is what makes the breakdown reach that figure.
    let feePaid: Double
    let meals: [OfficerMealRow]
    let payments: [OfficerPaymentRow]
    let custodies: [OfficerCustodyRow]
    let lastPayment: OfficerPaymentRow?
}

/// Port of what the web app publishes to an officer: the numbers it builds in
/// the statement snapshot (bal, bd.o / bd.n / bd.op / bd.pd, ml, sh, lp).
enum OfficerEngine {

    /// ٢٠٠ — ليه «كشف حسابي» مش بيفتح: الحساب ده مش مربوط بضابط في الميس، والكشف بيتبني من صف
    /// الضابط. السطر ده بيقولها بدل ما الصف يختفي من غير سبب.
    static let statementNeedsLink = "كشف حسابك بيظهر هنا لما يتوصل حسابك بضابط في الميس. كلّم مسؤول الميس."

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// Everything that stops an officer coming off the roll, all of it and with the figures — the
    /// sheet asks this before it offers the delete, so a delete that will be refused is never on
    /// the screen, and the model asks it again before writing.
    static func deleteProblems(_ doc: BattalionData, officerID: String) -> [String] {
        var out: [String] = []
        let meals = doc.meals.filter { $0.eaters.contains(officerID) }.count
        if meals > 0 {
            out.append("مسجل في " + String(meals) + " وجبة. امسحه من الوجبات الأول أو سجّل إنه مشي.")
        }
        return out + moneyProblems(doc, officerID: officerID)
    }

    /// The money side of it, on its own: what a settle has to close before he can come off the roll.
    static func moneyProblems(_ doc: BattalionData, officerID: String) -> [String] {
        guard let o = doc.officers.first(where: { $0.id == officerID }) else { return [] }
        var out: [String] = []
        if let open = doc.settles.first(where: { $0.officer == officerID && !$0.paid }) {
            let live = SettleEngine.shownNet(doc, open)
            out.append("عليه تصفية مسجلة ولسه ما اتدفعتش: " + NumberText.plain(abs(live))
                       + " جنيه. اقفلها — «اتدفع» أو «لسه» — وبعدها امسحه.")
        }
        if SettleEngine.closedByPaidSettle(doc, officerID: officerID) {
            // his fee money is still in the drawer and his deposit rows are the only thing that
            // accounts for it: deleting him takes the fee out of the box with no movement behind
            // it, which is how the drawer went negative after a settle was paid
            let inDrawer = FinanceEngine.depositFolded(doc, o)
            if inDrawer > 0.005 {
                out.append("أساسي الميس اللي دفعه " + NumberText.plain(inDrawer)
                           + " جنيه لسه محسوب في الخزنة، وسطور إيداعه هي اللي بتفسّره. لو شلته، الخزنة "
                           + "هتقل بالمبلغ ده من غير أي حركة. اقفل الشهر الأول — وقتها الفلوس بتتطوى في "
                           + "المرحّل — وبعدها امسحه.")
            }
            return out
        }
        var money: [String] = []
        let fee = FinanceEngine.feePaid(doc, o)
        if fee > 0.005 {
            money.append("دفع من أساسي الميس " + NumberText.plain(fee) + " جنيه، والفلوس دي في الخزنة")
        }
        // his standing figure, the one every screen prints: the gross balance here said «حسابه 350
        // جنيه عليه» for a man the accounts show as «ياخد 400»
        let standing = BalanceEngine.accounts(doc).rows.first { $0.officerID == officerID }?.standing ?? 0
        if abs(standing) > 0.005 {
            money.append("حسابه " + NumberText.plain(abs(standing)) + " جنيه "
                         + (standing > 0 ? "عليه" : "له"))
        }
        if !money.isEmpty {
            out.append(money.joined(separator: "، ") + " — محتاج تصفية مدفوعة من «التصفية» الأول.")
        }
        // مفيش فصل من غير تصفية: ضابط `fee` و`standing` بتوعه صفر كان بيعدّي من هنا من غير أي سطر
        // تصفية، فالمستند ماكانش فيه أثر إن حسابه اتسوّى. التصفية **شرط**، مش نتيجة حساب الفلوس
        // (قرار طاهر ٢٠٢٦-١٢-٢١). اللي معاه تصفية مدفوعة رجع فوق قبل السطر ده.
        // العهدة وعجز الاستلام من `SettleBlock` — نفس اللي بيمنع التصفية بيمنع الخروج. ضابط رصيده
        // صفر وفيه عهدة في إيده كان بيعدّي الحذف، والعهدة تروح معاه.
        for item in SettleBlock.items(doc, officerID: officerID) {
            out.append(item.reason)
        }
        // الرسالة دي بس لما مفيش حاجة تتقال: صاحب الـ٣٠٠ بيسمع مبلغه، وصاحب العهدة بيسمع عهدته
        if out.isEmpty {
            out.append("مفيش تصفية مدفوعة على الضابط ده. اعمل تصفية من «التصفية» — ولو أرقامها كلها صفر — "
                       + "واقفلها «اتدفع»، وبعدها امسحه.")
        }
        return out
    }

    /// Which officer row belongs to the signed-in member: the number saved on the membership, and
    /// only that.
    ///
    /// The link used to fall back to the name written on the account when the row carried no
    /// reference. Two men with one name, a name typed with a different hamza, or a man whose name
    /// was corrected all landed on someone else's account — a guessed link is worse than no link,
    /// because it pays the wrong man. Taher's decision (Dec 20): the number is the link, the name is
    /// display only, and an account with no number is «مش مربوط» until it is given one.
    static func officerID(_ doc: BattalionData, member: Member?) -> String? {
        guard let m = member, let ref = m.officerRef, !ref.isEmpty else { return nil }
        guard doc.officers.contains(where: { $0.id == ref }) else { return nil }
        return ref
    }

    static func page(_ doc: BattalionData, officerID: String) -> OfficerPage? {
        guard let row = BalanceEngine.accounts(doc).rows.first(where: { $0.officerID == officerID })
        else { return nil }

        var meals: [OfficerMealRow] = []
        for m in doc.meals where m.eaters.contains(officerID) {
            meals.append(OfficerMealRow(d: m.date,
                                        typeLabel: MealEngine.typeLabel(m.t),
                                        name: m.name,
                                        amount: rd(MealEngine.share(m, for: officerID)),
                                        at: m.at,
                                        isGuest: false))
            // guests he hosted are his own line, like the web app adds
            if let g = m.guest, g.mode == "o", g.host == officerID, !m.sub {
                let extra = rd(MealEngine.guestCost(m))
                if extra > 0 {
                    meals.append(OfficerMealRow(d: m.date,
                                                typeLabel: "ضيوف",
                                                name: "ضيوف على حسابك (\(NumberText.plain(g.n)))",
                                                amount: extra,
                                                at: m.at,
                                                isGuest: true))
                }
            }
        }
        meals.sort { $0.d < $1.d }

        let payments = doc.pays
            .filter { $0.officer == officerID }
            .map { OfficerPaymentRow(amount: $0.amount, d: $0.d, receivedBy: $0.receivedBy, at: $0.at) }
            .sorted { $0.d < $1.d }

        let name = row.name
        let custodies = doc.custodies
            .filter { !$0.sg.isEmpty && $0.who == name && $0.per == doc.per }
            .map { OfficerCustodyRow(d: $0.d, amount: rd($0.amount), isShort: $0.kind == "adv",
                                     by: $0.by, note: $0.note) }
            .sorted { $0.d > $1.d }

        return OfficerPage(name: name,
                           balance: rd(row.standing),
                           own: rd(row.own),
                           indirect: rd(row.incidentals),
                           gas: rd(row.gas),
                           subsidy: rd(row.share - row.nc),
                           opening: rd(row.opening),
                           paid: rd(row.paid),
                           takenBack: rd(row.takenBack),
                           feePaid: rd(row.feePaid),
                           meals: meals,
                           payments: payments,
                           custodies: custodies,
                           lastPayment: payments.last)
    }

    /// The line the web app puts above the big number.
    static func balanceLabel(_ balance: Double) -> String {
        if balance > 0.004 { return "المتبقي عليك" }
        if balance < -0.004 { return "ليك عند الميس" }
        return "حسابك خالص"
    }

    /// The breakdown under the balance: أكلك + نثرياتك + غازك + نصيبك من المدعوم + مرحّل − اللي
    /// دفعته − أساسي الميس اللي دفعته. Every part is here, so the total is the figure above it. The
    /// subsidised share used to be left out of the sum and printed as «منها», which read as a note
    /// on a number that did not contain it.
    static func breakdownTotal(_ page: OfficerPage) -> Double {
        rd(page.own + page.indirect + page.gas + page.subsidy + page.opening
           - page.paid - page.feePaid + page.takenBack)
    }

    /// The same parts as one line for the top of his page, so the sentence and the number agree.
    static func breakdownLine(_ page: OfficerPage) -> String {
        var plus = ["أكلك " + Theme.number(page.own),
                    "نثرياتك " + Theme.number(page.indirect)]
        if abs(page.gas) > 0.004 { plus.append("غازك " + Theme.number(page.gas)) }
        if abs(page.subsidy) > 0.004 { plus.append("نصيبك من المدعوم " + Theme.number(page.subsidy)) }
        if abs(page.opening) > 0.004 { plus.append("مرحّل " + Theme.number(page.opening)) }
        if abs(page.takenBack) > 0.004 { plus.append("اللي أخدته وقت التصفية " + Theme.number(page.takenBack)) }
        let minus = ["اللي دفعته " + Theme.number(page.paid),
                     "أساسي الميس اللي دفعته " + Theme.number(page.feePaid)]
        return plus.joined(separator: " + ") + " − " + minus.joined(separator: " − ")
    }
}
