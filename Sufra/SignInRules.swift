import Foundation

/// قواعد شاشة الدخول اللي مش محتاجة سيرفر.
enum SignInRules {

    /// «نسيت كلمة السر؟» ما بيتفتحش والخانة فاضية: نداء على إيميل فاضي مش محاولة، والرد الوحيد
    /// اللي بيرجع منه «اكتب الإيميل الأول» يعني الزرار كان بيوعد بشيء وهو مش فاتح.
    static func resetReady(_ email: String) -> Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
