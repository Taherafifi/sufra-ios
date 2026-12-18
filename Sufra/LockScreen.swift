import SwiftUI

/// The lock that stands in front of every screen, the chat included, until he opens it with Face
/// ID — or with the phone's passcode once two attempts have failed. It is opaque from edge to
/// edge, so nothing of the document is behind it in the app switcher either.
struct LockScreen: View {
    @EnvironmentObject var model: AppModel

    @State private var failures = 0
    @State private var step: AppLock.Step = .retryBiometrics
    @State private var note = ""
    @State private var busy = false

    private static let reason = "افتح سُفرة ببصمة الوش"

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "faceid")
                    .font(.system(size: 44, weight: .light))
                    .foregroundColor(Theme.terra)
                Text("سُفرة مقفولة")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Theme.label)
                Text(step == .askForPasscode
                     ? "اكتب قفل الجهاز عشان تفتح."
                     : "افتح ببصمة الوش. بعد محاولتين هطلب قفل الجهاز.")
                    .font(.system(size: 13)).foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                if !note.isEmpty {
                    Text(note)
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                PrimaryButton(title: buttonTitle, enabled: !busy) {
                    Task { await attempt() }
                }
                .frame(maxWidth: 260)
                // The lock is a gate, not a wall: signing in again is a way out at every step, not
                // only on the step that already gave up. A phone whose Face ID stopped answering left
                // him on this screen with nothing to press (٢٢٩). It reads as one quiet line, not a
                // second button: the way out is there without the screen pointing at it.
                Button("استخدم كلمة السر") {
                    model.signOut()
                    model.unlock()
                }
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
                .accessibilityIdentifier("lock.signin")
            }
            .padding(.vertical, 24)
        }
        .task { await attempt() }
        // A verification that never answers (the sheet stays up, or the app comes back before it
        // reports) used to leave `busy` on for ever, and the only button on the screen disabled.
        // After the deadline the button comes back and the screen says what happened (٢٢٩).
        .task(id: busy) {
            guard busy else { return }
            let started = Date()
            try? await Task.sleep(nanoseconds: UInt64(AppLock.attemptDeadline * 1_000_000_000))
            if busy, AppLock.attemptStuck(secondsWaiting: Date().timeIntervalSince(started)) {
                busy = false
                note = "التحقق واخد وقت. جرّب تاني، أو ادخل بكلمة السر."
            }
        }
    }

    private var buttonTitle: String {
        switch step {
        case .askForPasscode: return "افتح بقفل الجهاز"
        case .signIn: return "جرّب تاني"
        default: return "افتح ببصمة الوش"
        }
    }

    private func attempt() async {
        await run(AppLock.policy(failedAttempts: failures))
    }

    private func run(_ policy: AppLock.Policy) async {
        guard !busy else { return }
        busy = true
        let result = await BiometricGate.authenticate(policy: policy, reason: Self.reason)
        busy = false
        if result.success {
            model.unlock()
            return
        }
        if !result.passcodeSet {
            step = .signIn
            note = "الجهاز مفيهوش قفل، فمش هقدر أتأكد منك. سجّل الدخول تاني."
            return
        }
        failures += 1
        let next = AppLock.step(succeeded: false, failedAttempts: failures,
                                biometricsUnavailable: result.biometricsUnavailable,
                                passcodeSet: result.passcodeSet)
        if next == .askForPasscode && policy == .biometrics {
            // the two attempts are used up, or this phone has no biometrics: offer the passcode
            step = .askForPasscode
            note = ""
            await run(.deviceOwnerAuthentication)
            return
        }
        step = next
        note = next == .askForPasscode
            ? "مش عرفت أتأكد منك بقفل الجهاز. جرّب تاني."
            : "مش عرفت أتأكد منك. جرّب تاني."
    }
}

/// What the app shows while it is not in front: the document is not drawn, so the snapshot iOS
/// keeps for the app switcher holds none of it. Coming back does not ask for anything — the lock
/// is for a cold launch only.
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 10) {
                Image(systemName: "fork.knife")
                    .font(.system(size: 30))
                    .foregroundColor(Theme.terra.opacity(0.5))
                Text("سُفرة")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Theme.terra)
            }
        }
    }
}
