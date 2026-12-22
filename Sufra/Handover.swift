import Foundation

/// تسليم الميس: العملية اللي بتنقل المسؤولية من صاحب الكتيبة للمستلم.
///
/// القاعدة اللي حسمها طاهر: التسليم فوري من غير قبول من المستلم، والمستلم لازم حسابه **نشط**،
/// والنواب الموجودين بيفضلوا نواب، والكل أو مفيش.
///
/// **التسليم نداءين بالترتيب**، على جسم `hand_over` الساري في
/// `supabase/migrations/2026-12-22_hand_over_roles_only.sql`:
/// (١) `push` بيكتب المستند بالختم والحرّاس وتحقق النسخة — الـRPC مابيكتبش المستند خلاص
/// (`p_data` معامل مهمَل)، فلو ما اتكتبش من هنا ما بيتكتبش خالص.
/// (٢) `hand_over` بينقل الدور بس، و`p_base` بيرجّع تعارض النسخة **قبل** ما الدور يتحرك.
/// يعني رفض الـRPC بيسيب المستند **مكتوب** والدور **في مكانه** — وكل جمل رفضه بتقول كده
/// (`savedNotMoved`)، لأن الحفظ سبقها.
enum HandoverTransfer {

    /// أكواد الرفض اللي السيرفر بيرجّعها. متكررة بالحرف في
    /// `supabase/migrations/2026-12-22_hand_over_roles_only.sql` (المصدر الساري — القديم
    /// `2026-12-19_hand_over.sql` متجاوَز)؛ أي تغيير في واحد لازم يتغيّر في التاني، وإلا الرفض
    /// هيوصل بالإنجليزي.
    enum Refusal: String, CaseIterable {
        case notSignedIn = "hand_over_not_signed_in"
        case selfTarget = "hand_over_self"
        case recipientMissing = "hand_over_recipient_missing"
        case recipientInactive = "hand_over_recipient_inactive"
        case callerNotOwner = "hand_over_caller_not_owner"
        case callerInactive = "hand_over_caller_inactive"
        case callerAmbiguous = "hand_over_caller_ambiguous"
    }

    /// المفاتيح اللي بتبعت. مفيش مفتاح للدور: الدور بيتنقل جوّه النداء، مش بإشارة من التطبيق.
    /// `p_data` بيفضل في التوقيع ومابيتقراش عند السيرفر — المستند بيتكتب من `push` قبله.
    static let keys: Set<String> = ["p_to", "p_base", "p_data"]

    static func payload(to userID: String, base: Int, data: [String: Any]) -> [String: Any] {
        ["p_to": userID, "p_base": base, "p_data": data]
    }

    static let selfTargetMessage = "مش ممكن تسلّم الميس لنفسك. اختار حد تاني."
    static let recipientMissingMessage = "الحساب اللي اخترته مش في الكتيبة. التسليم بيكون لحساب موجود فيها."
    /// قرار طاهر (٢٠ ديسمبر): اللي سلّم ضابط عادي بشاشاته، مش نائب — والجملة بتقول كده، وبتقول
    /// كمان إن النواب الموجودين ما اتلمسوش.
    static let doneNotice = "الميس اتسلّم، والمسؤولية بقت على اللي استلم. انت دلوقتي ضابط عادي، والنواب زي ما هما."

    static let staleMessage = "حد تاني عدّل المستند قبل التسليم، فمفيش حاجة اتغيّرت. "
        + "حمّل الجديد وبصّ عليه، وبعدين سلّم."

    /// الحقيقة اللي بعد **أي** رفض من السيرفر: `push` خلص وكتب المستند، والـRPC ما نقلش الدور.
    /// كل كود من التمانية بيطلع في اللحظة دي، فكل جملة لازم تقولها — مش `version_conflict` بس.
    static let savedNotMoved = "المستند اتسجل، والدور ما اتنقلش."

    /// اللي يعمله بعد الرفض.
    static let afterSaveStep = "بصّ على اللي اتغير في المستند، وجرّب التسليم تاني."

    /// سبب تعارض النسخة في مسار التسليم: الحفظ سبق، فالرفض بعد الحفظ.
    static let staleRoleReason = "حد تاني عدّل بعد الحفظ وقبل نقل الدور."

    /// جملة الرفض **بعد** الحفظ: السبب الأول، وبعده الحقيقة، وبعدها الخطوة.
    static func afterSave(_ reason: String) -> String {
        reason + " " + savedNotMoved + " " + afterSaveStep
    }

