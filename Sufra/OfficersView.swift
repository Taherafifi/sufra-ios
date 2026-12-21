import SwiftUI

/// الضباط: who is on the books, what the Mays asks of each man, what he paid, and where
/// his account stands. An officer on leave stays on the list and is marked, and a man who
/// eats but has not paid his mais is marked in red.
/// A departed officer's row is one route too: the same `NavigationLink { }` inside a ForEach armed
/// every row at once.
enum DepartedRoute: Hashable {
    case settle(String)
    /// اللي مشيوا وعليهم رصيد: سطور `offGone` القديمة اللي كانت بتتحسب ومش بتتعرض
    case gone
}

/// Where a departed officer's route lands. A modifier rather than a closure inside the screen's
/// body: the body has one closure to spend and the list needs it.
private struct DepartedRoutes: ViewModifier {
    let settles: [SettleRecord]

    func body(content: Content) -> some View {
        content.navigationDestination(for: DepartedRoute.self) { route in
            switch route {
            case .settle(let id):
                if let record = settles.first(where: { $0.id == id }) {
                    DepartedView(settle: record)
                }
            case .gone:
                GoneOfficersView()
            }
        }
    }
}

struct OfficersView: View {
    @EnvironmentObject var model: AppModel

    @State private var showAdd = false
    @State private var showLeave = false
    @State private var editing: RosterEngine.Row?
    @State private var restoreID = ""
    @State private var confirmRestore = false

