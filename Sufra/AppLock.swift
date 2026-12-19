import Foundation

/// The app lock's decisions, kept away from LocalAuthentication so they can be tested without a
/// phone: when the app locks, which policy it asks for, and what it does when an attempt fails.
///
/// What he asked for: Face ID locks the app once there is a saved session, and it unlocks the app
/// rather than signing in. It runs on a cold launch only — coming back from the background does
/// not ask again, and an app killed in the background locks when it is opened, because that is a
/// cold launch. Two failed attempts and the phone's own passcode is offered instead.
enum AppLock {

    /// How the app is being shown.
    enum Appearance: Equatable {
        /// the process just started: the app was opened from the home screen or was killed
        case coldLaunch
        /// the app was already running and came back to the front
        case foreground
    }

    /// What LocalAuthentication is asked for.
    enum Policy: Equatable {
        /// Face ID or Touch ID only
        case biometrics
        /// biometrics first, the device passcode after, and the passcode alone when there is no
        /// biometrics enrolled
        case deviceOwnerAuthentication
    }

    /// What the lock screen does next.
    enum Step: Equatable {
        case unlocked
        case retryBiometrics
        case askForPasscode
        /// nothing on this phone can authenticate him, so the lock lets go and the existing
        /// sign-in screen is shown
        case signIn
    }

    /// A saved session is locked when the app is opened cold. Coming back to the foreground does
    /// not lock it again: he asked for a lock when the app is opened, not every time he looks
    /// away. With no session there is nothing to lock and the sign-in screen is what he gets.
    /// - Parameter isDemo: the demo battalion. It has no secret to protect, and on a phone with no
    ///   Face ID and no passcode the lock could never be satisfied, so a demo session opens straight
    ///   in — the battalion a new admin learns on has to be usable on any phone.
    static func shouldLock(_ appearance: Appearance, hasSession: Bool, isDemo: Bool = false) -> Bool {
        if isDemo { return false }
        return appearance == .coldLaunch && hasSession
    }

    /// How long a verification may run before the lock stops waiting on it. A sheet that never
    /// answers left the button disabled for ever, which is the lock holding him out of his own app
    /// (٢٢٩). The lock screen uses this as its own deadline.
    static let attemptDeadline: TimeInterval = 30

    /// Whether a verification has been running long enough to stop waiting on it.
    static func attemptStuck(secondsWaiting: TimeInterval) -> Bool {
        secondsWaiting >= attemptDeadline
    }

    /// The first two attempts ask for biometrics; from the second failure on, the passcode is
    /// offered as well, so a phone that will not recognise him still lets him in.
    static func policy(failedAttempts: Int) -> Policy {
        failedAttempts < 2 ? .biometrics : .deviceOwnerAuthentication
    }

    /// What an attempt leads to.
    /// - Parameters:
    ///   - succeeded: the policy was satisfied.
    ///   - failedAttempts: failures so far, this one included.
    ///   - biometricsUnavailable: no biometrics enrolled, or none on this phone.
    ///   - passcodeSet: the phone has a passcode at all.
    static func step(succeeded: Bool, failedAttempts: Int, biometricsUnavailable: Bool,
                     passcodeSet: Bool) -> Step {
        if succeeded { return .unlocked }
        // a phone with no passcode cannot authenticate anyone, and holding him out of his own app
        // would be a deadlock: the lock falls through to the existing sign-in
        if !passcodeSet { return .signIn }
        // no biometrics to ask for, or the two attempts are used up: offer the passcode
        if biometricsUnavailable || failedAttempts >= 2 { return .askForPasscode }
        return .retryBiometrics
    }
}
