import SwiftUI

/// سطر «تصحيح شهر مقفول» من الشاشة: المبلغ والسبب ومين عليه، والسطر بيتكتب في الشهر الجديد بوسمه.
/// فلوس بس — أي خانة كمية بتترفض بالاسم من المحرّك نفسه (`MonthCorrection`).
struct MonthCorrectionSheet: View {
    @EnvironmentObject var model: AppModel
    let closed: MonthCloseEngine.ClosedMonth

    @Environment(\.dismiss) private var dismiss

    @State private var amount = ""
    @State private var reason = ""
    @State private var onDeparted = false
    @State private var reversal = false
    @State private var officerID = ""
    @State private var departedName = ""
    @State private var note = ""

    private var officers: [Officer] { model.doc.officers }

    /// الجملة اللي بتظهر قبل الحفظ لما المبلغ موجب: الشهر المقفول بيتصلح بالعكسي بس، والعكسي هيعمل
    /// إيه بالمبلغ اللي اتكتب. نفس جملة المحرّك (`MonthCorrection.reversalOnlyNote`) — مصدر واحد.
    private var reversalOnlyPreview: String {
        let typed = NumberField.read(amount).value ?? 0
        guard !reversal, typed > 0 else { return "" }
        let rows = DocRows.read(model.rawDoc, onDeparted ? "offGone" : "odue").rows
        let person = onDeparted ? departedName : (officers.first(where: { $0.id == officerID })?.name ?? "")
        let who: ([String: Any]) -> Bool = onDeparted
            ? { (($0["who"] as? String) ?? "") == departedName }
            : { ($0["o"] as? String) == officerID }
        return MonthCorrection.reversalOnlyNote(rows, amount: typed, month: closed.per,
                                                person: person, label: closed.label, who: who)
    }

    var body: some View {
        NavigationView {
            Form {
                Section("السطر") {
                    Text("الشهر المقفول بيتصلح بسطر عكسي بس: بيرجّع تصحيح موجود على " + closed.label
                         + "، والرصيد يرجع زي ما كان.")
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                    TextField("المبلغ بالجنيه", text: $amount)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("correction.amount")
                    TextField("السبب", text: $reason)
                        .accessibilityIdentifier("correction.reason")
                    Toggle("سطر عكسي (يرجّع تصحيح قبله)", isOn: $reversal)
                        .accessibilityIdentifier("correction.reversal")
                }
                Section("على مين") {
                    Toggle("واحد مشي (متصفّى)", isOn: $onDeparted)
                        .accessibilityIdentifier("correction.departed")
                    if onDeparted {
                        TextField("اسم اللي مشي", text: $departedName)
                            .accessibilityIdentifier("correction.departedName")
                    } else {
                        Picker("الضابط", selection: $officerID) {
                            Text("اختار").tag("")
                            ForEach(officers) { o in
                                Text(o.name).tag(o.id)
                            }
                        }
                        .accessibilityIdentifier("correction.officer")
                    }
                }
                if !reversalOnlyPreview.isEmpty {
                    Section {
                        Text(reversalOnlyPreview)
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .accessibilityIdentifier("correction.reversalOnly")
                    }
                }
                if !note.isEmpty {
                    Section {
                        Text(note).font(.system(size: 12)).foregroundColor(Theme.red)
                    }
                }
                Section {
                    Button("اكتب التصحيح") { Task { await save() } }
                        .accessibilityIdentifier("correction.save")
                }
            }
            .navigationTitle("تصحيح شهر مقفول")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("إلغاء") { dismiss() }
                }
            }
        }
    }

    private func save() async {
        var draft = MonthCorrection.Draft()
        draft.month = closed.per
        // الخانة بترفض الإشارة (`NumberField`: الإشارة مش رقم)، فالسطر العكسي بيتكتب بالمبلغ موجب
        // في الخانة وبالسالب في المستند. الحساب هنا، والشاشة ما بتطلبش من حد يكتب «-».
        let typed = NumberField.read(amount).value ?? 0
        draft.amount = reversal ? -abs(typed) : typed
        draft.reason = reason
        draft.reversal = reversal
        if onDeparted {
            draft.departedName = departedName
        } else {
            draft.officerID = officerID
        }
        if let why = await model.writeCorrection(draft) {
            note = why
            return
        }
        dismiss()
    }
}