    private var rows: [RosterEngine.Row] {
        RosterEngine.rows(model.doc, today: model.today)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: OfficersView
                if let err = model.error {
                KitSection {
                Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                .listRowBackground(Color.clear)
                }
                
                }
                summary
                if rows.isEmpty {
                    KitSection {
                        Text("مفيش ضباط لسه. ضيف الأسماء من + فوق، وبعدها الشاشات التانية هتشتغل.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Color.clear)
                    }

                } else {
                    Section("الضباط (\(rows.count))") {
                        ForEach(rows) { row in
                            Button { editing = row } label: { officerRow(row) }
                                .buttonStyle(.plain)
                                .listRowBackground(Theme.card)
                        }
                    }
                    leaves
                }
                goneRecords
                departed
                KitSection {
                    Text("اللي على الضابط = صافي حسابه + اللي ناقص من أساسي الميس. أقل من 0.5 جنيه مسدّد.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }

            }
            .keyboardDone()
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .accessibilityIdentifier("officers.root")
            .alert("رجّعه للضباط؟", isPresented: $confirmRestore) {
                Button("رجّعه للضباط") {
                    Task { _ = await model.restoreSettle(restoreID) }
                }
                Button("رجوع", role: .cancel) { }
            } message: {
                Text("هيرجع على القايمة ببياناته وحسابه زي ما كان، والفلوس اللي اتحركت في التصفية هتتشال من الخزنة. بعد قفل الشهر مفيش رجوع.")
            }
        }
        .modifier(DepartedRoutes(settles: model.doc.settles))
        .navigationTitle("الضباط")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityIdentifier("officers.add")
            }
        }
        .sheet(isPresented: $showAdd) {
            AddOfficersSheet { pairs in
                Task { await model.addOfficers(pairs) }
            }
        }
        .sheet(isPresented: $showLeave) {
            AddLeaveSheet(officers: model.doc.officers) { id, from, to, note in
                Task { await model.addLeave(officerID: id, from: from, to: to, note: note) }
            }
        }
        .sheet(item: $editing) { row in
            OfficerSheet(row: row, fee: model.doc.fee, periodStart: model.doc.perStart,
                         joined: model.doc.officers.first { $0.id == row.id }?.from ?? "",
                         blocks: OfficerEngine.deleteProblems(model.doc, officerID: row.id)) { name, required, paid, phone, from in
                Task { await model.updateOfficer(id: row.id, name: name, required: required,
                                                 paid: paid, phone: phone, from: from) }
            } onDelete: {
                Task { await model.deleteOfficer(id: row.id) }
            }
            // the save error belongs to the attempt: cleared when the sheet opens and when it closes,
            // so it cannot outlive the form that produced it. The model lives here, in the screen that
            // presents the sheet — the sheet itself never needed one.
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
        }
    }

    private var summary: some View {
        KitSection {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(rows.count) ضابط")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Theme.terra)
                    Spacer()
                    if !model.doc.leaves.isEmpty {
                        Text("\(model.doc.leaves.count) إجازة")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Theme.gold.opacity(0.18))
                            .clipShape(Capsule())
                    }
                }
                Rectangle().fill(Theme.hairline).frame(height: 1)
                HStack(spacing: 16) {
                    figure("ناقص من أساسي الميس", RosterEngine.totalShortfall(model.doc), tint: Theme.red)
                    figure("دفعوا زيادة", RosterEngine.totalOverpaid(model.doc), tint: Theme.green)
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(Theme.card)
        }

    }

    private func figure(_ label: String, _ value: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 11)).foregroundColor(Theme.muted)
            Text(Theme.number(value))
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func officerRow(_ row: RosterEngine.Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(row.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                if row.onLeaveToday {
                    Text("إجازة")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.gold.opacity(0.22))
                        .clipShape(Capsule())
                }
                Spacer()
                Text(row.statusText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(statusColor(row))
                    .environment(\.layoutDirection, .leftToRight)
            }
            HStack(spacing: 10) {
                Text("المطلوب \(Theme.number(row.required))")
                Text("دفع \(Theme.number(row.paid))")
                if row.shortfall > 0.005 { Text("ناقص \(Theme.number(row.shortfall))").foregroundColor(Theme.red) }
            }
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
            if row.eatsNotPaid {
                Text("بياكل ومش دافع أساسي الميس")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.red)
            }
            if !row.phone.isEmpty {
                Text(row.phone)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private func statusColor(_ row: RosterEngine.Row) -> Color {
        switch row.status {
        case .settled: return Theme.green
        case .due: return Theme.red
        case .credit: return Theme.terra
        }
    }

    /// الضباط اللي مشيوا وعليهم رصيد مسجّل (`offGone`): أرقامهم داخلة في إجمالي الميس ومكانها
    /// ماكانش له شاشة. السطر بيفتح السجل كامل — ومفيش سطر بيتخفي منه.
    @ViewBuilder private var goneRecords: some View {
        let gone = model.rows("offGone")
        if !gone.isEmpty {
            Section("مشيوا وعليهم رصيد (\(gone.count))") {
                NavigationLink(value: DepartedRoute.gone) {
                    HStack {
                        Text("افتح السجل")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                        Spacer()
                        Text(NumberText.plain(BalanceEngine.departedOwed(model.doc)) + " جنيه")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
    }

    /// التصفيات كلها — المدفوعة واللي لسه. القسم ده كان بيعرض `paid` بس، فتصفية اتسجلت وما
    /// اتدفعتش كان صاحبها بيختفي من هنا وهو لسه على القايمة. دلوقتي كل سطر بيقول حالته:
    /// «خرج في …» أو «لسه على القايمة»، والسطر اللي عليه رصيد متبقّي بيتقال عليه بالرقم.
    /// الرجوع موجود للمدفوعة بس — اللي لسه ما اتدفعتش ما اتحركش منها فلوس أصلًا.
    @ViewBuilder private var departed: some View {
        let all = model.doc.settles
        if !all.isEmpty {
            Section("اللي سابوا الميس (\(all.count))") {
                ForEach(all) { settle in
                    HStack {
                        NavigationLink(value: DepartedRoute.settle(settle.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(settle.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(stateLine(settle))
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                if abs(SettleEngine.shownNet(model.doc, settle)) > 0.005 {
                                    Text("رصيد متبقّي: "
                                         + NumberText.plain(abs(SettleEngine.shownNet(model.doc, settle)))
                                         + " جنيه")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(Theme.red)
                                }
                            }
                        }
                        Spacer()
                        if settle.paid {
                            Button("رجّعه") {
                                restoreID = settle.id
                                confirmRestore = true
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .buttonStyle(.borderless)
                            .foregroundColor(Theme.terra)
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
        }
    }

    /// سطر الحالة: مدفوعة يعني خرج، وغير مدفوعة يعني **لسه على القايمة** — والرقم بيقول له أو عليه.
    private func stateLine(_ settle: SettleRecord) -> String {
        let figure = NumberText.plain(abs(settle.net))
        let side = settle.net > 0.005 ? "عليه " : (settle.net < -0.005 ? "له " : "")
        if settle.paid {
            return "خرج " + HomeEngine.dayLabel(settle.d) + " — الصافي " + figure + " جنيه"
        }
        return "لسه على القايمة — التصفية ما اتدفعتش · " + side + figure + " جنيه"
    }

    private var leaves: some View {
        KitSection("الإجازات") {
            if model.doc.leaves.isEmpty {
                Text("مفيش إجازات مسجلة.")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(model.doc.leaves.enumerated()), id: \.offset) { _, leave in
                    let name = RosterEngine.leaveName(leave, officers: model.doc.officers)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            Text("\(leave.from) ← \(leave.to)")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                            if !leave.note.isEmpty {
                                Text(leave.note).font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                        }
                        Spacer()
                    }
                    .listRowBackground(Theme.card)
                }
            }
            Button { showLeave = true } label: {
                Text("تسجيل الإجازة").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
            }
            .listRowBackground(Theme.card)
        }

    }
}

// MARK: - sheets

private struct AddOfficersSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    let onAdd: ([(name: String, phone: String)]) -> Void

    var body: some View {
        NavigationStack {
            Form {
                KitSection("اكتب الأسماء، كل اسم في سطر (ولو عايز رقم التليفون اكتبه بعد الاسم بفاصلة)") {
                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .environment(\.layoutDirection, .rightToLeft)
                        .accessibilityIdentifier("officers.add.text")
                }

                KitSection {
                    let parsed = RosterEngine.parseBulk(text)
                    Text("\(parsed.count) اسم جاهز للإضافة")
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                }

            }
            .keyboardDone()
            .navigationTitle("إضافة ضباط")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("إضافة") {
                        onAdd(RosterEngine.parseBulk(text))
                        dismiss()
                    }
                    .disabled(RosterEngine.parseBulk(text).isEmpty)
                    .accessibilityIdentifier("officers.add.confirm")
                }
            }
        }
    }
}

private struct AddLeaveSheet: View {
    @Environment(\.dismiss) private var dismiss
    let officers: [Officer]
    let onSave: (String, String, String, String) -> Void

    @State private var officerID = ""
    @State private var from = ""
    @State private var to = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                KitSection {
                    Picker("الضابط", selection: $officerID) {
                        Text("اختار").tag("")
                        ForEach(officers, id: \.id) { o in
                            Text(o.name).tag(o.id)
                        }
                    }
                    TextField("من (2026-12-15)", text: $from)
                    TextField("إلى (2026-12-20)", text: $to)
                    TextField("ملاحظة (اختياري)", text: $note)
                }

            }
            .keyboardDone()
            .navigationTitle("تسجيل إجازة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        onSave(officerID, from, to, note)
                        dismiss()
                    }
                    .disabled(officerID.isEmpty || from.isEmpty || to.isEmpty)
                }
            }
        }
    }
}

