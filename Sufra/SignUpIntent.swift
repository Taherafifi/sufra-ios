import Foundation

/// اللي بيفضل معلّق بعد ما الحساب بيتعمل وقبل ما يتأكد الإيميل: الكود، والمسار (كتيبة جديدة ولا
/// انضمام)، والإيميل. قبل كده الشاشة كانت بتقول «افتح الرسالة وارجع سجّل دخول»، والكود بيضيع مع
/// إغلاق التطبيق، والضابط بيرجع على شاشة دخول مالهاش خانة كود.
///
/// الربط نفسه بيحصل في القاعدة (تريجر بيقرا `batt_code` من ميتاداتا الحساب وقت الإنشاء)، وده مش
/// في التطبيق: لو التريجر ما اشتغلش، ده عيب قاعدة مش شاشة، ومتسجل كجزء موثّق مش منفّذ.
enum SignUpIntent {
    static let key = "sufra.signup.pending"

    struct Pending: Codable, Equatable {
        /// الكود زي ما اتطبع (حروف كبيرة من غير شرطات)
        var code: String
        /// newBattalion أو join
        var mode: String
        var email: String
    }

    static func save(_ pending: Pending, _ defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(pending) else { return }
        defaults.set(data, forKey: key)
    }

    static func load(_ defaults: UserDefaults = .standard) -> Pending? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Pending.self, from: data)
    }

    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }

    /// السطر اللي بيتقال له لما يرجع: الكود اللي لسه معلّق، وإنه يكمّل بيه بدل ما يدوّر عليه.
    static func resumeNote(_ pending: Pending) -> String {
        "الحساب " + pending.email + " مستني تأكيد الإيميل. الكود " + InvitesEngine.display(pending.code)
            + " لسه ما اتستخدمش — كمّله بعد ما تأكّد."
    }
}
