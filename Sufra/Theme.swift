import SwiftUI

/// Colours and number formatting taken from the web app so the native screens
/// look like the same product.
enum Theme {
    static let bg = Color(hex: 0xF7F3EC)
    static let card = Color.white
    static let card2 = Color(hex: 0xFCF8F2)
    static let label = Color(hex: 0x1F1418)
    static let terra = Color(hex: 0x4A1420)
    static let gold = Color(hex: 0xC9A227)
    static let green = Color(hex: 0x34C759)
    static let red = Color(hex: 0xFF3B30)
    static let muted = Color(hex: 0x4A1420).opacity(0.60)
    static let hairline = Color(hex: 0x4A1420).opacity(0.12)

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

    /// Same as the web app's f(): round to 2dp, group with commas, latin digits.
    static func number(_ n: Double) -> String {
        guard n.isFinite else { return "0" }
        let rounded = (n * 100).rounded() / 100
        return nf.string(from: NSNumber(value: rounded)) ?? "0"
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}
