import XCTest
import SwiftUI
@testable import Sufra

/// المظهر: three options, and «سيستم» is the one that leaves the phone in charge.
final class ThemeChoiceTests: XCTestCase {

    /// nil is the whole point of «سيستم»: no override, so the app follows the device and follows
    /// it live when the device flips while the app is open.
    func testSystemFollowsThePhone() {
        XCTAssertNil(ThemeChoice.system.colorScheme)
    }

    func testLightAndDarkHoldTheirScheme() {
        XCTAssertEqual(ThemeChoice.light.colorScheme, .light)
        XCTAssertEqual(ThemeChoice.dark.colorScheme, .dark)
    }

    /// The choice is remembered as a string, so the strings are the storage format: renaming one
    /// would silently send everybody back to سيستم.
    func testStoredValuesAndLabelsAreStable() {
        XCTAssertEqual(ThemeChoice.allCases.map { $0.rawValue }, ["system", "light", "dark"])
        XCTAssertEqual(ThemeChoice.allCases.map { $0.label }, ["سيستم", "نهاري", "ليلي"])
        XCTAssertEqual(ThemeChoice.storeKey, "sufra.theme")
    }
}
