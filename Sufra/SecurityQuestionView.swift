import SwiftUI

/// سؤال الأمان: هو بيكتب السؤال والجواب، وبيدخل كلمة السر الحالية مرة واحدة لأن اللي بيتشفّر هو
/// الإيميل وكلمة السر، والتطبيق مش بيحتفظ بكلمة السر بعد الدخول. السيرفر ما بيشوفش لا الجواب ولا
/// كلمة السر.
struct SecurityQuestionView: View {
    @EnvironmentObject var model: AppModel

    @State private var question = ""
    @State private var answer = ""
    @State private var password = ""
    @State private var busy = false
    @State private var note: String?
    @State private var saved = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("سؤال الأمان") {
                    TextField("اكتب سؤالك بكلامك", text: $question)
                        .accessibilityIdentifier("security.question")
                    SecureField("الجواب", text: $answer)
                        .accessibilityIdentifier("security.answer")
                    SecureField("كلمة السر الحالية", text: $password)
                        .textContentType(.password)
                        .accessibilityIdentifier("security.password")
                    Text("الجواب لازم ٨ حروف على الأقل. الجواب القصير بيتخمّن بسهولة، والباقي على السيرفر مجرد نص مشفّر.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                    PrimaryButton(title: "احفظ السؤال",
                                  enabled: !busy && !question.isEmpty && !answer.isEmpty && !password.isEmpty) {
                        Task { await save() }
                    }
                }
                .listRowBackground(Theme.card)

                if let note {
                    KitSection {
                        Text(note)
                            .font(.system(size: 13))
                            .foregroundColor(saved ? Theme.green : Theme.red)
                    }
                    .listRowBackground(Theme.card)
                }

                KitSection {
                    Text("لو نسيت كلمة السر، هتكتب اسمك في شاشة الدخول وتجاوب سؤالك، والتطبيق بيفتح الحساب من غير ما حد يشوف كلمة السر.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
            }
            .navigationTitle("سؤال الأمان")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func save() async {
        busy = true
        note = nil
        let problem = await model.saveSecurityKey(question: question, answer: answer, password: password)
        note = problem ?? "تم. سؤال الأمان محفوظ، وتقدر تدخل بيه لو نسيت كلمة السر."
        saved = problem == nil
        if saved { password = ""; answer = "" }
        busy = false
    }
}
