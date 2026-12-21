import SwiftUI

/// التحصيل: collect from everyone at once. The officer's remaining balance is the ceiling,
/// «كامل» fills his box with it, and «املا الكل بالمتبقي» fills every box — the figures stay
/// editable before saving, because a man may pay part of it.
struct CollectionView: View {
    @EnvironmentObject var model: AppModel

    @State private var amounts: [String: String] = [:]
    @State private var receivedBy = "الخزنة"
    @State private var date = ""
    @State private var saved = 0.0
    @State private var savedCount = 0
    /// set before the first await, so a second tap on the same button cannot record the collection
    /// twice: it finds the flag up and returns
    @State private var busy = false
    /// the collection's own key, made once for the form and replaced only after it is written
    @State private var batch = UUID().uuidString
    /// the day picker is open
    @State private var picking = false
    /// اللي اتساب من «املا الكل بالمتبقي»، مكتوب تحت الزرار
    @State private var fillNote = ""
    /// شيت قرار التفريغ مفتوح (١٨١)
    @State private var decidingFraction = false

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    /// what is still standing between him and the mess: his balance less the fee he already paid.
    /// Collecting on the gross balance filled the box of a man in credit and turned his 400 credit
    /// into a 50 debt when it was saved.
    private var totalDue: Double { accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) } }

    /// السطر اللي بيقول مين اتساب: اللي مفيش عليه متبقي. الزرار كان بيعدّي عليهم ويسكت،
    /// فاللي بيدوس بيفتكر إن الكل اتعبّى.
    static func fillAllNote(skipped: [String]) -> String? {
        guard !skipped.isEmpty else { return nil }
        return "اتساب \(skipped.count) مالهمش متبقي: " + skipped.joined(separator: "، ")
    }

    /// بيملا اللي عليه متبقي، ويقول مين اتساب.
    private func fillAll() {
        var skipped: [String] = []
        for row in accounts.rows {
            if row.standing > 0.005 {
                amounts[row.officerID] = Theme.number(row.standing)
            } else {
                skipped.append(row.name)
            }
        }
        fillNote = CollectionView.fillAllNote(skipped: skipped) ?? ""
    }
    /// اللي اتقبض في كل صف، بالقارئ الواحد: الصف الفاضي مش مقبوض (صفر)، والصف اللي فيه نص مش
    /// رقم مفهوم مالهوش مجموع — فزرار التحصيل بيقف بدل ما يسجّل صفر مكانه.
    private var typedFigures: Double? {
        var total = 0.0
        for text in amounts.values {
            switch NumberField.read(text) {
            case .blank: continue
            case .number(let n): total += n
            case .unreadable: return nil
            }
        }
        return total
    }
    private var typed: Double { typedFigures ?? 0 }

    var body: some View {
        ScreenList("collection.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: CollectionView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                collectionHero
                    .listRowBackground(Color.clear)
            }

            KitSection {
                Button("املا الكل بالمتبقي") {
                    fillAll()
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.terra)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
                .listRowBackground(Color.clear)
                if !fillNote.isEmpty {
                    Text(fillNote)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("collection.fillNote")
                }
            }


            KitSection("الضباط") {                if accounts.rows.isEmpty {
                    Text("ضيف الضباط الأول.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(accounts.rows, id: \.officerID) { row in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(row.name).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(status(row))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(row.standing > 0.005 ? Theme.red : Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    TextField("0", text: binding(row.officerID))
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(width: 110)
                                        .textFieldStyle(.roundedBorder)
                                    Button("كامل") {
                                        amounts[row.officerID] = Theme.number(max(0, row.standing))
                                    }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                    Spacer()
                                }
                                NumberHint(sentence: NumberField.read(amounts[row.officerID] ?? "")
                                    .typedRefusal("اللي اتقبض من \(row.name)", need: .optional))
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }


            // اللوحة: تحذير الكسر — الكاش مش بيتدفع بالفرش، فالكسور بتتسمّى بأصحابها قبل التسجيل
            if let fractionWarning {
                KitSection {
                    Text(fractionWarning)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                        .listRowBackground(Color.clear)
                    // الجملة كانت بتقول «محتاجين قرار تفريغ» ومفيش وراها حاجة: القرار كان
                    // بيتنفذ بتعديل المبلغ بإيده واحد واحد. بقى له باب (١٨١).
                    Button {
                        decidingFraction = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.to.line")
                                .font(.system(size: 12, weight: .semibold))
                            Text("قرار التفريغ")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(Theme.terra)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("collection.fractionDecision")
                }
            }


            // اللوحة: شريط تحذير تحت القايمة لما اللي اتكتب مش مكمّل الإجمالي.
            if typedFigures != nil, typed > 0.005, abs(totalDue - typed) > 0.005 {
                KitSection {
                    Text(shortWarning)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                        .listRowBackground(Color.clear)
                }
            }


            KitSection("التسجيل") {
                // اللوحة: «الفلوس استلمها مين؟» تشيب «الخزنة» بيتختار منه، مش خانة كتابة
                HStack {
                    Text("الفلوس استلمها مين؟")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.label)
                    Spacer()
                    Menu {
                        ForEach(receiverOptions, id: \.self) { name in
                            Button(name) { receivedBy = name }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(receivedBy.isEmpty ? "الخزنة" : receivedBy)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.onAction)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(Theme.onAction)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Theme.action))
                    }
                    .accessibilityIdentifier("collect.receiver")
                }
                .listRowBackground(Theme.card)
                // the day the money came in, printed the way every other date in the app prints:
                // the ISO string is what the document stores, and it never reaches the screen. The
                // row reads «الخميس ١٧ ديسمبر», and the picker opens under it on a tap.
                Button {
                    picking.toggle()
                } label: {
                    HStack {
                        Text("تاريخ التحصيل")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.label)
                        Spacer()
                        Text(HomeEngine.dayLabel(dayString))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .environment(\.layoutDirection, .leftToRight)
                        Image(systemName: "calendar")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("collect.date")
                .listRowBackground(Theme.card)
                if picking {
                    InlineDayPicker(label: "تاريخ التحصيل", day: dayString) { picked in
                        var chosen = dayString
                        var open = picking
                        DayPick.apply(picked, day: &chosen, open: &open)
                        date = chosen
                        picking = open
                    }
                    .listRowBackground(Theme.card)
                }

                PrimaryButton(title: "تسجيل التحصيل", enabled: typedFigures != nil && typed > 0.005 && !busy) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }



            if saved > 0.005 {
                KitSection {
                    Text("اتسجل ✓ — " + Theme.number(saved) + " جنيه من " + String(savedCount)
                         + " ضابط. الخزنة اتحركت بالمبلغ ده، والدفعات اتخصمت من سطورهم.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                }

            }

            KitSection {
                Text("الدفعة بتتخصم من حساب الضابط في سطره، فمفيش دفعة من غير ضابط. المبلغ اللي بتكتبه قابل للتعديل قبل الحفظ.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("التحصيل")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $decidingFraction) {
            FractionSheet(rows: fractionRows) { amounts = FractionDecision.fill(fractionRows, into: amounts) }
                .presentationDetents([.medium, .large])
        }
    }

    /// الصفوف اللي الشيت بيعرضها: اللي عليهم كسر حقيقي بس.
    private var fractionRows: [FractionDecision.Row] {
        FractionDecision.rows(accounts.rows.map { (id: $0.officerID, name: $0.name, standing: $0.standing) })
    }

    /// The stored day, or today when nothing was picked yet.
    private var dayString: String { date.isEmpty ? model.today : date }

    /// اللوحة: الإجمالي في كارت عنابي، وتحته الرقمين اللي بيتحركوا مع الكتابة.
    private var collectionHero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("إجمالي المتبقي على الضباط")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.onPanel.opacity(0.85))
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(Theme.number(totalDue))
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
                Text("جنيه").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.gold)
            }
            HStack(spacing: 16) {
                heroFigure("هيتسجل", typed)
                heroFigure("الباقي", max(0, totalDue - typed))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
    }

    private func heroFigure(_ label: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundColor(Theme.onPanel.opacity(0.8))
            Text(Theme.number(value))
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.onPanel)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// The strip the panel draws when the typed amounts and the total do not meet: it names the
    /// difference and how many boxes are still empty. It never blocks the save — a man may pay part.
    private var shortWarning: String {
        let gap = totalDue - typed
        let empty = accounts.rows.filter {
            $0.standing > 0.005 && (amounts[$0.officerID] ?? "").isEmpty
        }.count
        if gap > 0.005 {
            return "لسه " + Theme.number(gap) + " جنيه مش متسجلين"
                + (empty > 0 ? "، و\(empty) ضابط خانته فاضية" : "") + "."
        }
        return "اللي اتكتب زيادة " + Theme.number(-gap) + " جنيه عن المتبقي على الضباط."
    }

    /// Who took the money: the drawer, or one of the officers by name. The panel draws it as a chip
    /// with «الخزنة» already on it, so the common case is one tap and nothing typed.
    private var receiverOptions: [String] {
        var names = ["الخزنة"]
        for name in model.doc.officers.map(\.name) where !name.isEmpty && !names.contains(name) {
            names.append(name)
        }
        return names
    }

    /// Officers whose remaining carries a fraction of a pound. Cash does not pay a piastre, so the
    /// fraction is a decision to take before the collection is recorded; the panel names the men and
    /// the figures. Nothing is offset here — this only says what is standing.
    private var fractionWarning: String? {
        let rows = accounts.rows.filter {
            $0.standing > 0.005 && abs($0.standing - $0.standing.rounded()) > 0.005
        }
        guard !rows.isEmpty else { return nil }
        let figures = rows.map { $0.name + " " + Theme.number($0.standing) }.joined(separator: " و")
        let word: String
        switch rows.count {
        case 1: word = "مبلغ واحد بكسر"
        case 2: word = "مبلغين بكسر"
        default: word = "\(rows.count) مبالغ بكسر"
        }
        return "في " + word + ": " + figures
            + ". الكاش مش بيتدفع بالفرش، فمحتاجين قرار تفريغ قبل التحصيل."
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { amounts[id] ?? "" }, set: { amounts[id] = $0 })
    }

    private func status(_ row: AccountRow) -> String {
        if abs(row.standing) < 0.5 { return "خالص" }
        return row.standing > 0 ? "عليه \(Theme.number(row.standing))" : "له \(Theme.number(-row.standing))"
    }

    private func save() async {
        // one key for this collection, kept on the form: a second press carries the same key, so the
        // rows it writes are the rows that are already there — not a second collection
        let batch = self.batch
        let day = date.isEmpty ? BooksTime.today() : date
        // التحصيل كتابة فيها يوم: يوم قبل بداية الفترة بيتقفل بنفس جملة المصروف قبل أي كتابة
        if let problem = SpendDates.problem(date: day, periodStart: model.doc.perStart) {
            model.error = problem
            return
        }
        let receiver = receivedBy.isEmpty ? "الخزنة" : receivedBy
        // A row left empty means «مقبوضش منه حاجة», so it is skipped. A row with something that is
        // not a figure stops the whole collection with its own sentence, naming the man (item 44):
        // a figure the app could not read must never be collected as zero.
        var pairs: [(String, Double)] = []
        for (key, text) in amounts {
            let name = model.doc.officers.first { $0.id == key }?.name ?? key
            let taken = NumberField.read(text).take("اللي اتقبض من \(name)", .optional)
            if let why = taken.sentence { model.error = why; return }
            if let amount = taken.figure, amount > 0.005 { pairs.append((key, amount)) }
        }
        guard !busy else { return }
        guard !pairs.isEmpty else {
            model.error = "مفيش مبالغ متقبوضة. اكتب اللي اتقبض من ضابط واحد على الأقل."
            return
        }
        // one collection is written once, so it is checked as a whole: a line asking for more than
        // that man owes stops the whole collection, and the line is named
        let standings = Dictionary(accounts.rows.map { ($0.officerID, $0.standing) },
                                   uniquingKeysWith: { first, _ in first })
        for pair in pairs {
            let name = model.doc.officers.first { $0.id == pair.0 }?.name ?? pair.0
            if let why = PaymentsEngine.collectProblem(standing: standings[pair.0] ?? 0,
                                                       amount: pair.1) {
                model.error = "«" + name + "»: " + why
                return
            }
        }
        busy = true
        defer { busy = false }
        saved = 0
        var lines: [String] = []
        for pair in pairs {
            let name = model.doc.officers.first { $0.id == pair.0 }?.name ?? pair.0
            lines.append("\(name) \(Theme.number(pair.1))")
        }
        let total = pairs.reduce(0.0) { $0 + $1.1 }
        // the same row a settle writes: with his name on it and the instant it was taken
        let named = pairs.map { pair in
            (id: pair.0, name: model.doc.officers.first { $0.id == pair.0 }?.name ?? "", amount: pair.1)
        }
        // the collection is money: the payments list is read whole through the guarded reader
        // before a batch goes into it (item 77ب), and collectedRows skips a row this batch
        // already wrote, so a double tap cannot collect a man twice
        guard let pays = model.writableRows("pays") else { model.refuseRowsWrite(); return }
        let result = PaymentsEngine.collectedRows(pays, batch: batch,
                                                  rows: named.map { ($0.id, $0.name, $0.amount) },
                                                  day: day, receiver: receiver)
        let written = result.written
        let ok = await model.writeDoc("تحصيل \(Theme.number(total)) جنيه من \(pairs.count) ضابط — استلمها \(receiver)") { doc in
            doc["pays"] = result.rows
        }
        if ok {
            saved = total
            savedCount = pairs.count
            amounts = [:]
            // a new key for the next collection: this one is written
            self.batch = UUID().uuidString
        }
        _ = written
    }
}


