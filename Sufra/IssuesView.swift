import SwiftUI

/// الصرف: goods leaving the store with no money moving. The kitchen records it while
/// standing at the shelf, so the item box offers what was issued lately and the quantity
/// pad is big.
struct IssuesView: View {
    @EnvironmentObject var model: AppModel

    @State private var date = ""
    /// The date row opens a picker under itself, the way التحصيل and التسليم do: the ISO string
    /// is what the document stores and it never reaches the screen.
    @State private var pickingDate = false
    @State private var item = ""
    @State private var unit = "كيلو"
    @State private var qty = ""
    @State private var count = ""
    @State private var note = ""
    @State private var kind = "f"
    @State private var editingID: String?

    private let units = Units.all
    private let kinds: [(value: String, label: String)] = [
        ("f", "أكل"),
        ("m", "نثريات بالمتوسط الشهري"),
        ("mm", "نثريات على الوجبة"),
        ("gas", "أنبوبة غاز من الصرف")
    ]

    private var rows: [IssueEngine.Row] { IssueEngine.rows(model.doc) }
    private var recent: [String] { IssueEngine.recentItems(model.doc) }

    /// The stored day, or today when nothing was picked yet.
    private var dayString: String { date.isEmpty ? model.today : date }

    private var issues: [Issue] {
        Array(model.doc.issues.filter { $0.per == model.doc.per }.reversed())
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: IssuesView
                if let err = model.error {
                KitSection {
                Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                .listRowBackground(Color.clear)
                }
                
                }
                form
                balance
                log
                KitSection {
                    Text("الصرف مبيتحسبش عليه فلوس ومبيدخلش في تكلفة الوجبة. الرصيد = اللي اتصرف − اللي استُخدم في وجبات مصدرها صرف.")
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
            .accessibilityIdentifier("issues.root")
        }
        .navigationTitle("الصرف")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var form: some View {
        KitSection("تسجيل صرف") {
            // اللوحة: كل حقل في بوكس مفرّغ تحت اسمه، مش اسم على الشمال وحقل على اليمين
            BoxedField(label: "التاريخ") {
                Button {
                    pickingDate.toggle()
                } label: {
                    HStack {
                        Text(HomeEngine.dayLabel(dayString))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .environment(\.layoutDirection, .leftToRight)
                        Spacer(minLength: 0)
                        Image(systemName: "calendar")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("issues.date")
            }
            if pickingDate {
                InlineDayPicker(label: "التاريخ", day: dayString) { picked in
                    var chosen = dayString
                    var open = pickingDate
                    DayPick.apply(picked, day: &chosen, open: &open)
                    date = chosen
                    pickingDate = open
                }
            }
            BoxedField(label: "الصنف") {
                // chosen from the store, not typed: a صرف of a name nobody bought drives the shelf
                // negative for a thing that never existed
                Menu {
                    let food = ItemNames.foodOptions(model.doc)
                    if !food.isEmpty {
                        Section("مشتريات (بفلوس)") {
                            ForEach(food, id: \.name) { row in
                                Button(row.label) { item = row.name }
                            }
                        }
                    }
                    let issued = ItemNames.issuedOptions(model.doc)
                    if !issued.isEmpty {
                        Section("صرف (من غير فلوس)") {
                            ForEach(issued, id: \.name) { row in
                                Button(row.label) { item = row.name }
                            }
                        }
                    }
                    if food.isEmpty && issued.isEmpty {
                        Text("مفيش أصناف في المخزن. سجّل المشتريات الأول.")
                    }
                } label: {
                    HStack {
                        Text(item.isEmpty ? "مثال: أرز" : item)
                            .font(.system(size: 14))
                            .foregroundColor(item.isEmpty ? Theme.muted : Theme.label)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Theme.muted)
                    }
                }
                .accessibilityIdentifier("issue.item")
            }
            if !recent.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(recent, id: \.self) { name in
                            Button {
                                item = name
                            } label: {
                                Text(name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Theme.gold.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            BoxedField(label: "الوحدة") {
                Menu {
                    ForEach(units, id: \.self) { u in Button(u) { unit = u } }
                } label: {
                    HStack {
                        Text(unit).font(.system(size: 14)).foregroundColor(Theme.label)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            BoxedField(label: "كام وحدة اتصرفت؟") {
                TextField("0", text: $qty)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("issues.qty")
                NumberHint(sentence: NumberField.read(qty).typedRefusal("كام وحدة اتصرفت؟", need: .count))
            }
            BoxedField(label: "عدد القطع (اختياري)") {
                TextField("", text: $count)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                NumberHint(sentence: NumberField.read(count).typedRefusal("عدد القطع", need: .optional))
            }
            BoxedField(label: "النوع") {
                Menu {
                    ForEach(kinds, id: \.value) { k in Button(k.label) { kind = k.value } }
                } label: {
                    HStack {
                        Text(kindLabel).font(.system(size: 14)).foregroundColor(Theme.label)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            BoxedField(label: "ملاحظة") {
                TextField("اختياري", text: $note)
                    .multilineTextAlignment(.trailing)
            }
            Button {
                submit()
            } label: {
                Text(editingID == nil ? "تسجيل الصرف" : "حفظ التعديل")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Theme.action)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("issues.save")
            if editingID != nil {
                Button("إلغاء التعديل") { reset() }
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
            }
        }

    }

    /// The kind as the screen prints it in its box.
    private var kindLabel: String {
        kinds.first { $0.value == kind }?.label ?? "أكل"
    }

    private var balance: some View {
        KitSection("رصيد الصرف الحالي") {
            if rows.isEmpty {
                Text("لسه مفيش صرف.").font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(row.item).font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.label)
                            Spacer()
                            Text(row.isEmpty ? "فاضي" : NumberText.quantity(row.balance) + " " + row.unit)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(row.isEmpty ? Theme.muted : Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        HStack(spacing: 10) {
                            Text("اتصرف \(NumberText.quantity(row.issued))")
                            Text("استُخدم \(NumberText.quantity(row.usedInMeals))")
                            if row.spoiled != 0 { Text("هلك \(NumberText.quantity(row.spoiled))") }
                            if row.counted != 0 { Text("جرد \(NumberText.quantity(row.counted))") }
                            Text("الفعلي \(NumberText.quantity(row.actual))")
                        }
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        // a shelf eaten past what was issued is a fault in the data, not a state this
                        // build produces: new writes are refused before they get here
                        if row.overUsed != 0 {
                            Text("عيب في البيانات: مستهلك أكتر من المصروف بـ \(NumberText.quantity(row.overUsed))")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.red)
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
        }

    }

    private var log: some View {
        KitSection("سجل الصرف (\(issues.count))") {
            if issues.isEmpty {
                Text("لسه مفيش صرف.").font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                    Button {
                        load(issue)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(issue.item)
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                                Text((issue.d.isEmpty ? "من غير تاريخ" : HomeEngine.dayLabel(issue.d))
                                     + " · " + IssueEngine.kindLabel(issue.kind))
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                                if !issue.note.isEmpty {
                                    Text(issue.note).font(.system(size: 11)).foregroundColor(Theme.muted)
                                }
                            }
                            Spacer()
                            Text("\(NumberText.quantity(issue.qty)) \(issue.unit)")
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.card)
                    .swipeActions {
                        Button(role: .destructive) {
                            Task { await model.deleteIssue(id: issue.id) }
                        } label: { Label("حذف", systemImage: "trash") }
                    }
                }
            }
        }

    }

    private func submit() {
        // the figure written on the issue, read once (item 44): an issue of nothing is not an issue,
        // and the optional pieces box is nil when it is empty rather than a zero
        let qtyTaken = NumberField.read(qty).take("كام وحدة اتصرفت؟", .count)
        guard let amount = qtyTaken.figure else { model.error = qtyTaken.sentence; return }
        let piecesTaken = NumberField.read(count).take("عدد القطع", .optional)
        if let why = piecesTaken.sentence { model.error = why; return }
        let pieces = piecesTaken.figure
        if let id = editingID {
            Task {
                // اليوم من الساعة وقت الحفظ، مش القيمة اللي اتقرت وقت فتح الشاشة
                await model.updateIssue(id: id, date: date.isEmpty ? BooksTime.today() : date,
                                        item: item, unit: unit, qty: amount, count: pieces,
                                        note: note, kind: kind)
                if model.error == nil { reset() }
            }
        } else {
            Task {
                let ok = await model.saveIssue(date: date.isEmpty ? BooksTime.today() : date,
                                               item: item, unit: unit, qty: amount,
                                               count: pieces, note: note, kind: kind)
                if ok { reset() }
            }
        }
    }

    private func load(_ issue: Issue) {
        editingID = issue.id
        date = issue.d
        item = issue.item
        unit = issue.unit.isEmpty ? "كيلو" : issue.unit
        qty = NumberText.quantity(issue.qty)
        count = issue.cnt.map { NumberText.quantity($0) } ?? ""
        note = issue.note
        kind = issue.kind.isEmpty ? "f" : issue.kind
    }

    private func reset() {
        editingID = nil
        date = ""
        item = ""
        unit = "كيلو"
        qty = ""
        count = ""
        note = ""
        kind = "f"
    }
}
