import Foundation

/// حذف الحساب: the web app's own account deletion (App Store 5.1.1(v)). It asks for the word «حذف»
/// first, and the server refuses while he is the owner of a battalion that still has members —
/// somebody else has to take it on, or the members be removed, before the account can go.
enum AccountDeletion {

    static let word = "حذف"
    static let ask = "اكتب كلمة «حذف» عشان نأكد حذف حسابك نهائيًا. الحذف مش بيرجع."
    static let refused = "ما اتحذفش"
    /// Said when the account is really gone, and the app found out by asking rather than by getting
    /// an answer it could read. The reply to a deletion can be lost after the deletion landed.
    static let deleted = "الحساب اتحذف، ومفيش أي بيانات كتيبة على الجهاز."
    static let ownerRefusal = "أنت مسؤول كتيبة فيها أعضاء. انقل المسؤولية لحد تاني أو افصل الأعضاء، وبعدها احذف حسابك."

    /// Who cannot walk away yet: the owner of a battalion that still has other members. The count is
    /// the members table — the accounts that are actually in the battalion — and not the officers on
    /// the roll: a battalion can hold one officer and three accounts, and three officers and one.
    /// The owner's own row is one of them, so "other members" is more than one.
    static func ownerBlocked(role: String, memberCount: Int) -> Bool {
        role == "owner" && memberCount > 1
    }

    /// Why the deletion cannot go ahead yet, or nil when the typed word is right.
    static func problem(typed: String) -> String? {
        typed.trimmingCharacters(in: .whitespacesAndNewlines) == word ? nil : refused
    }
}
