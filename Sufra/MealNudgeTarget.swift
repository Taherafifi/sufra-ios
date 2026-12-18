import Foundation

/// What the «سجّل …» card on الرئيسية says, and the meal type the form it opens starts on.
///
/// Both come from one value on purpose. The card read «سجّل فطار» and the button opened a form
/// already set to غداء, because the button carried no type at all and the form kept its own default
/// (١٥٦). One target for the words and the form means they cannot disagree again.
enum MealNudgeTarget {

    struct Target: Equatable {
        /// b, l or d — the type the form opens on
        let type: String
        let title: String
        let button: String
    }

    /// The card for the first meal of today that is not written down yet, or nil when they all are.
    static func target(open: String?) -> Target? {
        guard let open, !open.isEmpty else { return nil }
        let label = MealEngine.typeLabel(open)
        return Target(type: open,
                      title: label + " النهاردة لسه ما اتسجلش",
                      button: "سجّل " + label)
    }
}
