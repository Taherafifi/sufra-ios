import XCTest
@testable import Sufra

/// The app lock's decisions: when it locks, which policy it asks for, and what a failure leads
/// to. All of it is testable without a phone or Face ID, which is why the decisions live in
/// AppLock and not in the LocalAuthentication call.
final class AppLockTests: XCTestCase {
    /// The demo battalion opens straight in: it has no secret to protect, and on a phone with no
    /// Face ID and no passcode the lock could never be satisfied, so the demo would be unusable.
    func testADemoSessionDoesNotLock() {
        XCTAssertFalse(AppLock.shouldLock(.coldLaunch, hasSession: true, isDemo: true))
        XCTAssertFalse(AppLock.shouldLock(.foreground, hasSession: true, isDemo: true))
        XCTAssertTrue(AppLock.shouldLock(.coldLaunch, hasSession: true, isDemo: false),
                      "a real session still locks")
    }

    /// Opening the app cold with a saved session locks it.
    func testAColdLaunchWithASessionLocksTheApp() {
        XCTAssertTrue(AppLock.shouldLock(.coldLaunch, hasSession: true))
    }

    /// Coming back from the background does not lock it again: he asked for a lock when the app
    /// is opened, not every time he looks away.
    func testComingBackFromTheBackgroundDoesNotLockItAgain() {
        XCTAssertFalse(AppLock.shouldLock(.foreground, hasSession: true))
    }

    /// With no session there is nothing to lock, and the sign-in screen is what he gets.
    func testAColdLaunchWithoutASessionDoesNotLock() {
        XCTAssertFalse(AppLock.shouldLock(.coldLaunch, hasSession: false))
        XCTAssertFalse(AppLock.shouldLock(.foreground, hasSession: false))
    }

    /// The first two attempts ask for Face ID; from the second failure the passcode is offered
    /// as well, so a phone that will not recognise him still lets him in.
    func testTwoFailuresSwitchThePolicyToTheDevicePasscode() {
        XCTAssertEqual(AppLock.policy(failedAttempts: 0), .biometrics)
        XCTAssertEqual(AppLock.policy(failedAttempts: 1), .biometrics)
        XCTAssertEqual(AppLock.policy(failedAttempts: 2), .deviceOwnerAuthentication)
        XCTAssertEqual(AppLock.policy(failedAttempts: 5), .deviceOwnerAuthentication,
                       "and it stays on the passcode")
    }

    /// The first failure asks for the face again; the second offers the passcode.
    func testTheSecondFailureOffersThePasscode() {
        XCTAssertEqual(AppLock.step(succeeded: false, failedAttempts: 1,
                                    biometricsUnavailable: false, passcodeSet: true),
                       .retryBiometrics)
        XCTAssertEqual(AppLock.step(succeeded: false, failedAttempts: 2,
                                    biometricsUnavailable: false, passcodeSet: true),
                       .askForPasscode)
        XCTAssertEqual(AppLock.step(succeeded: true, failedAttempts: 0,
                                    biometricsUnavailable: false, passcodeSet: true),
                       .unlocked, "and a good face opens it whatever the count was")
    }

    /// A phone with no biometrics enrolled goes straight to the passcode instead of asking for a
    /// face it cannot read.
    func testNoBiometricsEnrolledGoesStraightToThePasscode() {
        XCTAssertEqual(AppLock.step(succeeded: false, failedAttempts: 1,
                                    biometricsUnavailable: true, passcodeSet: true),
                       .askForPasscode)
    }

    /// A phone with no passcode cannot authenticate anyone: the lock lets go to the existing
    /// sign-in rather than holding him out of his own app.
    func testAPhoneWithNoPasscodeFallsThroughToTheSignIn() {
        XCTAssertEqual(AppLock.step(succeeded: false, failedAttempts: 1,
                                    biometricsUnavailable: true, passcodeSet: false),
                       .signIn)
        XCTAssertEqual(AppLock.step(succeeded: false, failedAttempts: 3,
                                    biometricsUnavailable: false, passcodeSet: false),
                       .signIn)
    }
}