private struct OfficerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var model: AppModel
    let row: RosterEngine.Row
    let fee: Double
    /// the period's first day, so the field can say what empty means
    let periodStart: String
    /// «داخل الميس من يوم» as the document holds it: empty means he was there from the start
    let joined: String
    /// everything that blocks the delete, worked out before the sheet opens
    let blocks: [String]
    let onSave: (String, Double, Double, String, String) -> Void
    let onDelete: () -> Void

    @State private var name = ""
    @State private var required = ""
    @State private var paid = ""
    @State private var phone = ""
    @State private var joinFrom = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("بياناته") {
                    TextField("الاسم", text: $name)
                    TextField("التليفون (01...)", text: $phone)
                        .keyboardType(.phonePad)
                    TextField(periodStart.isEmpty ? "داخل الميس من يوم (2026-12-15)"
                                                  : "داخل الميس من يوم (من \(periodStart))",
                              text: $joinFrom)
                        .accessibilityIdentifier("officer.joined")
                    Text("سيبها فاضية لو كان معانا من أول الشهر. اللي دخل في نص الشهر نصيبه من النثريات والأكل المدعوم بنسبة أيامه، ووجباته من يوم ما دخل.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                Section("أساسي الميس") {
                    TextField("المطلوب منه", text: $required)
                        .keyboardType(.decimalPad)
                    NumberHint(sentence: NumberField.read(required).typedRefusal("أساسي الميس"))
                    TextField("اللي دفعه", text: $paid)
                        .keyboardType(.decimalPad)
                    NumberHint(sentence: NumberField.read(paid).typedRefusal("المدفوع منه"))
                    if row.shortfall > 0.005 {
                        Text("ناقص \(Theme.number(row.shortfall)) جنيه من أساسي الميس")
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                    }
                }
                Section("حسابه") {
                    line("أكله ونثرياته", row.balance)
                    line("أساسي الميس المدفوع (دفعة مقدّمة)", row.paid)
                    line(owedLabel, owedFigure)
                }
                KitSection {
                    // a delete that would be refused is not offered at all: the reasons are on the
                    // screen before he presses anything, each with its figure
                    if blocks.isEmpty {
                        Button(role: .destructive) {
                            confirmDelete = true
                        } label: {
                            Text("حذف الضابط")
                        }
                        .confirmationDialog("ينفع ترجّعه من السلة في خلال 30 يوم",
                                            isPresented: $confirmDelete, titleVisibility: .visible) {
                            Button("حذفه", role: .destructive) {
                                onDelete()
                                dismiss()
                            }
                            Button("إلغاء", role: .cancel) { }
                        }
                    } else {
                        Text("مينفعش يتمسح دلوقتي:")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.red)
                        ForEach(blocks, id: \.self) { reason in
                            Text("• " + reason)
                                .font(.system(size: 12))
                                .foregroundColor(Theme.muted)
                        }
                    }
                }

            }
            .keyboardDone()
            .navigationTitle(row.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        // the two figures written on the officer (item 44): read once, refused with
                        // their own sentence, never the zero the old reader invented
                        let requiredTaken = NumberField.read(required).take("أساسي الميس", .figure)
                        let paidTaken = NumberField.read(paid).take("المدفوع منه", .figure)
                        if let why = requiredTaken.sentence ?? paidTaken.sentence {
                            model.error = why
                            return
                        }
                        onSave(name, requiredTaken.figure ?? 0,
                               paidTaken.figure ?? 0,
                               phone,
                               joinFrom.trimmingCharacters(in: .whitespaces))
                        dismiss()
                    }
                }
            }
            .onAppear {
                if name.isEmpty {
                    name = row.name
                    required = Theme.number(row.required)
                    paid = Theme.number(row.paid)
                    phone = row.phone
                    joinFrom = joined
                }
            }
        }
    }

    /// «اللي عليه» or «له»: the direction lives in the label, so the figure never reads as a minus.
    private var owedLabel: String {
        row.owed > 0.005 ? "اللي عليه" : "له"
    }

    private var owedFigure: Double {
        abs(row.owed)
    }

    private func line(_ label: String, _ value: Double) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundColor(Theme.muted)
            Spacer()
            Text(Theme.number(value))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}
