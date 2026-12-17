import SwiftUI

/// انضمام بدعوة: an account that is signed in but not tied to a battalion yet puts the code in
/// here. The same rule as the web app's gate: twelve letters and digits, and a code is used once.
struct JoinBattalionView: View {
    @EnvironmentObject var model: AppModel

    @State private var code = ""
    @State private var joining = false
    @State private var note = ""

    private var problem: String? {
        code.trimmingCharacters(in: .whitespaces).isEmpty ? nil : InvitesEngine.codeProblem(code)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("حسابك مش مربوط بكتيبة")
                    .font(.system(size: 18, weight: .bold)).foregroundColor(Theme.label)
                Text("اكتب كود الدعوة اللي المسؤول بعتهولك، أو كود الكتيبة لو بتبدأ كتيبة جديدة.")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                FieldRow(label: "الكود", text: $code, latin: true, placeholder: "XXXX-XXXX-XXXX")
                if let problem {
                    Text(problem).font(.system(size: 11)).foregroundColor(Theme.red)
                        .multilineTextAlignment(.center)
                }
                PrimaryButton(title: joining ? "بيتحقق..." : "انضم للكتيبة",
                              enabled: !joining && problem == nil && !code.isEmpty) {
                    Task { await join() }
                }
                if !note.isEmpty {
                    Text(note).font(.system(size: 12)).foregroundColor(Theme.red)
                }
                Button("خروج من الحساب") { model.signOut() }
                    .font(.system(size: 13)).foregroundColor(Theme.muted)
            }
            .padding(20)
        }
    }

    private func join() async {
        joining = true
        defer { joining = false }
        note = ""
        if !(await model.joinWithCode(code)) {
            note = model.error ?? "الكود ما اتقبلش. جرّب تاني."
        }
    }
}
