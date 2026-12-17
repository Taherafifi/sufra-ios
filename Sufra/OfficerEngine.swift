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
    let meals: [OfficerMealRow]
    let payments: [OfficerPaymentRow]
    let custodies: [OfficerCustodyRow]
    let lastPayment: OfficerPaymentRow?
}

/// Port of what the web app publishes to an officer: the numbers it builds in
/// the statement snapshot (bal, bd.o / bd.n / bd.op / bd.pd, ml, sh, lp).
enum OfficerEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// Which officer row belongs to the signed-in member.
    static func officerID(_ doc: BattalionData, member: Member?) -> String? {
        guard let m = member else { return nil }
        if let ref = m.officerRef, !ref.isEmpty,
           doc.officers.contains(where: { $0.id == ref }) {
            return ref
        }
        // older rows have no link: fall back to the name written on the account
        if let name = m.displayName?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
           let hit = doc.officers.first(where: { $0.name == name }) {
            return hit.id
        }
        return nil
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
            .map { OfficerPaymentRow(amount: $0.amount, d: $0.d, at: $0.at) }
            .sorted { $0.d < $1.d }

        let name = row.name
        let custodies = doc.custodies
            .filter { !$0.sg.isEmpty && $0.who == name && $0.per == doc.per }
            .map { OfficerCustodyRow(d: $0.d, amount: rd($0.amount), isShort: $0.kind == "adv",
                                     by: $0.by, note: $0.note) }
            .sorted { $0.d > $1.d }

        return OfficerPage(name: name,
                           balance: rd(row.balance),
                           own: rd(row.own),
                           indirect: rd(row.incidentals),
                           gas: rd(row.gas),
                           subsidy: rd(row.share - row.nc),
                           opening: rd(row.opening),
                           paid: rd(row.paid),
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

    /// The breakdown the web app prints under the balance:
    /// أكلك + نثرياتك + مرحّل − اللي دفعته.
    /// Note: this leaves out the subsidised-meal share, exactly like the web app,
    /// so it can differ from the balance when the period has supported meals.
    static func breakdownTotal(_ page: OfficerPage) -> Double {
        rd(page.own + page.indirect + page.gas + page.opening - page.paid)
    }
}
