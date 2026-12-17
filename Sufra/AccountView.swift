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
                Section {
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
                } header: {
                    Text("الحساب")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)

                if isOfficer || OfficerEngine.officerID(model.doc, member: model.member) != nil {
                    Section {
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

                Section {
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
                } footer: {
                    Text("الخروج بيقفل الجلسة على الجهاز ده، والبيانات بتفضل على حساب الكتيبة.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)

                // which build he is testing: read from the bundle, so it cannot disagree with the
                // binary that is running
                Section {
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
