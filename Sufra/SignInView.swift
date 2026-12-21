import SwiftUI

/// الدخول: the three ways in the web gate offers — an account that exists, a new battalion, or
/// joining one by invitation — in the shape the designer drew: the content sitting in the optical
/// middle rather than stacked at the top, a field that reads as a field against the white card,
/// quiet icons, and one button that is solid the moment it can be pressed.
///
/// A new account needs a code before it needs a password, exactly as on the web: the code is asked
/// for first, checked against the server, and only then do the email and password appear — the code
/// travels with the signup as `batt_code`. The calls live in SignUp.swift.
/// جهة الاتصال بالمطور. الرابط منقول حرف بحرف من app-sync.js:54 (WA_DEV)، ومش مبني من رقم
/// مكتوب هنا، عشان ما يبقاش فيه مصدرين للرقم يختلفوا.
enum DevContact {
    static let whatsapp = "https://wa.me/201123017448?text=%D8%A7%D9%84%D8%B3%D9%84%D8%A7%D9%85%20%D8%B9%D9%84%D9%8A%D9%83%D9%85%D8%8C%20%D8%A3%D9%86%D8%A7%20%D8%B9%D8%A7%D9%8A%D8%B2%20%D8%A3%D8%AF%D8%AE%D9%84%20%D8%B9%D9%84%D9%89%20%D8%B3%D9%81%D8%B1%D8%A9%20%D9%88%D9%85%D8%AD%D8%AA%D8%A7%D8%AC%20%D9%83%D9%88%D8%AF%20%D8%A7%D9%84%D9%83%D8%AA%D9%8A%D8%A8%D8%A9%20%D9%84%D9%88%20%D8%B3%D9%85%D8%AD%D8%AA"
}

struct SignInView: View {
    @EnvironmentObject var model: AppModel

    private enum Mode: Int {
        case signIn, newBattalion, join

        var title: String {
            switch self {
            case .signIn: return "دخول"
            case .newBattalion: return "كتيبة جديدة"
            case .join: return "انضمام بدعوة"
            }
        }

        var codeLabel: String { self == .newBattalion ? "كود الكتيبة" : "كود الدعوة" }

        var submitTitle: String {
            switch self {
            case .signIn: return "دخول"
            case .newBattalion: return "إنشاء الكتيبة"
            case .join: return "انضمام"
            }
        }
    }

    private enum Field { case code, email, emailAgain, password, passwordAgain, battalion, name }

    @State private var mode: Mode = .signIn
    @State private var step = 1
    @State private var code = ""
    @State private var email = ""
    @State private var password = ""
    /// The second copy of each, typed again at signup. A mistyped address at signup is an account
    /// nobody can open, and it costs the battalion a code to find out, so the two have to agree
    /// before anything is sent.
    @State private var emailAgain = ""
    @State private var passwordAgain = ""
    @State private var battalionName = ""
    @State private var myName = ""
    @State private var reveal = false
    /// بوّابة واحدة لكل مسارات الدخول: الضغطة التانية أثناء الشغل مابتعملش حاجة
    @State private var gate = TapGate()

    private var busy: Bool { gate.busy }
    @State private var note = ""
    /// «نسيت كلمة السر»: its own answer, kept on the card under the password field
    @State private var resetNote = ""
    @State private var resetSent = false
    @State private var resetBusy = false
    @FocusState private var focused: Field?

