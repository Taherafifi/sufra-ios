import Foundation

/// كود الاسترجاع اللي مسؤول الكتيبة بيصدره: الشكل، والفحص قبل النداء، وترجمة رفض السيرفر.
///
/// الاسترجاع بالسؤال اتقفل (٢٠٢٦-١٢-١٨)، والكود ده هو الطريق: المسؤول بيصدره، والضابط بيدخله مرة
/// واحدة ويغيّر كلمة السر. الكود نفسه مش بيتخزن على السيرفر، بصمته بس.
enum RecoveryCode {
    static let length = 12
    static let minPassword = 8

    /// نفس قراءة أكواد الدعوات: أرقام عربية بتتحول، والشرطات والمسافات بتتشال، وحروف كبيرة.
    static func normalise(_ raw: String) -> String {
        InvitesEngine.normalise(raw)
    }

    /// اللي يمنع الضغط قبل ما نلمس السيرفر.
    static func problem(code: String, password: String, confirm: String) -> String? {
        let c = normalise(code)
        if c.isEmpty { return "اكتب الكود اللي خده من مسؤول الكتيبة." }
        if c.count != length {
            return "الكود " + String(length) + " حرف ورقم، والمكتوب " + String(c.count) + "."
        }
        if password.count < minPassword {
            return "كلمة السر الجديدة لازم " + String(minPassword) + " حروف على الأقل."
        }
        if password != confirm { return "كلمتين السر مش زي بعض." }
        return nil
    }

    /// رفض السيرفر بكوده، أو nil لو الكود مش معروف لنا.
    static func serverMessage(_ raw: String) -> String? {
        let known: [(String, String)] = [
            ("code_not_found", "الكود ده مش موجود. اتأكد منه، أو اطلب كود جديد من مسؤول الكتيبة."),
            ("code_used", "الكود ده اتستخدم قبل كده. كل كود بيدخل مرة واحدة."),
            ("code_expired", "الكود ده انتهت صلاحيته (ساعة واحدة). اطلب كود جديد."),
            ("code_burned", "الكود ده اتقفل بعد محاولات كتير. اطلب كود جديد."),
            ("too_many_tries", "جرّبت كتير. استنى ساعة وجرّب تاني."),
            ("password_too_short", "كلمة السر الجديدة قصيرة."),
            ("user_not_found", "الحساب مش موجود. كلّم مسؤول الكتيبة."),
            ("code_required", "اكتب الكود."),
            // ٢٩٢: العضوية مش نشطة، فالكود ما بيتقبلش
            ("member_discharged", "الحساب ده مش نشط (اتفصل). كلّم مسؤول الكتيبة."),
            ("member_not_found", "الحساب ده مش عضو في أي كتيبة. كلّم مسؤول الكتيبة.")
        ]
        for (code, sentence) in known where raw.contains(code) { return sentence }
        return nil
    }

    static let success = "كلمة السر اتغيرت. سجّل دخول بالإيميل وكلمة السر الجديدة."

    /// رد `redeem_recovery_code` بعد ٢٨٨: بقى **رد** `{ok, reason}` بدل ما يرمي استثناء.
    /// بيرجّع جملة الرفض، أو nil لو الرد معناه نجاح. رد مش JSON (نسخة سيرفر قديمة بترمي
    /// استثناء والـclient القديم كان بيقراها من الـcatch) = نجاح زي الأول.
    static func refusal(fromReply data: Data) -> String? {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let ok = obj["ok"] as? Bool, ok == false else { return nil }
        let reason = (obj["reason"] as? String) ?? ""
        return serverMessage(reason) ?? "مش عارفين نغيّر كلمة السر دلوقتي. جرّب تاني."
    }

    /// رفض الإصدار من جهة المسؤول.
    static func issueMessage(_ raw: String) -> String? {
        if raw.contains("not_manager") { return "إصدار الكود ده لمسؤول الكتيبة بس." }
        if raw.contains("not_in_battalion") { return "العضو ده مش في كتيبتك." }
        if raw.contains("not_authenticated") { return "سجّل دخول الأول." }
        return nil
    }

    /// السطر اللي بيتقال للمسؤول قبل ما يسلّم الكود.
    static func issueNote(_ name: String) -> String {
        "الكود ده بيتعرض مرة واحدة. ابعته لـ" + name + " بنفسك، وصلاحيته ساعة، وبيدخل مرة واحدة."
    }
}
