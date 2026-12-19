import Foundation

/// فلتر حقول الأرقام.
///
/// `keyboardType(.decimalPad)` بيوقف الكيبورد على الأرقام وبس، بس اللصق بيدخل أي نص: مبلغ
/// ممكن يبقى «١٢٣ جنيه» أو «abc»، والحقل بياخده زي ما هو والحساب بعد كده بيتلغبط.
/// الفلتر بيسيب الأرقام (اللاتينية والعربية) والفاصلة والنقطة وبس.
enum NumberInput {

    private static let allowed = Set("0123456789٠١٢٣٤٥٦٧٨٩.,٫")

    /// النص بعد ما نشيل أي حاجة مش رقم أو فاصل.
    static func filtered(_ text: String) -> String {
        String(text.filter { allowed.contains($0) })
    }

    /// النص مختلف عن اللي اتكتب؟ الشاشة بتستخدمها عشان تعرف تعيد الكتابة ولا لأ.
    static func needsFilter(_ text: String) -> Bool {
        filtered(text) != text
    }
}
