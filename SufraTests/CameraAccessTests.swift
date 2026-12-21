import XCTest
@testable import Sufra

/// «صوّر الفاتورة»: when the camera opens, and what he is told when it cannot. No AVFoundation
/// and no phone involved — the decisions are in CameraAccess for exactly this reason.
final class CameraAccessTests: XCTestCase {

    func testAGrantedCameraOpens() {
        XCTAssertEqual(CameraAccess.status(hasCamera: true, permission: .granted), .ready)
        XCTAssertNil(CameraAccess.problem(for: .ready), "nothing to say when it opens")
    }

    /// The first time, iOS has not been asked yet: ask, then open.
    func testTheFirstTimeItAsksForPermission() {
        XCTAssertEqual(CameraAccess.status(hasCamera: true, permission: .notDetermined), .askPermission)
        XCTAssertNil(CameraAccess.problem(for: .askPermission))
    }

    /// A refusal is never silent: it says what happened and points at the app's own settings.
    func testARefusalPointsAtTheSettings() {
        XCTAssertEqual(CameraAccess.status(hasCamera: true, permission: .denied), .denied)
        XCTAssertEqual(CameraAccess.status(hasCamera: true, permission: .restricted), .denied,
                       "a phone that will not allow it at all is the same answer")
        XCTAssertEqual(CameraAccess.problem(for: .denied), CameraAccess.deniedNote)
        XCTAssertTrue(CameraAccess.deniedNote.contains("إعدادات"), CameraAccess.deniedNote)
    }

    /// A device with no camera says so and points at the picker, rather than asking for
    /// permission to a camera that is not there.
    func testADeviceWithNoCameraSaysSoAndPointsAtThePicker() {
        XCTAssertEqual(CameraAccess.status(hasCamera: false, permission: .granted), .unavailable,
                       "no camera is the answer whatever the permission says")
        XCTAssertEqual(CameraAccess.status(hasCamera: false, permission: .notDetermined), .unavailable)
        XCTAssertEqual(CameraAccess.problem(for: .unavailable), CameraAccess.unavailableNote)
        XCTAssertTrue(CameraAccess.unavailableNote.contains("اختار صور الفاتورة"),
                      CameraAccess.unavailableNote)
    }

    /// The limit is the picker's own: three photos for a receipt. The note shows it in Latin
    /// digits like every other number on screen (his decision), so the test asks for "3".
    func testTheLimitIsThreePhotos() {
        XCTAssertTrue(CameraAccess.limitNote.contains("3"), CameraAccess.limitNote)
    }
}
