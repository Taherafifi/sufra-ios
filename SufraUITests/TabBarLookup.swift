import XCTest

/// The app draws its own bottom bar. Since c5bc437 the bar is `DesignedTabBar`, laid over the
/// content with the system bar hidden, so `app.tabBars` finds nothing and every test that
/// navigated by tab skipped instead of running. Each tab is a plain button carrying
/// «tab.<title>» (DesignedTabBar.swift:69), which is what these lookups use now. The system query
/// stays as a fallback so the same tests still drive a build from before that commit.
extension XCUIApplication {

    /// The tab with this title, or nil when this layout does not show it.
    func tabButton(_ title: String, timeout: TimeInterval = 30) -> XCUIElement? {
        let custom = buttons["tab." + title]
        if custom.waitForExistence(timeout: timeout) { return custom }
        let system = tabBars.buttons[title]
        return system.waitForExistence(timeout: 3) ? system : nil
    }

    /// Taps a tab without letting XCUITest try to scroll it. The bar is fixed over the content, so
    /// the system's scroll-to-visible has nothing to scroll and dies with kAXErrorCannotComplete on
    /// kAXScrollToVisibleAction (run #39, `tab.المخزون` and `tab.المشتريات`). A coordinate tap needs
    /// no hittability check and no scroll. False when this layout does not show the tab.
    @discardableResult
    func tapTab(_ title: String, timeout: TimeInterval = 30) -> Bool {
        guard let tab = tabButton(title, timeout: timeout) else { return false }
        tapFixed(tab)
        return true
    }

    /// A control that never scrolls: the tab bar, a pinned bar button. Tapped by its own centre when
    /// it does not report itself hittable, instead of asking the system to scroll it into view.
    func tapFixed(_ element: XCUIElement) {
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }
}
