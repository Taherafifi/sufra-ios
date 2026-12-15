import SwiftUI

struct SignInView: View {
    @EnvironmentObject var model: AppModel

    @State private var email = ""
    @State private var password = ""
    @State private var captchaToken: String?
    @State private var captchaError: String?
    @State private var captchaReload = 0
    @State private var captchaStatus = "start"
    @FocusState private var focused: Field?

    private enum Field { case email, password }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    fields
                    if let err = model.error {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("signin.error")
                    }
                    submit
                    if Config.captchaRequired { captcha }
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 46)
                .padding(.bottom, 28)
            }
        }
        .accessibilityIdentifier("signin.root")
        .onChange(of: model.error) { value in
            if value != nil {
                // Turnstile tokens are single use: get a fresh one for the next try.
                captchaToken = nil
                captchaReload += 1
            }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: Theme.terra.opacity(0.18), radius: 12, y: 6)
            Text("سفرة")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(Theme.terra)
            Text("مخزون ووجبات وقفل يومية")
                .font(.system(size: 14))
                .foregroundColor(Theme.muted)
        }
        .padding(.bottom, 8)
    }

    private var fields: some View {
        VStack(spacing: 12) {
            field(title: "الإيميل") {
                TextField("name@example.com", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($focused, equals: .email)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("signin.email")
            }
            field(title: "كلمة السر") {
                SecureField("••••••••", text: $password)
                    .textContentType(.password)
                    .focused($focused, equals: .password)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("signin.password")
            }
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func field<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            content()
                .font(.system(size: 16))
                .foregroundColor(Theme.label)
                .padding(.vertical, 9)
                .padding(.horizontal, 12)
                .background(Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var submit: some View {
        Button(action: send) {
            HStack(spacing: 8) {
                if model.loading { ProgressView().tint(.white) }
                Text("دخول")
                    .font(.system(size: 17, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(canSend ? Theme.terra : Theme.terra.opacity(0.45))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .disabled(!canSend || model.loading)
        .accessibilityIdentifier("signin.submit")
    }

    private var canSend: Bool {
        !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
    }

    private var captcha: some View {
        VStack(spacing: 4) {
            CaptchaView(
                reloadToken: captchaReload,
                onToken: { token in
                    captchaToken = token
                    captchaError = nil
                },
                onError: { message in
                    // Never show a raw code to the user.
                    captchaError = "التحقق لسه ما خلصش. اضغط المربع فوق، ولو ما ظهرش استنى ثانية."
                },
                onStatus: { status in
                    captchaStatus = status
                }
            )
            .frame(height: 84)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            Text(captchaToken != nil ? "تم التحقق ✓" : (captchaError ?? "تأكيد إنك مش روبوت"))
                .font(.system(size: 11))
                .foregroundColor(captchaToken != nil ? Theme.green : Theme.muted)
                .accessibilityIdentifier("signin.captcha.status")
        }
        .padding(.top, 4)
    }

    private var footer: some View {
        Text("نفس حساب سفرة اللي بتستخدمه على الويب")
            .font(.system(size: 12))
            .foregroundColor(Theme.muted)
            .padding(.top, 10)
    }

    private func send() {
        focused = nil
        if Config.captchaRequired && captchaToken == nil {
            captchaError = "استنى ثانية لحد ما التحقق يخلص وجرّب تاني."
            return
        }
        let mail = email.trimmingCharacters(in: .whitespaces)
        Task { await model.signIn(email: mail, password: password, captcha: captchaToken) }
    }
}
