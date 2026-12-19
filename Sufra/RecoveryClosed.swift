import Foundation

/// الرسايل اللي بقت من السيرفر بعد ما الاسترجاع بالسؤال اتقفل (٢٠٢٦-١٢-١٨).
///
/// الخادم بيرفض `recover_key` و`set_security_key` بـ`question_recovery_closed`، وده كود إنجليزي مش
/// جملة تقال لضابط. المكان ده بيترجمه، والاختبار بيحرس إن الكود المعروف ليه جملة، وإن الكود اللي
/// مش معروف بيرجع nil عشان الشاشة تعرض رسالة السيرفر زي ما هي.
enum RecoveryClosed {
    static let serverCode = "question_recovery_closed"

    /// الجملة اللي تتقال، أو nil لو الرسالة مش من الإغلاق ده.
    static func message(for raw: String) -> String? {
        guard raw.contains(serverCode) else { return nil }
        return "الاسترجاع بسؤال الأمان اتقفل. اطلب من مسؤول الكتيبة كود استرجاع، وهو اللي هيدخّلك الحساب."
    }

    /// السؤال نفسه ما بقاش بيتخزن، فشاشة «سؤال الأمان» بتقول كده بدل ما توعد بحفظ مش موجود.
    static let cannotSave = "مفيش سؤال أمان جديد: الاسترجاع بقى بكود من مسؤول الكتيبة."
}
