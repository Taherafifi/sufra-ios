import Foundation

/// حذف الحساب: the web app's own account deletion (App Store 5.1.1(v)). It asks for the word «حذف»
/// first, and the server refuses while he is the owner of a battalion that still has members —
/// somebody else has to take it on, or the members be removed, before the account can go.
enum AccountDeletion {

    static let word = "حذف"
    static let ask = "اكتب كلمة «حذف» عشان نأكد حذف حسابك نهائيًا. الحذف مش بيرجع."
    static let refused = "ما اتحذفش"
    static let ownerRefusal = "أنت مسؤول كتيبة فيها أعضاء. انقل المسؤولية لحد تاني أو افصل الأعضاء، وبعدها احذف حسابك."

    /// The server's other refusal: the account cannot go while money is still on it. The key comes
    /// back with the balance after a colon (`balance_not_zero:12.50`), and the figure is read, not
    /// printed: it goes through `NumberText.plain`, the same formatter `Theme.number` uses, and
    /// neither sentence carries a minus sign.
    ///
    /// Which way round the sign is is the app's own convention, not a guess: `CollectionView` reads
    /// a positive standing as «عليه» and a negative one as «له» (CollectionView.swift:310), so a
    /// positive balance is money he owes and a negative one is money owed to him.
    ///
    /// A zero balance is not a refusal - nothing is on the account - so it reads as no answer and
    /// the caller keeps the server's own text.
    static func balanceRefusal(in message: String) -> String? {
        guard let key = message.range(of: "balance_not_zero") else { return nil }
        let tail = message[key.upperBound...].drop(while: { $0 == ":" || $0 == " " || $0 == "\"" })
        let digits = tail.prefix(while: { $0.isNumber || $0 == "." || $0 == "-" || $0 == "," })
        guard let amount = Double(digits.replacingOccurrences(of: ",", with: "")), amount != 0 else {
            return nil
        }
        let figure = NumberText.plain(abs(amount))
        return amount > 0
            ? "عليك \(figure) جنيه، سدّدها الأول، وبعدها تقدر تحذف حسابك"
            : "ليك \(figure) جنيه، استردها الأول، وبعدها تقدر تحذف حسابك"
    }

    /// Why the deletion cannot go ahead yet, or nil when the typed word is right.
    static func problem(typed: String) -> String? {
        typed.trimmingCharacters(in: .whitespacesAndNewlines) == word ? nil : refused
    }
}
