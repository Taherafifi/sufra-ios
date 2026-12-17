import Foundation
import LocalAuthentication

/// The one place that talks to LocalAuthentication. Everything it reports is a fact the lock
/// screen needs; the decisions themselves live in AppLock, which needs no OS.
enum BiometricGate {

    struct Result {
        let success: Bool
        /// no biometrics enrolled, or none on this phone
        let biometricsUnavailable: Bool
        /// the phone has no passcode, so neither policy can authenticate him
        let passcodeSet: Bool
    }

    static func authenticate(policy: AppLock.Policy, reason: String) async -> Result {
        let context = LAContext()
        let laPolicy: LAPolicy = policy == .biometrics
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication
        var error: NSError?
        guard context.canEvaluatePolicy(laPolicy, error: &error) else {
            return result(from: error)
        }
        do {
            let ok = try await context.evaluatePolicy(laPolicy, localizedReason: reason)
            return Result(success: ok, biometricsUnavailable: false, passcodeSet: true)
        } catch {
            return result(from: error as NSError)
        }
    }

    /// LAError is bridged to NSError with its raw value as the code, which is the one comparison
    /// that holds for both the canEvaluatePolicy error and a thrown one.
    private static func result(from error: NSError?) -> Result {
        let code = error?.code
        let unavailable = code == LAError.biometryNotAvailable.rawValue
            || code == LAError.biometryNotEnrolled.rawValue
        let noPasscode = code == LAError.passcodeNotSet.rawValue
        return Result(success: false, biometricsUnavailable: unavailable, passcodeSet: !noPasscode)
    }
}
