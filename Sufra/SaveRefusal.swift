import Foundation

/// What save_data_v2 says when it refuses the document. The function answers with a reason, and a
/// reason that reaches his screen raw is a screen that failed in a language he does not read — or
/// worse, one that says nothing and leaves him to guess.
enum SaveRefusal {

    static func message(_ raw: String) -> String {
        let text = raw.lowercased()
        // somebody else wrote the document after this app read it. Overwriting would throw away his
        // work, so the sentence names what happened and points at the reload that is already there.
        if text.contains("stale_version") || (text.contains("version") && text.contains("mismatch")) {
            return "حد تاني عدّل بيانات الكتيبة بعد ما فتحتها، فمش هكتب فوق شغله. "
                + "اسحب لتحديث الشاشة، شوف الجديد، وبعدها جرّب تاني."
        }
        if text.contains("permission denied") || text.contains("row-level security") {
            return "مش مسموح للجهاز ده يكتب في الكتيبة. اتأكد إنك مسؤول الكتيبة، "
                + "أو سجّل خروج ودخول تاني."
        }
        if text.contains("jwt") || text.contains("token is expired") {
            return "الجلسة خلصت. سجّل دخول تاني، واللي كتبته هتلاقيه زي ما هو."
        }
        if text.contains("timeout") || text.contains("timed out") {
            return "السيرفر ما ردّش في الوقت. المستند ما اتسجلش — جرّب تاني."
        }
        // anything else is the server's own sentence: better a rough answer than a silent one
        return raw
    }
}
