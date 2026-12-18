import Foundation

/// Which account the document in hand belongs to (item 47).
///
/// A load can answer with a member row and no readable document, and a sign-out can happen between
/// two loads. The document the screens read has to belong to the account that just answered: the
/// one from before is another battalion's money drawn as this one's, which is worse than an empty
/// screen.
enum DocumentLoad {
    /// True only when the answer is for the same battalion the screens already hold.
    static func sameAccount(previous: String, next: String) -> Bool {
        !next.isEmpty && previous == next
    }
}