    /// تعارض النسخة بعد الحفظ — جملته كاملة وجاهزة.
    static var roleNotMovedMessage: String { afterSave(staleRoleReason) }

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
        case .notSignedIn:
            return "مش مسجّل دخول، فمفيش تسليم. سجّل دخول تاني وجرّب."
        case .selfTarget:
            return selfTargetMessage
        case .recipientMissing:
            return recipientMissingMessage
        case .recipientInactive:
            return "الحساب ده مش نشط — يا إما اتفصل من الكتيبة يا إما لسه ما انضمّش. "
                + "التسليم بيكون لحساب نشط بس."
        case .callerNotOwner:
            return "التسليم من صاحب الكتيبة بس. النائب بيفصل ويشيل، بس ما بيسلّمش الكتيبة."
        case .callerInactive:
            return "حسابك مش نشط، فمش ممكن تسلّم الكتيبة. كلّم مسؤول الميس يتأكد من حالة حسابك."
        case .callerAmbiguous:
            return "حسابك صاحب أكتر من كتيبة، والتسليم من هنا مابيحددش أنهي واحدة. "
                + "لازم الكتيبة تتحدد الأول قبل التسليم."
        }
    }

    /// جملة الرفض اللي وصلت من السيرفر، أو nil لو النص مش رفض تسليم — وساعتها اللي بينده بيستخدم
    /// جملته هو، فمفيش رفض بيتترجم بالغلط.
    /// **كل** جملة من هنا بتيجي بعد الحفظ، فكلها بتقول الحقيقة: المستند اتسجل والدور ما اتنقلش.
    static func refusalMessage(_ text: String) -> String? {
        for refusal in Refusal.allCases where text.contains(refusal.rawValue) {
            return afterSave(message(for: refusal))
        }
        if text.contains("version_conflict") || text.contains("PT409")
            || text.contains("stale_version") {
            return roleNotMovedMessage
        }
        return nil
    }
}

extension HandoverTransfer {

    /// الخطوات اللي التسليم بيمشي عليها — **نداءين بالترتيب**، على جسم `hand_over` الجديد:
    ///
    /// (١) `push` بيكتب المستند بالختم والحرّاس وتحقق النسخة — الـRPC مابيكتبش المستند خلاص
    /// (`p_data` بقى معامل مهمَل)، فلو المستند ما اتكتبش من هنا ما بيتكتبش خالص.
    /// (٢) `hand_over` بينقل الدور بس، و`p_base` بيرجّع `version_conflict` **قبل** ما الدور يتحرك.
    ///
    /// يعني لو الـRPC اترفض: المستند **مكتوب** والدور **ما اتنقلش** — والجملة بتقول كده بالحرف،
    /// مش «مفيش حاجة اتغيّرت» زي ما كانت مع الجسم القديم. الحالات اللي مش نقل مسؤولية بتقف عند
    /// كتابة المستند.
    enum Step: Equatable {
        case writeDocument
        case moveRole
    }

    static func steps(_ route: Route) -> [Step] {
        switch route {
        case .documentOnly: return [.writeDocument]
        case .transfer: return [.writeDocument, .moveRole]
        }
    }

    /// What a handover on the screen actually does.
    enum Route: Equatable {
        /// the responsibility moves with the money, in one call
        case transfer(recipient: String)
        /// the money moves and is recorded, and nothing else: the caller is not the owner, or the
        /// recipient has no account in the battalion to take it
        case documentOnly(String)
    }

    static let notOwnerReason = "التسليم ده بيسجّل حركة الكاش بس. نقل المسؤولية بيتعمل من صاحب الكتيبة."
    static let noAccountReason = "المستلم مش حسابه في الكتيبة، فالمسؤولية ما بتتنقلش. التسليم ده حركة كاش بس."

    /// The screen offers names from the battalion's roll, and a name is not an account. The
    /// responsibility moves only when the recipient is an account that can hold it, and the caller
    /// is the owner; anything else is the cash handover it always was, and it says so instead of
    /// pretending.
    static func route(callerRole: String?, recipientUserID: String?) -> Route {
        if !Authority.isOwner(callerRole) { return .documentOnly(notOwnerReason) }
        guard let recipientUserID, !recipientUserID.isEmpty else { return .documentOnly(noAccountReason) }
        return .transfer(recipient: recipientUserID)
    }
}
