import Foundation

/// حذف الحساب: the web app's own account deletion (App Store 5.1.1(v)). It asks for the word «حذف»
/// first, and the server refuses while he is the owner of a battalion that still has members —
/// somebody else has to take it on, or the members be removed, before the account can go.
enum AccountDeletion {

    static let word = "حذف"
    static let ask = "اكتب كلمة «حذف» عشان نأكد حذف حسابك نهائيًا. الحذف مش بيرجع."
    static let refused = "ما اتحذفش"
    static let ownerRefusal = "أنت مسؤول كتيبة فيها أعضاء. انقل المسؤولية لحد تاني أو افصل الأعضاء، وبعدها احذف حسابك."

    /// Who cannot walk away yet: a manager who is the last manager in his battalion.
    ///
    /// Not "the owner with members". A battalion with an owner and a deputy can lose either of them,
    /// and a deputy on his own is as stuck as an owner on his own. The count is of manager rows, so a
    /// battalion of seven officers and one owner does not hold the owner back.
    ///
    /// A count that has not been read (nil) does not block here: the server has the last word and
    /// refuses with its own code, which `deleteAccount` shows in Arabic.
    static func blocked(role: String?, managersInBattalion: Int?) -> String? {
        Authority.accountDeletionProblem(role: role, managersInBattalion: managersInBattalion)
    }

    /// Said when the server refuses the deletion because he is the last manager.
    static let lastManagerRefusal = Authority.lastManagerRefusal

    /// Why the deletion cannot go ahead yet, or nil when the typed word is right.
    static func problem(typed: String) -> String? {
        typed.trimmingCharacters(in: .whitespacesAndNewlines) == word ? nil : refused
    }
}
