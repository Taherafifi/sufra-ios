import Foundation

/// تسليم الميس: العملية الوحيدة اللي بتنقل المسؤولية من صاحب الكتيبة للمستلم.
///
/// القاعدة اللي حسمها طاهر: التسليم فوري من غير قبول من المستلم، والمستلم لازم حسابه **نشط**،
/// والنواب الموجودين بيفضلوا نواب، والكل أو مفيش. عشان «الكل أو مفيش» تبقى ضمان مش نية، التسليم
/// **نداء واحد**: نقل الدور وحفظ المستند في نفس المعاملة على السيرفر (`hand_over`). لو كانوا نداءين،
/// دور اتنقل وفلوس ما اتنقلتش تبقى حالة ممكنة، ودي الحالة اللي البند موجود عشان يقفلها.
enum HandoverTransfer {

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
    static let doneNotice = "الميس اتسلّم، والمسؤولية بقت على اللي استلم. انت دلوقتي ضابط عادي، والنواب زي ما هما."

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

extension HandoverTransfer {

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

    /// The two kinds of handover the same word covers. §٧ «تسليم الميس» بينقل الميس، و§٢٧ «تسليم ميس»
    /// بينقل اللي في الإيد. **الاختيار بيتقال على الشاشة قبل الزرار**، مش بيتستنتج من الدور: صاحب
    /// الكتيبة اللي بيسلّم كاش مش بالضرورة بيسلّم الكتيبة، والفرق بين الاتنين مش حاجة يكتشفها بعدين.
    enum Kind: String, CaseIterable, Equatable {
        /// الميس بيتنقل، والمسؤولية تفضل مع اللي سلّم
        case cash
        /// الميس والمسؤولية مع بعض — من صاحب الكتيبة، وبتأكيد باسم المستلم
        case responsibility

        var title: String {
            switch self {
            case .cash: return "تسليم كاش"
            case .responsibility: return "تسليم المسؤولية"
            }
        }
    }

    /// الأدوار بعد التسليم، في مكان واحد: اللي سلّم يبقى **ضابط عادي**، والمستلم يبقى مسؤول
    /// الكتيبة، وأي حد تاني — النواب اللي كانوا قبل التسليم — زي ما هو. الدالة دي هي التعبير
    /// الوحيد عن القاعدة في التطبيق، والميجريشن بيعمل نفس الحاجة بالظبط، و`scope_check.py`
    /// بيقارن الاتنين. الجملة اللي على الشاشة بتتبني من نفس القاعدة.
    static func rolesAfter(_ roles: [String: String], caller: String, recipient: String) -> [String: String] {
        var after = roles
        after[caller] = Authority.officer
        after[recipient] = Authority.owner
        return after
    }

    /// The sentence that has to be read before the responsibility moves: the kind, who takes it, the
    /// money that moves with it, and what the man pressing the button becomes. `amount` arrives
    /// already written the way the screen writes money; `nil` means nobody typed it yet, and the
    /// sentence says so instead of assuming a number.
    static func confirmText(for kind: Kind, to name: String, amount: String? = nil) -> String {
        let money = "المبلغ اللي بيتسلّم: " + (amount ?? "لسه ما اتكتبش")
        switch kind {
        case .cash:
            return Kind.cash.title + ": الميس هيتنقل لـ " + name + "، " + money
                + "، والمسؤولية تفضل معاك."
        case .responsibility:
            return Kind.responsibility.title + ": هتسلّم الميس والمسؤولية لـ " + name + "، " + money
                + ". بعد التسليم انت تبقى ضابط عادي، و" + name + " يبقى مسؤول الكتيبة، والنواب زي ما هما."
                + " ده ما بيترجعش من الشاشة دي."
        }
    }

    /// The screen offers names from the battalion's roll, and a name is not an account. The
    /// responsibility moves only when the caller **chose** it, the recipient is an account that can
    /// hold it, and the caller is the owner. Anything else is the cash handover, and it says so
    /// instead of pretending.
    static func route(kind: Kind, callerRole: String?, recipientUserID: String?) -> Route {
        guard kind == .responsibility else { return .documentOnly(cashOnlyReason) }
        if !Authority.isOwner(callerRole) { return .documentOnly(notOwnerReason) }
        guard let recipientUserID, !recipientUserID.isEmpty else { return .documentOnly(noAccountReason) }
        return .transfer(recipient: recipientUserID)
    }

    static let cashOnlyReason = "التسليم ده سجّل حركة الميس بس. المسؤولية ما اتنقلتش." 
}
