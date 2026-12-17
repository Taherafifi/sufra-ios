import SwiftUI

/// Which tab is showing. A finding that names a tab has to take him to that tab: pushing the same
/// screen inside الرئيسية leaves the tab bar saying الرئيسية, and a door that looks like it did not
/// work is worse than a label that never claimed to be one.
final class TabRouter: ObservableObject {
    @Published var tab: RootTab = .home
}

enum RootTab: Hashable {
    case home, purchases, meals, stock, more
}
