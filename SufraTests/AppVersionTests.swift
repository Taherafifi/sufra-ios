import XCTest
@testable import Sufra

/// The version line is read from the bundle, so it can never disagree with the binary that is
/// running. These tests pin that it reads the bundle and not a typed string.
final class AppVersionTests: XCTestCase {

    func testTheVersionAndBuildComeFromTheBundle() {
        let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
        let build = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
        XCTAssertEqual(AppVersion.version, version)
        XCTAssertEqual(AppVersion.build, build)
        XCTAssertFalse(AppVersion.line.isEmpty, "the line always says something")
    }
}