/// قرار التفريغ: الكسور اللي على الضباط، واللي هيتحصّل بعد ما تتفرّغ.
///
/// مابيكتبش في الدفتر حاجة: بيملا الخانات الفاضية بالجنيه الصحيح، والضابط بيدوس «تسجيل التحصيل»
/// بنفسه زي ما بيعمل دلوقتي — إحنا بس شلنا منه الحساب اليدوي (١٨١).
private struct FractionSheet: View {
    let rows: [FractionDecision.Row]
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(FractionDecision.summary(rows))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.label)
                }
                Section("الكسور") {
                    ForEach(rows) { row in
                        HStack(spacing: 8) {
                            Text(row.name).font(.system(size: 13, weight: .semibold))
                            Spacer(minLength: 4)
                            Text("واقف \(Theme.number(row.standing))")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                            Text("−\(Theme.number(row.dropped))")
                                .font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                            Text("= \(Theme.number(row.after))")
                                .font(.system(size: 12, weight: .semibold))
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                }
                Section {
                    Button("فرّغ الكسور واملا الخانات") {
                        apply()
                        dismiss()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .accessibilityIdentifier("fraction.apply")
                    Button("سيبها زي ما هي", role: .cancel) { dismiss() }
                        .font(.system(size: 13))
                } footer: {
                    Text("بيملا كل اللي عليه متبقي برقمه، ويسيب اللي ملهوش متبقي ويقولك مين اتساب. أي رقم كتبته بنفسك بيتبدّل باللي بيتملى — عدّله قبل ما تسجّل.")
                        .font(.system(size: 11))
                }
            }
            .navigationTitle("قرار التفريغ")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
