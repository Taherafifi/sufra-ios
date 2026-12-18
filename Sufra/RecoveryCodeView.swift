import SwiftUI

/// استرجاع الحساب بكود من مسؤول الكتيبة: الكود، وكلمة سر جديدة، وتأكيدها.
///
/// الاسترجاع بسؤال الأمان اتقفل، والشاشة دي هي البديل: الكود بيتصدر من مسؤول الكتيبة، وبيدخل مرة
/// واحدة في ساعة، والسيرفر بيغيّر كلمة السر وبيقطع الجلسات القديمة.
struct RecoveryCodeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var code = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var showPassword = false
    @State private var busy = false
    @State private var note: String?
    @State private var done = false

    private var problem: String? {
        RecoveryCode.problem(code: code, password: password, confirm: confirm)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("الكود من مسؤول الكتيبة") {
                    TextField("XXXX-XXXX-XXXX", text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("recoveryCode.code")
                    Text("اطلب من مسؤول الكتيبة كود استرجاع. صلاحيته ساعة، وبيدخل مرة واحدة.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)

                KitSection("كلمة السر الجديدة") {
                    HStack(spacing: 8) {
                        if showPassword {
                            TextField("كلمة السر الجديدة", text: $password)
                                .textContentType(.newPassword)
                                .accessibilityIdentifier("recoveryCode.password")
                        } else {
                            SecureField("كلمة السر الجديدة", text: $password)
                                .textContentType(.newPassword)
                                .accessibilityIdentifier("recoveryCode.password")
                        }
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                                .foregroundColor(Theme.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("recoveryCode.passwordReveal")
                    }
                    if showPassword {
                        TextField("كلمة السر تاني", text: $confirm)
                            .textContentType(.newPassword)
                            .accessibilityIdentifier("recoveryCode.confirm")
                    } else {
                        SecureField("كلمة السر تاني", text: $confirm)
                            .textContentType(.newPassword)
                            .accessibilityIdentifier("recoveryCode.confirm")
                    }
                }
                .listRowBackground(Theme.card)

                if let problem {
                    KitSection {
                        Text(problem)
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                            .accessibilityIdentifier("recoveryCode.problem")
                    }
                    .listRowBackground(Theme.card)
                }

                if let note {
                    KitSection {
                        Text(note)
                            .font(.system(size: 12))
                            .foregroundColor(done ? Theme.green : Theme.red)
                            .accessibilityIdentifier("recoveryCode.note")
                    }
                    .listRowBackground(Theme.card)
                }

                KitSection {
                    PrimaryButton(title: "غيّر كلمة السر", enabled: !busy && problem == nil) {
                        Task { await submit() }
                    }
                    if done {
                        Button("رجوع لتسجيل الدخول") { dismiss() }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .navigationTitle("استرجاع بكود")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func submit() async {
        busy = true
        note = nil
        let reply = await model.redeemRecoveryCode(code: code, password: password)
        done = reply == nil
        note = reply ?? RecoveryCode.success
        if done { code = ""; password = ""; confirm = "" }
        busy = false
    }
}
