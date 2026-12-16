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

    static func plain(_ n: Double) -> String {
        guard n.isFinite else { return "0" }
        let rounded = (n * 100).rounded() / 100
        return nf.string(from: NSNumber(value: rounded)) ?? "0"
    }
}
