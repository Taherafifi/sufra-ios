import SwiftUI

/// الدخول بسؤال الأمان: الاسم زي ما هو في الكتيبة، وبعدين السؤال، وبعدين الجواب.
/// الفك كله على الجهاز: السيرفر بيرجّع نص مشفّر، والجواب الغلط بيفشل في الفك نفسه، فمفيش
/// «قريب من الصح» ومفيش تفاصيل تقنية تطلع له.
struct RecoveryView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var rows: [AppModel.RecoveryRow] = []
    @State private var picked: AppModel.RecoveryRow?
    @State private var answer = ""
    @State private var showAnswer = false
    @State private var busy = false
    @State private var note: String?
    /// العدّاد على الجهاز مش في الشاشة: قفل الشيت وفتحه تاني ما بيرجّعوش صفر
    @State private var tries = RecoveryLock.tries()
    @State private var lockedAt = RecoveryLock.lockedAt()
    @State private var searched = false

    private var locked: Bool { RecoveryLock.locked(tries: tries, lockedAt: lockedAt, now: Date()) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                KitSection("اسمك في الكتيبة") {
                    TextField("الاسم زي ما هو في الكتيبة", text: $name)
                        .accessibilityIdentifier("recovery.name")
                    PrimaryButton(title: "دوّر", enabled: !busy && !name.isEmpty) {
                        Task { await search() }
                    }
                }
                .listRowBackground(Theme.card)

                if searched && rows.isEmpty && note == nil {
                    KitSection {
                        Text("مفيش حساب بالاسم ده، أو الحساب ملوش سؤال أمان متسجل. كلّم القائد.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                    }
                    .listRowBackground(Theme.card)
                }

                if rows.count > 1 {
                    KitSection("فيه أكتر من واحد بالاسم ده") {
                        ForEach(rows) { row in
                            Button {
                                picked = row
                                note = nil
                            } label: {
                                HStack {
                                    Text(row.displayName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Theme.label)
                                    Spacer()
                                    if picked?.id == row.id {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(Theme.terra)
                                    }
                                }
                            }
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                if let row = picked ?? (rows.count == 1 ? rows.first : nil) {
                    KitSection("سؤال الأمان") {
                        Text(row.question)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.label)
                            .accessibilityIdentifier("recovery.question")
                        HStack(spacing: 8) {
                            if showAnswer {
                                TextField("الجواب", text: $answer)
                                    .disabled(locked)
                                    .accessibilityIdentifier("recovery.answer")
                            } else {
                                SecureField("الجواب", text: $answer)
                                    .disabled(locked)
                                    .accessibilityIdentifier("recovery.answer")
                            }
                            Button {
                                showAnswer.toggle()
                            } label: {
                                Image(systemName: showAnswer ? "eye.slash" : "eye")
                                    .foregroundColor(Theme.muted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("recovery.answerReveal")
                        }
                        PrimaryButton(title: "ادخل", enabled: !busy && !locked && !answer.isEmpty) {
                            Task { await open(row) }
                        }
                        if locked {
                            // العدد من الحدّ نفسه مش مكتوب في الجملة: الجملة قالت ٥ والحد بقى ٢٠
                            Text("قفلنا الشاشة بعد \(RecoveryLock.maxTries) محاولة. استنى ربع ساعة وجرّب تاني، أو كلّم مسؤول الكتيبة.")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.red)
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                if let note {
                    KitSection {
                        Text(note)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .navigationTitle("دخلت بسؤال الأمان")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            RecoveryLock.resetIfExpired(now: Date())
            tries = RecoveryLock.tries()
            lockedAt = RecoveryLock.lockedAt()
        }
    }

    private func search() async {
        busy = true
        note = nil
        picked = nil
        let result = await model.recoveryLookup(name: name)
        rows = result.rows
        note = result.problem
        searched = result.problem == nil
        busy = false
    }

    private func open(_ row: AppModel.RecoveryRow) async {
        busy = true
        note = nil
        switch await model.recoverSignIn(row: row, answer: answer) {
        case .signedIn:
            RecoveryLock.clear()
            dismiss()
        case .wrongAnswer:
            let step = RecoveryLock.afterWrong(tries: tries, now: Date())
            tries = step.tries
            lockedAt = step.lockedAt
            RecoveryLock.record(tries: step.tries, lockedAt: step.lockedAt)
            note = "الجواب مش صح."
            answer = ""
        case .problem(let why):
            // مشكلة شبكة أو عيب عندنا: مش محاولة، وما بتقرّبش القفل
            note = why
        }
        busy = false
    }
}
