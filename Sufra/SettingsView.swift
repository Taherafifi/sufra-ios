import SwiftUI

/// الإعدادات: the numbers and names the whole app reads — who holds the Mays and his
/// WhatsApp, the default mais deposit, extra incidentals, the opening drawer figure — plus the
/// backup and the way into the month close.
///
/// There is no manual gas field. It was ignored whenever a cylinder covered the period, so a
/// figure typed into it could read as counted when it was not; gas is distributed from the
/// cylinder over the meals that used it, and gas paid with no cylinder is an ordinary drawer
/// expense.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    /// طريقة العرض: kept on this phone, not in the battalion document.
    @AppStorage(AppMode.storeKey) private var simple = false

    @State private var maisName = ""
    @State private var whatsapp = ""
    @State private var fee = ""

    @State private var cash0 = ""
    @State private var backupDays = ""

    /// what the fields held when the screen opened: a save writes only what he changed, so a figure
    /// somebody else changed in the meantime is not put back to the old one (٥٧)
    @State private var loaded: [String: String] = [:]
    /// one line about the last save, because a save that says nothing reads like a save that failed
    @State private var saved = ""
    /// the edit waiting on a yes after a field was found changed somewhere else
    @State private var clash = false
    @State private var pending: SettingsEdit?

    var body: some View {
        ScreenList("settings.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: SettingsView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection("طريقة العرض") {
                Toggle(isOn: $simple) {
                    Text("الوضع المبسّط").font(.system(size: 13))
                }
                .tint(Theme.terra)
                .accessibilityIdentifier("settings.simpleMode")
                .listRowBackground(Theme.card)
                Text(AppMode.summary(simple: simple))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("البيانات الأساسية") {
                FieldRow(label: "اسم اللي ماسك الميس", text: $maisName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "رقم واتساب المسؤول", text: $whatsapp, keyboard: .phonePad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "أساسي الميس الافتراضي", text: $fee, keyboard: .decimalPad, latin: true,
                         hint: NumberField.read(fee).typedRefusal("أساسي الميس الافتراضي"), digitsOnly: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "رصيد الخزنة الافتتاحي", text: $cash0, keyboard: .decimalPad, latin: true,
                         hint: NumberField.read(cash0).typedRefusal("رصيد الخزنة الافتتاحي"), digitsOnly: true)
                    .listRowBackground(Theme.card)
            }


            KitSection("النثريات") {
                Text("مفيش خانة للغاز: الغاز بيتوزّع من الأنبوبة على الوجبات اللي استخدمته. ولو دفعت غاز من غير أنبوبة، سجّله من شاشة «مصروف» في المزيد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection {
                PrimaryButton(title: "حفظ") { Task { await save() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            KitSection("التنبيهات") {
                NavigationLink { RemindersView() } label: {
                    Text("التنبيهات").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            #if DEBUG
            // نسخة الاختبار بس: على أنهي مشروع شغال، وتبديل العنوان من غير ما يتكتب في الكود
            DebugProjectPicker()
            #endif
            KitSection("النسخة والصيانة") {
                FieldRow(label: "فكّرني بالنسخة كل (أيام)", text: $backupDays, keyboard: .numberPad, latin: true,
                         hint: NumberField.read(backupDays).typedRefusal("فكّرني بالنسخة كل (أيام)", need: .count), digitsOnly: true)
                    .listRowBackground(Theme.card)
                NavigationLink { BackupView() } label: {
                    Text("النسخة الاحتياطية").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("السلة والسجل ودليل الاستخدام ومعالج القفل في «المزيد»، عشان كل حاجة ليها باب واحد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            if !invalidLabels.isEmpty {
                KitSection {
                    Text("الخانات دي لازم تكون أرقام: " + invalidLabels)
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
            }

            if !saved.isEmpty {
                KitSection {
                    Text(saved).font(.system(size: 12)).foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                }
            }


            KitSection {
                Text("تغيير أساسي الميس مش بيغيّر اللي دفعوه، بس بيحدد المطلوب من كل ضابط ليه رقمه الخاص.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("الإعدادات")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .confirmationDialog("فيه خانة اتغيرت من حد تاني",
                            isPresented: $clash, titleVisibility: .visible) {
            Button("اكتب اللي أنا كتبته", role: .destructive) {
                // read at the tap, not after the dialog closes
                if let edit = pending { Task { await write(edit) } }
                pending = nil
            }
            Button("سيبها زي ما هي", role: .cancel) { pending = nil }
        } message: {
            Text(clashLine)
        }
    }

    private func load() {
        guard fee.isEmpty else { return }
        maisName = (model.rawDoc["maisName"] as? String) ?? ""
        whatsapp = (model.rawDoc["wa"] as? String) ?? ""
        fee = Theme.number(model.doc.fee)

        cash0 = Theme.number(model.doc.cash0)
        backupDays = Theme.number((model.rawDoc["backupDays"] as? Double) ?? 7)
        loaded = [
            "maisName": maisName,
            "wa": whatsapp,
            "fee": fee,
            "cash0": cash0,
            "backupDays": backupDays
        ]
    }

    /// The five fields as the save sees them: what the document says now, against what the screen
    /// showed when it opened (٥٧).
    private func edit() -> SettingsEdit {
        SettingsEdit(fields: [
            SettingsEdit.Field(key: "maisName", label: "اسم اللي ماسك الميس", numeric: false,
                               loaded: loaded["maisName"] ?? "", typed: maisName),
            SettingsEdit.Field(key: "wa", label: "رقم واتساب المسؤول", numeric: false,
                               loaded: loaded["wa"] ?? "", typed: whatsapp),
            SettingsEdit.Field(key: "fee", label: "أساسي الميس الافتراضي", numeric: true,
                               loaded: loaded["fee"] ?? "", typed: fee),
            SettingsEdit.Field(key: "cash0", label: "رصيد الخزنة الافتتاحي", numeric: true,
                               loaded: loaded["cash0"] ?? "", typed: cash0),
            SettingsEdit.Field(key: "backupDays", label: "فكّرني بالنسخة كل (أيام)", numeric: true,
                               loaded: loaded["backupDays"] ?? "", typed: backupDays)
        ], current: [
            "maisName": (model.rawDoc["maisName"] as? String) ?? "",
            "wa": (model.rawDoc["wa"] as? String) ?? "",
            "fee": Theme.number(model.doc.fee),
            "cash0": Theme.number(model.doc.cash0),
            "backupDays": Theme.number((model.rawDoc["backupDays"] as? Double) ?? 7)
        ])
    }

    private var invalidLabels: String {
        edit().invalid.map { $0.label }.joined(separator: "، ")
    }

    private var clashLine: String {
        let names = (pending?.conflicts ?? []).map { $0.label }.joined(separator: "، ")
        return "الخانات دي اتغيرت من حد تاني بعد ما فتحت الشاشة: " + names
            + ". لو كمّلت، اللي كتبته أنت هو اللي هيتحفظ."
    }

    // The three figures this screen writes, read once (item 44).
    private var feeTaken: NumberField.Taken { NumberField.read(fee).take("أساسي الميس الافتراضي", .figure) }
    private var cashTaken: NumberField.Taken { NumberField.read(cash0).take("رصيد الخزنة الافتتاحي", .figure) }
    private var daysTaken: NumberField.Taken { NumberField.read(backupDays).take("فكّرني بالنسخة كل (أيام)", .count) }

    private func save() async {
        saved = ""
        let edit = edit()
        guard edit.hasWork else {
            saved = "مفيش حاجة اتغيرت."
            return
        }
        // a field that is not a number is not written as zero: it says which field, and nothing is
        // written until it is fixed (٥٧)
        guard edit.invalid.isEmpty else { return }
        guard edit.conflicts.isEmpty else {
            pending = edit
            clash = true
            return
        }
        await write(edit)
    }

    /// Writes the fields he changed and may write now, and nothing else.
    private func write(_ edit: SettingsEdit) async {
        let rows = edit.writable
        guard !rows.isEmpty else {
            saved = "مفيش حاجة اتكتبت."
            return
        }
        // الخانات الرقمية بتتقرا بالقارئ الواحد قبل أي كتابة: خانة مش رقم مفهوم بتوقف الحفظ
        // بجملتها، ما تتكتبش صفر.
        var figures: [String: Double] = [:]
        for field in rows where field.numeric {
            let read = NumberField.read(field.typed)
            guard let value = read.value else {
                saved = read.refusal(field.label) ?? "\(field.label): اكتبه الأول."
                return
            }
            figures[field.key] = value
        }
        let ok = await model.writeDoc("تعديل الإعدادات") { doc in
            for field in rows {
                if let value = figures[field.key] {
                    doc[field.key] = (value * 100).rounded() / 100
                } else {
                    doc[field.key] = field.typed
                }
            }
        }
        // «اتحفظ» is a claim about the document, so it is only said when the write came back true.
        // A refused write used to say it too, and the screen then moved its baseline to figures the
        // document never took, so the next save wrote over what was really there.
        guard ok else {
            saved = SettingsEdit.saveLine(ok: false)
            return
        }
        // the rows that were written are what the document holds now, so the next save starts from
        // them; the rows that were left alone keep what the screen opened with
        var next = loaded
        for field in rows { next[field.key] = field.typed }
        loaded = next
        saved = SettingsEdit.saveLine(ok: true)
    }
}

/// النسخة الاحتياطية: show the document, hand it over as a file, or bring one back.
struct BackupView: View {
    @EnvironmentObject var model: AppModel

    @State private var pasted = ""
    @State private var confirmRestore = false
    @State private var sharing = false
    /// سطر التأكيد: اللي هيتشال بالاسم والعدد، بيتحسب لحظة الدوس (بريف #kd8vo6 §٤)
    @State private var lossLine = ""

    private var json: String {
        guard let data = try? JSONSerialization.data(withJSONObject: model.rawDoc,
                                                     options: [.prettyPrinted, .sortedKeys]) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// The line under the button: the close's step reads the same stamp, so the screen says when
    /// the last copy was taken instead of leaving him to guess why the step is red.
    private var backupLine: String {
        guard let at = MonthCloseEngine.backupAt(model.rawDoc) else {
            return "لسه مفيش نسخة اتاخدت من التطبيق. قفل الشهر بيستنى نسخة في آخر 6 ساعات."
        }
        return "آخر نسخة اتاخدت من التطبيق: "
            + StatementDocument.stamp(Date(timeIntervalSince1970: at / 1000))
    }

    var body: some View {
        ScreenList("backup.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: BackupView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection("النسخة الحالية") {
                Text(json.isEmpty ? "مفيش نسخة." : "\(json.count) حرف")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                Button {
                    sharing = true
                } label: {
                    Text("مشاركة النسخة").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text(backupLine)
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("استرجاع") {
                TextEditor(text: $pasted)
                    .frame(minHeight: 140)
                    .font(.system(size: 11))
                    .environment(\.layoutDirection, .leftToRight)
                    .listRowBackground(Theme.card)
                Button(role: .destructive) {
                    lossLine = RestoreGuard.lossLine(pasted: pasted, current: model.rawDoc)
                    confirmRestore = true
                } label: {
                    Text("استرجاع من النص").font(.system(size: 14, weight: .semibold))
                }
                .listRowBackground(Theme.card)
                .confirmationDialog(lossLine.isEmpty
                                    ? "الاسترجاع بيستبدل بيانات الشهر الحالية" : lossLine,
                                    isPresented: $confirmRestore, titleVisibility: .visible) {
                    Button("استرجع", role: .destructive) { Task { await restore() } }
                    Button("إلغاء", role: .cancel) { }
                }
            }


        }
        .navigationTitle("النسخة الاحتياطية")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $sharing) {
            ShareSheet(items: [json]) { completed in
                sharing = false
                // the step counts a copy that left the phone, not a button that was pressed
                if completed { Task { await stampBackup() } }
            }
        }
    }

    private func stampBackup() async {
        _ = await model.writeDoc("نسخة احتياطية") { doc in
            doc = MonthCloseEngine.withBackupStamp(doc, at: Date().timeIntervalSince1970 * 1000)
        }
    }

    private func restore() async {
        // الحارس كله جوه الموديل، والجملة الراجعة بتتعرض فوق عند عين اللي بيدوس (بريف #kd8vo6)
        if let why = await model.restoreBackup(pasted) {
            model.error = why
            return
        }
        model.error = nil
        pasted = ""
    }
}
