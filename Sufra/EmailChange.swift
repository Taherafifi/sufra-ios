import Foundation

/// تغيير إيميل الدخول: اللي بيحصل للجلسة بعده.
enum EmailChange {

    /// الجلسة اللي ما عاشتش التغيير مش جلسة: ما تتخزنش، وما تتكتبش في الكيتشين. الميتة اللي بتفضل
    /// هناك بتفشل في كل نداء بعدها لحد ما تتمسح.
    enum SessionAfter: Equatable {
        case keep
        case clear
    }

    static func sessionAfter(alive: Bool) -> SessionAfter {
        alive ? .keep : .clear
    }

    /// نهاية المحاولة، ومعاها إيه اللي بيتقال له. النجاح ما بيتقريش من أول كلمة في جملة عربية: قبل
    /// كده الشاشة كانت بتعدّل النص اللي بيتقال وتشوف بيبدأ بـ«تم.» ولا لأ، فأي تعديل في صياغة الرسالة
    /// كان بيقلب النجاح فشل من غير ما حد يلمس المنطق.
    enum Outcome: Equatable {
        case changed(String)
        case changedSessionEnded(String)
        case pending(String)
        case refused(String)

        /// الإيميل بقى الجديد فعلاً. الانتظار مش نجاح، والرفض مش نجاح.
        var isSuccess: Bool {
            switch self {
            case .changed, .changedSessionEnded: return true
            case .pending, .refused: return false
            }
        }

        var message: String {
            switch self {
            case .changed(let email):
                return "تم. الإيميل بقى " + email + "، وهو اللي هتدخل بيه من دلوقتي."
            case .changedSessionEnded(let email):
                return "الإيميل اتغيّر لـ " + email
                    + "، بس الجلسة انتهت مع التغيير. سجّل الدخول تاني بالإيميل الجديد."
            case .pending(let email):
                return "بعتنالك رسالة تأكيد على " + email
                    + ". افتحها وكمّل، وبعدها هتدخل بالإيميل الجديد."
            case .refused(let why):
                return why
            }
        }
    }

    /// الترتيب زي ما السيرفر بيرجّع: طلب تأكيد معلّق قبل التغيير، والتغيير قبل «ما غيّرش».
    static func outcome(changed: Bool, pending: Bool, alive: Bool, wanted: String) -> Outcome {
        if pending { return .pending(wanted) }
        if !changed { return .refused(notChanged) }
        return sessionAfter(alive: alive) == .keep ? .changed(wanted) : .changedSessionEnded(wanted)
    }

    /// السيرفر ردّ إنه ما غيّرش، ومفيش رسالة أدق معاه.
    static let notChanged = "السيرفر ما غيّرش الإيميل. جرّب تاني، ولو فضل كده كلّم المسؤول."
}
