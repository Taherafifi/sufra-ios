import Foundation

/// تسليم الميس: العملية الوحيدة اللي بتنقل المسؤولية من صاحب الكتيبة للمستلم.
///
/// القاعدة اللي حسمها طاهر: التسليم فوري من غير قبول من المستلم، والمستلم لازم حسابه **نشط**،
/// والنواب الموجودين بيفضلوا نواب، والكل أو مفيش. عشان «الكل أو مفيش» تبقى ضمان مش نية، التسليم
/// **نداء واحد**: نقل الدور وحفظ المستند في نفس المعاملة على السيرفر (`hand_over`). لو كانوا نداءين،
/// دور اتنقل وفلوس ما اتنقلتش تبقى حالة ممكنة، ودي الحالة اللي البند موجود عشان يقفلها.
enum Handover {

    /// أكواد الرفض اللي السيرفر بيرجّعها. متكررة بالحرف في `supabase/migrations/2026-12-19_hand_over.sql`؛
    /// أي تغيير في واحد لازم يتغيّر في التاني، وإلا الرفض هيوصل بالإنجليزي.
    enum Refusal: String, CaseIterable {
        case selfTarget = "hand_over_self"
        case recipientMissing = "hand_over_recipient_missing"
        case recipientInactive = "hand_over_recipient_inactive"
        case callerNotOwner = "hand_over_caller_not_owner"
    }

    /// المفاتيح اللي بتبعت. مفيش مفتاح للدور: الدور بيتنقل جوّه النداء، مش بإشارة من التطبيق.
    static let keys: Set<String> = ["p_to", "p_base", "p_data"]

    static func payload(to userID: String, base: Int, data: [String: Any]) -> [String: Any] {
        ["p_to": userID, "p_base": base, "p_data": data]
    }

    static let selfTargetMessage = "مش ممكن تسلّم الميس لنفسك. اختار حد تاني."
    static let recipientMissingMessage = "الحساب اللي اخترته مش في الكتيبة. التسليم بيكون لحساب موجود فيها."
    static let staleMessage = "حد تاني عدّل المستند قبل التسليم، فمفيش حاجة اتغيّرت. "
        + "حمّل الجديد وبصّ عليه، وبعدين سلّم."

    /// اللي التطبيق يقدر يرفضه **قبل** ما يبعت. نشاط الحساب مش هنا عن قصد: قايمة الأعضاء اللي
    /// التطبيق بيقراها مابترجّعش `status`، والفحص بتاعه على السيرفر. الحارس على السيرفر مش نسخة من
    /// التطبيق، والتطبيق ما بيدّعيش إنه بيفحصه.
    static func recipientProblem(userID: String, me: String?, inBattalion: Bool) -> String? {
        if let me, userID == me { return selfTargetMessage }
        if !inBattalion { return recipientMissingMessage }
        return nil
    }

    static func message(for refusal: Refusal) -> String {
        switch refusal {
        case .selfTarget:
            return selfTargetMessage
        case .recipientMissing:
            return recipientMissingMessage
        case .recipientInactive:
            return "الحساب ده مش نشط — يا إما اتفصل من الكتيبة يا إما لسه ما انضمّش. "
                + "التسليم بيكون لحساب نشط بس."
        case .callerNotOwner:
            return "التسليم من صاحب الكتيبة بس. النائب بيفصل ويشيل، بس ما بيسلّمش الكتيبة."
        }
    }

    /// جملة الرفض اللي وصلت من السيرفر، أو nil لو النص مش رفض تسليم — وساعتها اللي بينده بيستخدم
    /// جملته هو، فمفيش رفض بيتترجم بالغلط.
    static func refusalMessage(_ text: String) -> String? {
        for refusal in Refusal.allCases where text.contains(refusal.rawValue) {
            return message(for: refusal)
        }
        if text.contains("version_conflict") || text.contains("PT409")
            || text.contains("stale_version") {
            return staleMessage
        }
        return nil
    }
}
