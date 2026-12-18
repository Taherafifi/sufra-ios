import SwiftUI

/// The screen a tap is about to push.
///
/// `.navigationDestination(isPresented:)` builds its destination from the body that installed the
/// modifier, so a `@State` read inside it is the value from *before* the tap: the first tap pushed an
/// empty screen, and every tap after it opened the one tapped before. A reference is read when the
/// destination is actually built, so it always holds what the tap wrote, whichever body the closure
/// came from (١٦٧ — المخزون والأرشيف والمراقبة؛ ونفس العيب عالجه المزيد والرئيسية بمسار قيم).
final class RouteSlot<Route>: ObservableObject {
    @Published private(set) var route: Route?

    var isSet: Bool { route != nil }

    func put(_ route: Route) { self.route = route }

    func clear() { route = nil }
}
