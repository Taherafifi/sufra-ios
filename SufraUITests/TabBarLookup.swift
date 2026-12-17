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
}
