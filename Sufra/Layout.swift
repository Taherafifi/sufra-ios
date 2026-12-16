import SwiftUI

enum Layout {
    /// Space kept clear under the last row so the floating tab bar can never sit
    /// on top of it. Used by every scrollable screen.
    static let tabBarClearance: CGFloat = 72
}

extension View {
    /// Keeps the bottom of a list clear of the tab bar. Apply to a List or a
    /// ScrollView: the content gets an inset, nothing is drawn over the rows.
    func tabBarClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: Layout.tabBarClearance)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
