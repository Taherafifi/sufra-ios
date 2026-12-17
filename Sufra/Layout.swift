import SwiftUI

enum Layout {
    /// Space kept clear under the last row so the floating tab bar can never sit on top of it.
    /// Used by every scrollable screen through `tabBarClearance()`.
    ///
    /// It was 72, and the last row of every screen still ended up behind the bar: the bar floats
    /// over the content instead of insetting it, and it is taller than the old number left room for.
    /// The figure is the bar itself (about 56), the home indicator under it (34) and a little air,
    /// so the last row can be scrolled fully clear of the glass.
    static let tabBarClearance: CGFloat = 100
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
