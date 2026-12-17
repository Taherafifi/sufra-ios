import SwiftUI

/// حسابي: who you are signed in as, and the way out of the app. Signing out lives
/// here and only here, behind a screen that says what it does — never on a
/// working screen where it can be hit by mistake.
struct AccountView: View {
    @EnvironmentObject var model: AppModel
    @State private var askSignOut = false

    private var isOfficer: Bool { model.member?.role == "officer" }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("الحساب") {
                    HStack {
                        Text("الاسم").font(.system(size: 13)).foregroundColor(Theme.muted)
                        Spacer()
                        Text(model.member?.displayName ?? "—")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }
                    HStack {
                        Text("الدور").font(.system(size: 13)).foregroundColor(Theme.muted)
                        Spacer()
                        Text(model.member?.roleArabic ?? "—")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }
                    HStack {
                        Text("الكتيبة").font(.system(size: 13)).foregroundColor(Theme.muted)
                        Spacer()
                        Text(model.member?.battalionName ?? "—")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }
                }

                .listRowBackground(Theme.card)

                KitSection {
                    NavigationLink {
                        SecurityQuestionView()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "questionmark.circle")
                                .font(.system(size: 14))
                                .foregroundColor(Theme.terra)
                            Text("سؤال الأمان")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                        }
                    }
                    .accessibilityIdentifier("account.securityQuestion")
                }
                .listRowBackground(Theme.card)

                KitSection {
                    NavigationLink {
                        ChangeEmailView()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "envelope")
                                .font(.system(size: 14))
                                .foregroundColor(Theme.terra)
                            Text("تغيير إيميل الدخول")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                        }
                    }
                    .accessibilityIdentifier("account.changeEmail")
                }
                .listRowBackground(Theme.card)

                if isOfficer || OfficerEngine.officerID(model.doc, member: model.member) != nil {
                    KitSection {
                        NavigationLink {
                            OfficerView()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "person.text.rectangle")
                                    .font(.system(size: 14))
                                    .foregroundColor(Theme.terra)
                                Text("كشف حسابي")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                            }
                        }
                        .accessibilityIdentifier("account.statement")
                    }

                    .listRowBackground(Theme.card)
                }

                KitSection {
                    Button {
                        askSignOut = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14))
                            Text("خروج من الحساب")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundColor(Theme.red)
                    }
                    .accessibilityIdentifier("account.signOut")
Text("الخروج بيقفل الجلسة على الجهاز ده، والبيانات بتفضل على حساب الكتيبة.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
}

                .listRowBackground(Theme.card)

                // which build he is testing: read from the bundle, so it cannot disagree with the
                // binary that is running
                KitSection {
                    HStack {
                        Text("نسخة البرنامج")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                        Spacer()
                        Text(AppVersion.line)
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("account.version")
                    }
                }

                .listRowBackground(Theme.card)
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .accessibilityIdentifier("account.root")
        }
        .navigationTitle("حسابي")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("تخرج من الحساب؟", isPresented: $askSignOut, titleVisibility: .visible) {
            Button("خروج", role: .destructive) { model.signOut() }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("هتحتاج تسجل دخول تاني في المرة الجاية.")
        }
    }
}


/// تغيير إيميل الدخول: كلمة السر الحالية الأول، ولو صحت بس بتظهر خانتين للإيميل الجديد.
/// الخطوة الأولى ما بتفتحش التانية غير لما السيرفر يقول إن كلمة السر صح.
struct ChangeEmailView: View {
    @EnvironmentObject var model: AppModel

    @State private var password = ""
    @State private var newEmail = ""
    @State private var confirm = ""
    @State private var verified = false
    @State private var busy = false
    @State private var note: String?
    @State private var done = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("كلمة السر الحالية") {
                    SecureField("كلمة السر الحالية", text: $password)
                        .textContentType(.password)
                        .disabled(verified || busy)
                        .accessibilityIdentifier("changeEmail.password")
                    if !verified {
                        PrimaryButton(title: "تأكيد كلمة السر", enabled: !busy && !password.isEmpty) {
                            Task { await verify() }
                        }
                    } else {
                        Text("كلمة السر صح. اكتب الإيميل الجديد.")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.green)
                    }
                }
                .listRowBackground(Theme.card)

                if verified {
                    KitSection("الإيميل الجديد") {
                        TextField("الإيميل الجديد", text: $newEmail)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("changeEmail.new")
                        TextField("الإيميل الجديد تاني", text: $confirm)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("changeEmail.confirm")
                        PrimaryButton(title: "غيّر الإيميل", enabled: !busy && !newEmail.isEmpty && !confirm.isEmpty) {
                            Task { await change() }
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                if let note {
                    KitSection {
                        Text(note)
                            .font(.system(size: 13))
                            .foregroundColor(done ? Theme.green : Theme.red)
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .navigationTitle("تغيير الإيميل")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func verify() async {
        busy = true
        note = nil
        if let problem = await model.checkPassword(password) {
            note = problem
        } else {
            verified = true
        }
        busy = false
    }

    private func change() async {
        busy = true
        note = nil
        let problem = await model.changeEmail(currentPassword: password, newEmail: newEmail, confirm: confirm)
        note = problem
        done = problem?.hasPrefix("تم.") == true
        if done { password = ""; newEmail = ""; confirm = "" }
        busy = false
    }
}
