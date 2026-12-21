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
    /// الجواب مخفي وهو بيكتبه، والزرار اللي بيفتحه مقصود: الغلطة في سطر مخفي مش بتتشاف.
    @State private var showAnswer = false
    @State private var showPassword = false

    private var answerProblem: String? {
        answer.isEmpty ? nil : SecurityKeyCrypto.answerProblem(answer)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("سؤال الأمان") {
                    TextField("اكتب سؤالك بكلامك", text: $question)
                        .accessibilityIdentifier("security.question")
                    HStack(spacing: 8) {
                        if showAnswer {
                            TextField("الجواب", text: $answer)
                                .accessibilityIdentifier("security.answer")
                        } else {
                            SecureField("الجواب", text: $answer)
                                .accessibilityIdentifier("security.answer")
                        }
                        Button {
                            showAnswer.toggle()
                        } label: {
                            Image(systemName: showAnswer ? "eye.slash" : "eye")
                                .foregroundColor(Theme.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("security.answerReveal")
                    }
                    HStack(spacing: 8) {
                        if showPassword {
                            TextField("كلمة السر الحالية", text: $password)
                                .textContentType(.password)
                                .accessibilityIdentifier("security.password")
                        } else {
                            SecureField("كلمة السر الحالية", text: $password)
                                .textContentType(.password)
                                .accessibilityIdentifier("security.password")
                        }
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                                .foregroundColor(Theme.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("security.passwordReveal")
                    }
                    if let answerProblem {
                        Text(answerProblem)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.red)
                            .accessibilityIdentifier("security.answerProblem")
                    } else {
                        Text("الجواب لازم 8 حروف على الأقل. الجواب القصير بيتخمّن بسهولة، والباقي على السيرفر مجرد نص مشفّر.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    PrimaryButton(title: "احفظ السؤال",
                                  enabled: !busy && !question.isEmpty && answerProblem == nil
                                      && !answer.isEmpty && !password.isEmpty) {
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
