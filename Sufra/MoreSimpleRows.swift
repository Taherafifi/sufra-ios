import Foundation

/// The screens المزيد keeps when طريقة العرض is the simple one.
///
/// The list is here, next to the route enum, so what the simple layout must keep is one readable
/// rule instead of four calls inside a view body: حسابي is on it because signing out lives there, and
/// the simple layout used to drop it, leaving no way out of the account except switching layouts
/// first (١٩٣).
enum MoreSimpleRows {
    static let required: [MoreRoute] = [.accounts, .collection, .settings, .account]
}
