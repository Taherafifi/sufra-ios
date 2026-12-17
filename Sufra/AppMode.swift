import Foundation

/// طريقة العرض: the full app, or the six destinations the web's «الوضع المبسّط» leaves —
/// الرئيسية، الوجبة، المشتريات، الحساب، التحصيل، المزيد. The choice is a preference of this phone,
/// not of the battalion: it is kept in UserDefaults and never written to the document, so one
/// manager turning it on changes nothing for anybody else.
enum AppMode {

    /// Where the choice is kept on this phone.
    static let storeKey = "sufra.simpleMode"

    /// Whether the simple layout is on.
    static func simple(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storeKey)
    }

    /// Turning it on or off. The screens watch the same key with @AppStorage, so they redraw the
    /// moment it is written.
    static func setSimple(_ on: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(on, forKey: storeKey)
    }

    /// The rows المزيد keeps in the simple layout. الحساب and التحصيل are the two that lost their
    /// tab, and الإعدادات is the only way back to the full app, so it cannot be one of the hidden
    /// ones.
    static let simpleMore = ["more.accounts", "more.collection", "more.settings"]

    /// Whether a row in المزيد is shown. The full app shows every row; the simple one shows the
    /// three above and hides the rest, which is what the web's short nav order does.
    static func showsMoreRow(id: String, simple: Bool) -> Bool {
        if !simple { return true }
        return simpleMore.contains(id)
    }

    /// The line under the switch, saying what is on screen now.
    static func summary(simple: Bool) -> String {
        if simple {
            return "الوضع المبسّط شغال: الرئيسية والوجبات والمشتريات والمزيد، وجوّه المزيد: الحساب والتحصيل والإعدادات."
        }
        return "الوضع الكامل: كل الشاشات ظاهرة."
    }
}
