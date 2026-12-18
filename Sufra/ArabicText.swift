import Foundation

/// تطبيع النص العربي للبحث.
///
/// بحث الدليل كان مطابقة حرفية: تكتب «اجل» فمش بتلاقي «آجل»، وتكتب «قفله» فمش بتلاقي
/// «قفلة». العربي بيتكتب بأشكال مختلفة للحرف الواحد، فالبحث لازم يوحّدها قبل ما يقارن.
enum ArabicText {

    /// الحروف اللي بتتوحّد، والتشكيل والتطويل اللي بيتشال.
    static func normalised(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\u{0623}", "\u{0625}", "\u{0622}", "\u{0671}": // أ إ آ ٱ
                out.unicodeScalars.append("\u{0627}")            // ا
            case "\u{0629}":                                     // ة
                out.unicodeScalars.append("\u{0647}")            // ه
            case "\u{0649}":                                     // ى
                out.unicodeScalars.append("\u{064A}")            // ي
            case "\u{0624}":                                     // ؤ
                out.unicodeScalars.append("\u{0648}")            // و
            case "\u{0626}":                                     // ئ
                out.unicodeScalars.append("\u{064A}")            // ي
            case "\u{0640}":                                     // ـ التطويل
                continue
            case "\u{064B}"..."\u{0652}", "\u{0670}":            // التشكيل
                continue
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        return out
            .split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
            .joined(separator: " ")
    }

    /// النص ده فيه البحث ده؟ الاتنين بيتطبّعوا الأول.
    static func contains(_ text: String, _ query: String) -> Bool {
        let needle = normalised(query)
        guard !needle.isEmpty else { return true }
        return normalised(text).contains(needle)
    }
}
