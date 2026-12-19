import Foundation

/// أي نداء كتابة مسموح في بناء التحقق، وأي واحد مرفوض.
///
/// `Config.mayWrite` كانت بتحمي مستند الكتيبة (`save_data_v2`) بس. باقي المسارات — الشات، طلبات
/// السداد، الدعوات، فصل الأعضاء، أكواد الأدمن — كانت بتعدّي من غير أي فحص، فبناء للقراءة بس كان
/// بيكتب على الكتيبة الحقيقية من أبواب تانية.
///
/// المسموح في بناء القراءة: القراءة، وكل نداء بيخص صاحب الحساب نفسه (الانضمام لكتيبة، تسجيل كتيبة
/// جديدة، سؤال الأمان، حذف الحساب). أي حاجة بتغيّر مستند الكتيبة أو عضويتها أو فلوسها: مرفوضة.
///
/// ده الحارس اللي في التطبيق. الحارس اللي على السيرفر (رفض فعلي مش إخفاء) لسه محتاج قرار، لأن
/// السيرفر مش عارف إن النداء جاي من بناء تحقق.
enum WriteGate {

    /// النداءات اللي بتخص صاحب الحساب، مش الكتيبة. لازم تشتغل على أي بناء.
    static let accountLevel: Set<String> = [
        "join_with_code", "register_battalion", "set_security_key", "delete_my_account",
        "redeem_recovery_code"
    ]

    /// نداءات POST بتقرا بس. إغلاقها في بناء القراءة بيقفل شاشات من غير سبب.
    static let readOnly: Set<String> = [
        "recover_key", "code_kind", "is_admin", "get_payment_proof",
        "admin_codes", "admin_battalions", "mentions_count",
        // التصدير قراءة: بيرجّع بيانات صاحب الحساب، ومابيكتبش حاجة. من غيرهم، عضو مفصول في بناء
        // للقراءة بس ما يقدرش ينزّل بياناته.
        "my_export", "my_export_battalions"
    ]

    static func rpcName(_ path: String) -> String? {
        let prefix = "/rest/v1/rpc/"
        guard path.hasPrefix(prefix) else { return nil }
        let rest = path.dropFirst(prefix.count)
        return rest.split(separator: "?").first.map(String.init)
    }

    static func isAccountLevel(_ path: String) -> Bool {
        guard let name = rpcName(path) else { return false }
        return accountLevel.contains(name)
    }

    /// القراءة دايمًا مسموحة، و`/auth/v1/` دايمًا مسموح (دخول وتغيير إيميل، مش كتابة على الكتيبة).
    static func allows(path: String, method: String, mayWrite: Bool) -> Bool {
        if mayWrite { return true }
        let m = method.uppercased()
        if m == "GET" || m == "HEAD" { return true }
        if path.hasPrefix("/auth/v1/") { return true }
        if isAccountLevel(path) { return true }
        if let name = rpcName(path), readOnly.contains(name) { return true }
        return false
    }
}
