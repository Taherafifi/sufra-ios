import Foundation

/// رصيد البداية: the rules the screen asks before it lets the opening be fixed.
///
/// When the opening may be fixed: once, before the books have moved, and only when the drawer
/// and the closing equation already agree. A negative opening is refused outright — the box
/// cannot start holding less than nothing.
enum OpeningRules {
    static func canFix(cash: Double, gap: Double, locked: Bool) -> Bool {
        !locked && cash >= 0 && abs(gap) < 0.5
    }

    static func reason(cash: Double, gap: Double, locked: Bool) -> String {
        if locked { return "البداية اتقفلت بعد أول حركة، والخانات للعرض بس." }
        if cash < 0 { return "الكاش ما ينفعش يبدأ بالسالب." }
        if abs(gap) >= 0.5 { return "الطرفين لسه مش متساويين بفرق \(NumberText.plain(abs(gap))) جنيه." }
        return ""
    }
}
