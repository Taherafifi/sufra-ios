import Foundation

/// What save_data_v2 says when it refuses the document, by its own code. The function is the only
/// writer, and it answers with a reason: a reason that reaches his screen raw is a screen that failed
/// in a language he does not read, or said nothing at all and left him to guess.
enum SaveRefusal {

    /// Somebody else wrote the document after this app read it: PT409 / version_conflict.
    static func isStale(code: String?, reason: String) -> Bool {
        if code == "PT409" { return true }
        let text = reason.lowercased()
        return text.contains("version_conflict") || text.contains("stale_version")
    }

    static func message(code: String?, reason: String, fallback: String) -> String {
        if isStale(code: code, reason: reason) {
            return "حد تاني عدّل بيانات الكتيبة بعد ما فتحتها، فمش هكتب فوق شغله. "
                + "دوس «حمّل الجديد» وشوف اللي اتغير، وبعدها جرّب تاني."
        }
        // PT403 / forbidden: the caller is not a manager of this battalion
        if code == "PT403" || reason == "forbidden" {
            return "الحساب ده مش مسؤول الكتيبة دي، فمش مسموح له يعدّل بياناتها. "
                + "سجّل دخول بحساب المسؤول."
        }
        // P0001 / not_found: there is no battalion_data row for this battalion
        if reason == "not_found" {
            return "مفيش مستند محفوظ للكتيبة دي على السيرفر، فمفيش حاجة أعدّلها. "
                + "لو الكتيبة جديدة، افتحها من حساب المسؤول الأول."
        }
        // حارس الشهر المقفول على السيرفر (باب ٢): نفس جملة الحارس اللي في التطبيق، مش نص السيرفر
        if code == "closed_month_readonly" || reason == "closed_month_readonly" {
            return MonthCloseGate.readOnlyNote
        }
        // حارس التصحيح على السيرفر (باب ٢): السطر الموسوم في شهر مقفول لازم يكون عكسي مسوّغ
        if code == "closed_month_correction_refused" || reason == "closed_month_correction_refused" {
            return "الشهر المقفول بيتصلح بسطر عكسي بس: مبلغ بالسالب بيرجّع تصحيح موجود على نفس الشخص "
                + "بنفس المبلغ، والسبب مكتوب. السطر ده ما اتحفظش."
        }
        // حارس الرصيد الافتتاحي على السيرفر (باب ٤): بعد أول حركة أو أول تصحيح، التعديل المباشر مرفوض
        if code == "opening_balance_locked" || reason == "opening_balance_locked" {
            return "الرصيد الافتتاحي مقفول بعد ما الحساب فتح. التعديل بيتم من «صحّح الأرصدة الافتتاحية»: "
                + "بسبب مكتوب، والسطر بيتسجل في السجل. الحفظ العادي ما بيمشيش على الأرقام دي."
        }
        if code == "opening_correction_invalid" || reason == "opening_correction_invalid" {
            return "التصحيح ما اتسجلش: السيرفر محتاج سبب مكتوب (١٠ حروف على الأقل) وسطر سجل مطابق "
                + "للقيم اللي شافها. جرّب تاني من شاشة التصحيح."
        }
        if code == "reason_required" || reason == "reason_required" {
            return "التصحيح محتاج سبب مكتوب — ١٠ حروف على الأقل — قبل ما يتسجل."
        }
        if code == "confirmation_required" || reason == "confirmation_required" {
            return "التصحيح محتاج تأكيد صريح قبل ما يتسجل."
        }
        if code == "bad_changes" || reason == "bad_changes" {
            return "التصحيح بيتكتب في الأرصدة الافتتاحية بس. اللي طلبت تعديله مش منها، فما اتسجلش حاجة."
        }
        if code == "nothing_to_change" || reason == "nothing_to_change" {
            return "الرقم اللي كتبته هو نفسه الموجود، فمفيش حاجة تتسجل."
        }
        if reason == "too_large" {
            return "المستند كبير أكتر من الحد اللي السيرفر بيقبله، فما اتحفظش. "
                + "قلّل الصور المرفوعة مع الحركات وجرّب تاني."
        }
        if reason.lowercased().contains("permission denied")
            || reason.lowercased().contains("row-level security") {
            return "مش مسموح للجهاز ده يكتب في الكتيبة. اتأكد إنك مسؤول الكتيبة، "
                + "أو سجّل خروج ودخول تاني."
        }
        if reason.lowercased().contains("jwt") || reason.lowercased().contains("token is expired") {
            return "الجلسة خلصت. سجّل دخول تاني، واللي كتبته هتلاقيه زي ما هو."
        }
        if reason.lowercased().contains("timeout") || reason.lowercased().contains("timed out") {
            return "السيرفر ما ردّش في الوقت. المستند ما اتسجلش — جرّب تاني."
        }
        // anything else is the sentence the app already built from the server's own answer: better a
        // rough answer than a silent one
        return fallback
    }
}

/// `staleVersion` كقيمة واحدة: متى يتفتح بانر «فيه تعديل جديد من حد تاني» ومتى يتقفل.
///
/// العيب اللي بتصلحه: العلم كان بيتفتح من مسار الحفظ (`save_data_v2`) بس، ويتقفل من زرار
/// «حمّل الجديد» بس. يعني (١) رفض التسليم (`hand_over`) بنفس `version_conflict` كان بيعرض جملة
/// «دوس حمّل الجديد» من غير الزرار، و(٢) أي تحميل ناجح للمستند من مسار تاني كان بيسيب البانر
/// مفتوح وهو بيطلب تحميل مستند موجود في الإيد أصلًا.
struct StaleVersion: Equatable {
    private(set) var isStale = false

    /// رفض من أي كاتب: `save_data_v2` أو `hand_over`. نفس الكود ونفس السبب، نفس النتيجة.
    ///
    /// الرفض اللي **مش** تعارض نسخة مابينزّلش علم مفتوح: رفض تاني مش دليل إن المستند بقى حديث،
    /// والبانر بيفضل لحد تحميل ناجح — مش لحد أول رفض تاني (`#u1423j` بند ٣).
    mutating func refused(code: String?, reason: String) {
        if SaveRefusal.isStale(code: code, reason: reason) { isStale = true }
    }

    /// المستند نزل: اللي كان قديم بقى هو المستند اللي في الإيد، فالبانر يقفل.
    mutating func loaded() { isStale = false }
}

