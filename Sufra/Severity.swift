import Foundation

/// ١٢٩ — درجة الخطورة.
///
/// الشهور المؤرشفة بتيجي من الويب وفيها درجة الخطورة كنص، والمقارنات هنا بـ"bad" الإنجليزي. أي
/// نص تاني — زي الكلمة العربية اللي الشاشات نفسها بتستخدمها («خطأ» / «ملاحظة») — كان بيقع في
/// خانة «ملاحظة»، فشهر فيه أخطاء كان بيتقرا كله ملاحظات عادية.
enum Severity {

    static let bad = "bad"
    static let warn = "warn"

    static func normalized(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        switch t {
        case "bad", "خطأ", "خطأ فادح", "خطير": return bad
        case "warn", "ملاحظة", "ملاحظة عادية", "تحذير": return warn
        default: return warn
        }
    }

    static func isBad(_ raw: String) -> Bool { normalized(raw) == bad }
}
