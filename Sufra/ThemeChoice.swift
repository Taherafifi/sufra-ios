import SwiftUI

/// How the app looks: follow the phone, or hold it light or dark whatever the phone does.
///
/// The choice is remembered under one key. The root reads it and hands SwiftUI a colour scheme, so
/// «سيستم» means nil — no override at all, which is what makes the app follow the device live,
/// including when the device flips while the app is open.
enum ThemeChoice: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    static let storeKey = "sufra.theme"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "سيستم"
        case .light: return "نهاري"
        case .dark: return "ليلي"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
