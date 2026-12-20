import Foundation

/// Number formatting with no SwiftUI in it, so the engines that only do
/// arithmetic can be tested without the app UI. Same output as the web app's
/// f(): round to 2dp, group with commas, latin digits.
enum NumberText {

    private static let nf: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.decimalSeparator = "."
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        f.roundingMode = .halfUp
        return f
    }()

    private static let qf: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.decimalSeparator = "."
        f.maximumFractionDigits = 3
        f.minimumFractionDigits = 0
        f.roundingMode = .halfUp
        return f
    }()

    static func plain(_ n: Double) -> String {
        guard n.isFinite else { return "0" }
        // التقريب مرة واحدة، في المنسّق نفسه: التقريب اليدوي قبل التنسيق كان بيقرّب مرتين
        // (٠٫٠٠٤ كانت تطلع «-0»).
        let text = nf.string(from: NSNumber(value: n)) ?? "0"
        return text == "-0" ? "0" : text
    }

    /// الكميات: تلات خانات عشرية، بنفس اللغة اللاتينية والفاصلة. المبالغ تفضل على `plain`
    /// بخانتين، والكمية المخزّنة 0.333 تتطبع 0.333 مش 0.33.
    static func quantity(_ n: Double) -> String {
        guard n.isFinite else { return "0" }
        let text = qf.string(from: NSNumber(value: n)) ?? "0"
        return text == "-0" ? "0" : text
    }
}
