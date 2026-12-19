import Foundation

/// What a button that cannot act says, or nil when it can.
///
/// Five buttons returned in silence when their guard failed — «سجّل العجز» in التقفيل، «سدّد» in
/// حساب الأشخاص، «أضف» in بداية الحساب، «سجّل» in الجدول، و«أضف» في رصيد البداية: nothing written,
/// nothing said, so the button read as broken (١٦٦ — «النثريات» is the screen that already answers).
/// One rule for all five: the button is disabled and the line under it says what is missing.
enum ActionReply {

    /// The first thing the action is still missing, in the order the form reads.
    static func blocked(_ needs: [(value: String, reason: String)]) -> String? {
        for need in needs where need.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return need.reason
        }
        return nil
    }

    /// The same for a figure that has to be above zero.
    static func blocked(amount: Double, reason: String) -> String? {
        amount > 0.005 ? nil : reason
    }

    /// The same for a figure that has to be at least this much (a difference worth recording).
    static func blocked(amount: Double, below least: Double, reason: String) -> String? {
        abs(amount) >= least ? nil : reason
    }
}
