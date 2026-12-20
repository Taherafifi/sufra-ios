import Foundation

/// التصفية مابتقفلش قبل إن اللي عليه يترجع أو يتسلّم، واللي أخده من عهدة يرجع للخزنة.
///
/// Two things stand in the way of closing a man's account, and each one is its own movement with
/// its own amount: a custody still in his hand (money the treasury handed him that has not come
/// back and has not been handed to somebody still on the roll), and a shortage he still owes. The
/// screen says them one by one — a single sentence about «حسابه» hides which pound is where, and
/// the money rule here is that every pound traces to a person and a movement.
enum SettleBlock {

    /// One thing standing in the way: what it is, in one sentence, and how much.
    struct Item: Equatable {
        let reason: String
        let amount: Double
    }

    /// What still stands in the way of this officer's settle, oldest reason first. Empty means the
    /// settle may be recorded and paid.
    static func items(_ doc: BattalionData, officerID: String) -> [Item] {
        guard let officer = doc.officers.first(where: { $0.id == officerID }) else { return [] }
        var out: [Item] = []

        // the custody in his hand: what the treasury handed him, less what came back, what he
        // spent out of it, what he handed to somebody else, and what was written off
        let custody = rd(BalanceEngine.custodyBalance(doc, officerID, alsoName: officer.name))
        if custody > 0.005 {
            out.append(Item(reason: "عهدة في إيده لسه ما رجعتش للخزنة ولا اتسلّمت لضابط شغّال: "
                            + NumberText.plain(custody) + " جنيه",
                            amount: custody))
        }

        // the shortage he still owes: what the hand-over found short, less what he has paid of it
        let owed = shortageLeft(doc, officerID: officerID, name: officer.name)
        if owed > 0.005 {
            out.append(Item(reason: "عجز استلام لسه ما اتدفعش: " + NumberText.plain(owed) + " جنيه",
                            amount: owed))
        }
        return out
    }

    /// The refusal the sheet shows before it records or pays anything: every movement on its own
    /// line with its own figure, then what to do about them. Nil when nothing stands in the way.
    static func problem(_ doc: BattalionData, officerID: String) -> String? {
        let items = items(doc, officerID: officerID)
        guard !items.isEmpty else { return nil }
        let lines = items.map { "• " + $0.reason }
        return (["مش هينفع نقفل حسابه دلوقتي — فيه حاجات لسه مفتوحة:"]
                + lines
                + ["رجّع العهدة للخزنة أو سلّمها لضابط شغّال، وسدّد العجز، وبعدها التصفية تتقفل."])
            .joined(separator: "\n")
    }

    /// What a hand-over found short for this man, less what he has paid of it since. The rows carry
    /// his id when they have one and his name on the rows written before ids existed.
    static func shortageLeft(_ doc: BattalionData, officerID: String, name: String) -> Double {
        let mine = doc.shortages.filter {
            (!$0.officer.isEmpty && $0.officer == officerID) || ($0.officer.isEmpty && $0.from == name)
        }
        let total = mine.reduce(0.0) { $0 + $1.total }
        let got = mine.reduce(0.0) { sum, s in sum + s.got.reduce(0.0) { $0 + $1.v } }
        return rd(max(0, total - got))
    }

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }
}
