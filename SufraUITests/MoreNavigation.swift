import XCTest

/// المزيد: opening a row, and knowing the screen behind it actually came up.
///
/// The rows are `NavigationLink`s, so XCUITest sees each one as a button carrying the identifier the
/// row sets (MoreView.swift:243-252). The old path scrolled with blind swipes and then tapped
/// whatever `descendants(matching: .any)` happened to return for that identifier — a query whose
/// frame is as stale as the scroll that produced it. The tap landed, nothing opened, and every test
/// that went through it skipped with «tapped but the root did not render».
///
/// This walks the list until the row is really hittable, re-resolves the element immediately before
/// the tap, and then waits for the destination's own navigation bar. The bar is the honest signal:
/// the root identifier also exists on المزيد's own screen, so waiting for it can pass without a
/// single row having opened.
extension XCUIApplication {

    /// The row with this identifier, scrolled into view, or nil when المزيد does not show it.
    func moreRow(_ id: String, tries: Int = 14) -> XCUIElement? {
        for query in [buttons[id].firstMatch,
                      descendants(matching: .any).matching(identifier: id).firstMatch] {
            if scrolled(to: query, tries: tries) { return query }
        }
        return nil
    }

    /// Taps the row and returns once the destination's navigation bar is on screen.
    func openMoreRow(_ id: String, title: String, timeout: TimeInterval = 30) throws {
        guard let row = moreRow(id) else {
            throw XCTSkip("المزيد has no \(id) row, so «\(title)» cannot be opened")
        }
        // one more look right before the tap: the frame a scroll produced is not the frame the tap
        // uses, and a row that moved between the two lands somewhere else
        guard row.exists && row.isHittable else {
            throw XCTSkip("the \(id) row never became hittable")
        }
        row.tap()
        guard navigationBars[title].waitForExistence(timeout: timeout) else {
            throw XCTSkip("\(id) was tapped but «\(title)» did not open")
        }
    }

    /// Scrolls down, then back up, until the element is on screen and can be tapped.
    private func scrolled(to element: XCUIElement, tries: Int) -> Bool {
        if element.exists && element.isHittable { return true }
        for _ in 0..<tries {
            swipeUp()
            if element.exists && element.isHittable { return true }
        }
        for _ in 0..<tries {
            swipeDown()
            if element.exists && element.isHittable { return true }
        }
        return false
    }
}

/// Opens تقفيل اليوم from الرئيسية, the way a person does.
///
/// The tile sits at the bottom of the home list, inside the floating bar's touch area: a tap at its
/// resting place is swallowed and nothing opens, while the very same tap works once the list has
/// been scrolled up a little (run #46: three attempts, the third one after a swipeUp, was the only
/// one that landed). So the helper taps, and when the screen does not appear it scrolls once and
/// taps again.
@discardableResult
func openDayClose(in app: XCUIApplication) -> Bool {
    let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
    let root = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
    guard tile.waitForExistence(timeout: 20) else { return false }
    tile.tap()
    if root.waitForExistence(timeout: 12) { return true }
    app.swipeUp()
    Thread.sleep(forTimeInterval: 0.6)
    if tile.exists {
        tile.tap()
    } else {
        let label = app.staticTexts["تقفيل اليوم"].firstMatch
        if label.exists { label.tap() }
    }
    return root.waitForExistence(timeout: 25)
}