    @State private var showRecovery = false
    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        header
                        sheet
                        submit
                        footer
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, SignInView.topGap)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity)
                    .id(SignInView.topAnchor)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: mode) { _ in
                    // The card's height changes with the tab. The keyboard was left open on a
                    // field the new tab does not draw, and the scroll offset stayed where the
                    // keyboard had pushed it, so the card's top edge went under the screen edge
                    // and its rounded border was cut. Both go here: the field lets go, and the
                    // block returns to the top.
                    focused = nil
                    proxy.scrollTo(SignInView.topAnchor, anchor: .top)
                }
            }
        }
        .accessibilityIdentifier("signin.root")
        .sheet(isPresented: $showRecovery) {
            NavigationStack { RecoveryCodeView() }
                .environmentObject(model)
        }
    }

    /// Where the block starts on the screen. It is a fixed gap, not a centring: the card changes
    /// height with the tab, and centring the block against the screen moved the card's top edge by
    /// half of every change, which is the jump he saw between دخول and كتيبة جديدة. The top edge
    /// now stays put and only the bottom of the block moves. 52 is the panel's own position: its
    /// logo starts 13% down a 852pt screen, which is 52 under the status bar.
    private static let topGap: CGFloat = 52
    private static let topAnchor = "signin.top"

    // MARK: the top of the screen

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
        .padding(.bottom, 4)
    }

    // MARK: the card

    private var sheet: some View {
        WhiteCard {
            PillTabs(tabs: [Mode.signIn.title, Mode.newBattalion.title, Mode.join.title],
                     selected: modeBinding)
                .accessibilityIdentifier("signin.modes")

            if mode == .signIn {
                emailField
                passwordField
                forgotLine
            } else if step == 1 {
                codeField
                if let problem = codeProblem {
                    problemLine(problem)
                }
            } else {
                codeLine
                emailField
                emailAgainField
                passwordField
                passwordAgainField
                if mode == .newBattalion {
                    plainField(label: "اسم الكتيبة", text: $battalionName, placeholder: "اسم الكتيبة",
                               focus: .battalion)
                    plainField(label: "اسمك", text: $myName, placeholder: "اسمك", focus: .name)
                }
            }

            if model.isLockedOut {
                problemLine(model.lockoutMessage)
                    .accessibilityIdentifier("signin.lockout")
            } else if let err = model.error {
                problemLine(err)
                    .accessibilityIdentifier("signin.error")
            }
            if !note.isEmpty {
                problemLine(note)
                    .accessibilityIdentifier("signin.note")
            }
        }
    }

    private var modeBinding: Binding<Int> {
        Binding(get: { mode.rawValue },
                set: { raw in
                    mode = Mode(rawValue: raw) ?? .signIn
                    step = 1
                    code = ""
                    emailAgain = ""
                    password = ""
                    passwordAgain = ""
                    note = ""
                    resetNote = ""
                    model.error = nil
                })
    }

    private var codeProblem: String? {
        code.trimmingCharacters(in: .whitespaces).isEmpty ? nil : InvitesEngine.codeProblem(code)
    }

    // MARK: fields

    private var codeField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(mode.codeLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 8) {
                TextField("XXXX-XXXX-XXXX", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled(true)
                    .keyboardType(.asciiCapable)
                    .environment(\.layoutDirection, .leftToRight)
                    .focused($focused, equals: .code)
                    .accessibilityIdentifier("signin.code")
                Image(systemName: "key")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
            }
            .font(.system(size: 16))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
            // نفس رابط الويب بالحرف: app-sync.js:54 (WA_DEV) — نفس الرقم ونفس الرسالة المرمّزة.
            if let dev = URL(string: DevContact.whatsapp) {
                Link(destination: dev) {
                    Text("مش معاك كود؟ كلّم المطور")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                .accessibilityIdentifier("signin.devWhatsApp")
            }
        }
    }

    private var codeLine: some View {
        HStack(spacing: 6) {
            Text(mode.codeLabel)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Text(InvitesEngine.display(InvitesEngine.normalise(code)))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
            Spacer(minLength: 0)
            Button("تغيير") {
                step = 1
                note = ""
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.terra)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
    }

    private var emailField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("الإيميل")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 8) {
                TextField("name@example.com", text: $email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($focused, equals: .email)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("signin.email")
                Image(systemName: "envelope")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
            }
            .font(.system(size: 16))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
            if let why = emailShapeProblem {
                Text(why)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("signin.emailShape")
            }
        }
    }

    private var passwordField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("كلمة السر")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 8) {
                Image(systemName: "lock")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                Group {
                    if reveal {
                        TextField("••••••••", text: $password)
                    } else {
                        SecureField("••••••••", text: $password)
                    }
                }
                .textContentType(.password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .focused($focused, equals: .password)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityIdentifier("signin.password")
                Button {
                    reveal.toggle()
                } label: {
                    Image(systemName: reveal ? "eye.slash" : "eye")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("signin.reveal")
            }
            .font(.system(size: 16))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
        }
    }

    /// The address typed a second time. It is compared without case and without the spaces a paste
    /// brings, because that is how the server reads an address; nothing else is folded.
    private var emailAgainField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("الإيميل تاني")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 8) {
                TextField("name@example.com", text: $emailAgain)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($focused, equals: .emailAgain)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("signin.emailAgain")
                Image(systemName: "envelope")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
            }
            .font(.system(size: 16))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
            if emailAgainMismatch {
                Text("الإيميلين مش زي بعض — اتأكد من الإيميل فوق")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.red)
                    .accessibilityIdentifier("signin.emailMismatch")
            }
        }
    }

    /// The password typed a second time. It has no reveal control of its own on purpose: a reveal
    /// that could copy one field into the other would defeat the point of typing it twice.
    private var passwordAgainField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("كلمة السر تاني")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 8) {
                Image(systemName: "lock")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                SecureField("••••••••", text: $passwordAgain)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .focused($focused, equals: .passwordAgain)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("signin.passwordAgain")
            }
            .font(.system(size: 16))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
            if passwordAgainMismatch {
                Text("كلمتي السر مش زي بعض — اتأكد من كلمة السر فوق")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.red)
                    .accessibilityIdentifier("signin.passwordMismatch")
            }
        }
    }

    /// Only an address that has been typed twice and differs is called a mismatch: an empty second
    /// field is not an error yet, it is a field he has not reached.
    private var emailAgainMismatch: Bool {
        let a = email.trimmingCharacters(in: .whitespaces).lowercased()
        let b = emailAgain.trimmingCharacters(in: .whitespaces).lowercased()
        return !a.isEmpty && !b.isEmpty && a != b
    }

    private var passwordAgainMismatch: Bool {
        !password.isEmpty && !passwordAgain.isEmpty && password != passwordAgain
    }

    private func plainField(label: String, text: Binding<String>, placeholder: String,
                            focus: Field) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
            TextField(placeholder, text: text)
                .font(.system(size: 16))
                .foregroundColor(Theme.label)
                .focused($focused, equals: focus)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1))
        }
    }

    // MARK: نسيت كلمة السر

    /// The web gate's own line, in the same place and the same words: a quiet control under the
    /// password field, and the answer written here on the card rather than thrown at the top of
    /// the screen. The sentence for a sent mail never says whether the address is registered.
    private var forgotLine: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Button {
                    Task { await sendReset() }
                } label: {
                    HStack(spacing: 5) {
                        if resetBusy {
                            ProgressView().controlSize(.mini).tint(Theme.terra)
                        }
                        Text("نسيت كلمة السر؟")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(resetBusy ? Theme.muted : Theme.terra)
                }
                .buttonStyle(.plain)
                .disabled(resetBusy || !SignInRules.resetReady(email))
                .accessibilityIdentifier("signin.forgot")
            }
            Button {
                showRecovery = true
            } label: {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Text("عندك كود استرجاع من مسؤول الكتيبة؟")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("signin.recovery")
            if !resetNote.isEmpty {
                Text(resetNote)
                    .font(.system(size: 12))
                    .foregroundColor(resetSent ? Theme.green : Theme.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 9)
                        .fill((resetSent ? Theme.green : Theme.red).opacity(0.08)))
                    .accessibilityIdentifier("signin.resetNote")
            }
        }
    }

    private func sendReset() async {
        guard !resetBusy else { return }
        resetBusy = true
        resetNote = ""
        focused = nil
        if let problem = await model.sendPasswordReset(email: email) {
            resetSent = false
            resetNote = problem
        } else {
            resetSent = true
            // the link in that message opens سُفرة في المتصفح, not a screen inside the app: saying
            // «رابط تغيير كلمة السر» alone sent him looking for a screen that does not exist (١٨٨)
            resetNote = "لو الإيميل مسجّل هتوصلك رسالة فيها رابط تغيير كلمة السر (بص في السبام/Junk). الرابط بيفتح سُفرة في المتصفح — التطبيق مابيغيّرش كلمة السر من الرسالة."
        }
        resetBusy = false
    }

    private func problemLine(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(Theme.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.red.opacity(0.08)))
    }

    // MARK: the button

    private var submit: some View {
        Button {
            Task { await go() }
        } label: {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(canSend ? Theme.onAction : Theme.muted) }
                Text(submitTitle)
                    .font(.system(size: 17, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .foregroundColor(canSend ? Theme.onAction : Theme.muted)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(canSend ? Theme.action : Theme.card2)
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSend || busy || model.isLockedOut)
        .accessibilityIdentifier("signin.submit")
    }

    private var submitTitle: String {
        if mode == .signIn { return Mode.signIn.submitTitle }
        return step == 1 ? "التالي" : mode.submitTitle
    }

    /// شكل الإيميل قبل الإرسال (١٧٧). السيرفر بيفحصه برضه، بس الزرار ما يوعدش بمحاولة
    /// شكلها غلط من الأول: الرسالة عربي والتلميح تحت الخانة، وما بيتمنعش أي إيميل سليم.
    /// شرط واحد لكل حالة: نص فيه @ واحدة، وحاجة قبلها، ونقطة بعدها في الدومين، ومن غير مسافات.
    private var emailShapeProblem: String? {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains(" ") || trimmed.contains("\u{00A0}") {
            return "الإيميل ما فيهوش مسافات."
        }
        let parts = trimmed.components(separatedBy: "@")
        guard parts.count == 2 else {
            return "الإيميل لازم فيه علامة @ واحدة."
        }
        let local = parts[0]
        let domain = parts[1]
        guard !local.isEmpty else { return "مكتوب @ من غير اسم قبلها." }
        guard !domain.isEmpty else { return "مكتوب @ من غير دومين بعدها." }
        let labels = domain.components(separatedBy: ".")
        guard labels.count >= 2, labels.allSatisfy({ !$0.isEmpty }) else {
            return "الدومين ناقص: اكتبه زي example.com."
        }
        guard let tld = labels.last, tld.count >= 2 else {
            return "آخر الدومين لازم يكون حرفين على الأقل."
        }
        return nil
    }

    private var canSend: Bool {
        if mode == .signIn {
            return !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
                && emailShapeProblem == nil
        }
        if step == 1 {
            return !code.trimmingCharacters(in: .whitespaces).isEmpty && codeProblem == nil
        }
        let base = !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty
            && !emailAgain.trimmingCharacters(in: .whitespaces).isEmpty && !passwordAgain.isEmpty
            && !emailAgainMismatch && !passwordAgainMismatch
        let shaped = base && emailShapeProblem == nil
        if mode == .newBattalion {
            return shaped && !battalionName.trimmingCharacters(in: .whitespaces).isEmpty
                && !myName.trimmingCharacters(in: .whitespaces).isEmpty
        }
        return shaped
    }

    private var footer: some View {
        Text("نفس حساب سفرة اللي بتستخدمه على الويب")
            .font(.system(size: 12))
            .foregroundColor(Theme.muted)
            .padding(.top, 4)
    }

    // MARK: what the button does

    private func go() async {
        // الضغطة التانية بتلاقي البوّابة مقفولة وبترجع: مفيش محاولتين على نت بطيء
        guard gate.take() else { return }
        defer { gate.release() }
        focused = nil
        note = ""
        if mode == .signIn {
            await model.signIn(email: email.trimmingCharacters(in: .whitespaces),
                               password: password, captcha: nil)
            return
        }
        if step == 1 {
            await checkCode()
            return
        }
        let clean = InvitesEngine.normalise(code)
        switch await model.signUp(email: email.trimmingCharacters(in: .whitespaces),
                                  password: password, code: clean) {
        case .signedIn:
            SignUpIntent.clear()
            if mode == .newBattalion {
                let ok = await model.registerBattalion(
                    code: clean,
                    name: battalionName.trimmingCharacters(in: .whitespaces),
                    myName: myName.trimmingCharacters(in: .whitespaces))
                if !ok { note = model.error ?? "الكتيبة ما اتعملتش. جرّب تاني." }
            } else {
                if !(await model.joinWithCode(clean)) {
                    note = model.error ?? "الكود ما اتقبلش. جرّب تاني."
                }
            }
        case .signedInExisting(let address):
            // The address already had an account, so the password just typed opened that account
            // rather than making a new one. The code is not spent here on purpose. The line is
            // carried on the model because this screen is replaced the moment the session exists.
            model.notice = "الإيميل " + address
                + " كان مسجل قبل كده، فده نفس الحساب مش حساب جديد — لحساب جديد استخدم إيميل تاني،"
                + " ولو نسيت كلمة السر اطلبها من «نسيت كلمة السر»."
        case .confirmEmail(let address):
            // الكود بيتحفظ: الحساب موجود والكود لسه ما اتستخدمش، وإغلاق التطبيق قبل التأكيد كان
            // بيضيّعه، والرجوع بعد التأكيد بيحصل على شاشة دخول مالهاش خانة كود.
            let pending = SignUpIntent.Pending(code: clean,
                                               mode: mode == .newBattalion ? "newBattalion" : "join",
                                               email: address)
            SignUpIntent.save(pending)
            note = "تم إرسال رسالة تأكيد إلى \(address). افتحها واضغط الرابط (لو ما لقيتهاش بص في السبام)، وبعدها ارجع سجّل دخول — الكود محفوظ، مش هتحتاج تكتبه تاني."
        case .failed(let message):
            note = message
        }
    }

    /// Step one of the two code paths: ask the server what this code is before asking for a
    /// password, so a battalion code is never typed into the invitation flow or the other way round.
    private func checkCode() async {
        if let problem = InvitesEngine.codeProblem(code) {
            note = problem
            return
        }
        let clean = InvitesEngine.normalise(code)
        switch await model.codeKind(clean) {
        // the two the screen can answer itself: a live code of the other kind
        case .battalion where mode == .join:
            note = "الكود ده كود كتيبة جديدة، استخدم «كتيبة جديدة»."
        // the `where` is on each pattern, not on the last one: written as `.deputy, .officer where
        // mode == .newBattalion` it bound only to `.officer`, so a deputy's invite code in join mode
        // was answered with «use join» and never reached the case below that moves the screen on
        case .deputy where mode == .newBattalion,
             .officer where mode == .newBattalion:
            note = "الكود ده كود دعوة، استخدم «انضمام بدعوة»."
        // a live code of the right kind: the only three that move the screen on
        case .battalion, .deputy, .officer:
            code = clean
            step = 2
        // four different answers, four different sentences: a man who reuses a spent code was
        // being told his code was wrong, which sends him to the manager for a code he already has
        case .unknown:
            note = "الكود ده مش موجود. اتأكد منه، أو اطلب كود جديد من المسؤول."
        case .used:
            note = "الكود ده اتستخدم قبل كده — كل كود بيفتح حساب واحد بس. اطلب كود جديد من المسؤول."
        case .expired:
            note = "الكود ده انتهت صلاحيته. اطلب كود جديد من المسؤول."
        case .empty:
            note = "اكتب الكود الأول."
        case .unrecognised:
            note = "السيرفر رد برد مش مفهوم للتطبيق. جرّب تاني، ولو فضل كده كلّم المسؤول."
        case .unreachable:
            note = "مش عارفين نتأكد من الكود دلوقتي — النت قطع أو السيرفر ما ردّش. جرّب تاني."
        }
    }
}
