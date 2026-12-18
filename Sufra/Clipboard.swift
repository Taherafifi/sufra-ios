import UIKit

/// النسخ على الحافظة ورد الفعل اللي بيقوله.
///
/// زرار «انسخ» كان بيكتب على الحافظة وبس: مفيش حاجة على الشاشة بتقول إن النسخ حصل، فاللي
/// بيدوس بيدوس تاني ويشك. هنا النسخ نفسه، ونص الرد، والمدة اللي بيفضل فيها.
enum Clipboard {

    /// الرد اللي بيظهر بعد النسخ.
    static let copied = "اتنسخ"
    /// قد إيه الرد بيفضل على الشاشة.
    static let feedbackSeconds: Double = 1.6

    /// بينسخ، وبيرجع false لو مفيش حاجة تنسخ.
    @discardableResult
    static func copy(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        UIPasteboard.general.string = text
        return true
    }
}
