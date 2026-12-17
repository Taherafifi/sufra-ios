import SwiftUI
import UIKit

/// Colours and number formatting taken from the web app so the native screens look like the same
/// product, in a lit room and in a dark one.
///
/// Every role carries two values: the light one the web app uses, and a dark one chosen for a black
/// background rather than an inversion of the light one. The colours resolve themselves per trait
/// collection, so a screen redrawn after the phone flips to dark follows with nothing on that screen
/// knowing a mode exists. A role that is a surface and a role that is ink are kept apart — a fill
/// that carries white text cannot also be the colour of a link, or one of the two disappears in the
/// dark.
enum Theme {
    // the page, and the cards sitting on it
    static let bg = pair(0xF7F3EC, 0x131114)
    static let card = pair(0xFFFFFF, 0x1D1A1F)
    static let card2 = pair(0xFCF8F2, 0x262229)
    static let label = pair(0x1F1418, 0xF2EBE6)
    static let muted = pair(0x8F6D72, 0xA79E9A)
    static let hairline = pair(0xE2D8D3, 0x353036)

    /// Ink: links, titles, tint, anything read as text on the page.
    static let terra = pair(0x4A1420, 0xE2A6B1)
    /// A filled button, and the text sitting on it.
    static let action = pair(0x4A1420, 0x9C3D4E)
    static let onAction = pair(0xFFFFFF, 0xFFF4F0)
    /// The brand panel on الرئيسية and حسابي: dark in both modes, so its cream text keeps its contrast.
    static let panel = pair(0x4A1420, 0x2C0F17)
    static let onPanel = pair(0xFFF6EE, 0xF7E9E2)

    static let gold = pair(0xC9A227, 0xE2C25A)
    /// The capsule behind the selected tab, and the ink of the ones that are not: a warm sand and a
    /// warm taupe, so the bar reads as part of the paper rather than a system control.
    static let sand = pair(0xF1E4D6, 0x2A2329)
    static let taupe = pair(0x8A7A6F, 0xA79E9A)
    static let green = pair(0x34C759, 0x3DD66A)
    static let red = pair(0xFF3B30, 0xFF6B60)

    /// One colour, two values, resolved by the trait collection of whatever draws it.
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Same as the web app's f(): round to 2dp, group with commas, latin digits.
    /// The formatter itself lives in NumberText so pure-logic files can use it
    /// without pulling in SwiftUI.
    static func number(_ n: Double) -> String {
        NumberText.plain(n)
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

extension UIColor {
    /// The same hex the SwiftUI side takes, for the two colours that have to be a UIColor.
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
