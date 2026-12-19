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
    ///
    /// A row that does not open is a failure, not a skip. All three misses below used to be thrown
    /// as `XCTSkip`, and a skip does not fail the run: `testItem30` sat for 112 seconds on run #191
    /// and was reported as skipped while the row it needed never opened. Nothing here is
    /// «unsupported» - the row is on المزيد and the screen exists - so each one is recorded with
    /// `XCTFail` and then thrown as `MoreRowMiss`, which stops the test at the same point the skip
    /// did. A screen that really is not built yet gets its own named `XCTSkip` in the test that
    /// needs it, with the item number in it.
    func openMoreRow(_ id: String, title: String, timeout: TimeInterval = 30,
                     file: StaticString = #filePath, line: UInt = #line) throws {
        guard let row = moreRow(id) else {
            XCTFail("المزيد has no \(id) row, so «\(title)» cannot be opened", file: file, line: line)
            throw MoreRowMiss.missingRow(id, title)
        }
        // one more look right before the tap: the frame a scroll produced is not the frame the tap
        // uses, and a row that moved between the two lands somewhere else
        guard row.exists && row.isHittable else {
            XCTFail("the \(id) row never became hittable", file: file, line: line)
            throw MoreRowMiss.notHittable(id)
        }
        row.tap()
        guard navigationBars[title].waitForExistence(timeout: timeout) else {
            XCTFail("\(id) was tapped but «\(title)» did not open", file: file, line: line)
            throw MoreRowMiss.didNotOpen(id, title)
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

/// Why a row of المزيد did not open. Thrown after `XCTFail` so the test stops where the old
/// `XCTSkip` stopped it, with a failure on the record instead of a skip.
enum MoreRowMiss: Error, CustomStringConvertible {
    case missingRow(String, String)
    case notHittable(String)
    case didNotOpen(String, String)

    var description: String {
        switch self {
        case let .missingRow(id, title):
            return "المزيد has no \(id) row, so «\(title)» cannot be opened"
        case let .notHittable(id):
            return "the \(id) row never became hittable"
        case let .didNotOpen(id, title):
            return "\(id) was tapped but «\(title)» did not open"
        }
    }
}
