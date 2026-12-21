import SwiftUI

/// الموردين والعهد: what the Mays still owes each supplier, settling one, and the money
/// sitting in people's hands.
struct SuppliersView: View {
    @EnvironmentObject var model: AppModel

    @State private var paying: String?
    @State private var amount = ""
    @State private var date = ""
    /// the day picker under the payment is open
    @State private var picking = false
    @State private var openedSupplier: String?
    /// «مورد جديد»: the name box, the same alert مصروف opens.
    @State private var addingSupplier = false

    private var debts: [String: Double] { BalanceEngine.debts(model.doc) }

    /// Suppliers he has archived: not dealt with any more. They leave the three lists below and keep
    /// their money and their history — what is still owed to one of them is still owed, and it still
    /// counts on the card. They sit in their own section so the way back is on the screen.
    private var archivedNames: [String] { SupplierEngine.archived(model.rawDoc) }
    private var openDebts: [String: Double] {
        let hidden = Set(archivedNames)
        return debts.filter { !hidden.contains($0.key) }
    }

    private var owed: [(name: String, value: Double)] {
        openDebts.filter { $0.value > 0.005 }.map { ($0.key, $0.value) }.sorted { $0.value > $1.value }
    }
    private var total: Double { owed.reduce(0.0) { $0 + $1.value } }

    /// Every supplier the books carry with nothing owed on him — added from here or paid off in
    /// full. He used to be dropped off the screen the moment his debt reached zero, so a name that
    /// had just been written down appeared nowhere at all.
    private var noDebt: [(name: String, value: Double)] {
        openDebts.filter { abs($0.value) <= 0.005 }.map { ($0.key, $0.value) }.sorted { $0.name < $1.name }
    }

    /// Names the drawer has already paid more than they were owed, so the balance went negative.
    /// `value` is the amount paid beyond the debt, not the minus: it is money out of the drawer
    /// that no screen was showing.
    private var overpaid: [(name: String, value: Double)] {
        openDebts.filter { $0.value < -0.005 }.map { ($0.key, -$0.value) }.sorted { $0.value > $1.value }
    }

    private var custody: [(name: String, value: Double)] {
        // every name a custody balance can land on, including the man who paid for a purchase out
        // of his own pocket: he has no custody row, so building the list from `cl` alone dropped
        // him off the card
        let names = BalanceEngine.custodyNames(model.doc)
        return names
            .map { ($0, BalanceEngine.custodyBalance(model.doc, $0)) }
            .filter { abs($0.1) > 0.005 }
            .sorted { $0.1 > $1.1 }
    }

    /// اللوحة: الإجمالي في كارت عنابي، وتحته سطر بيقول كام مورد ليه فلوس.
    private var suppliersHero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("إجمالي المستحق للموردين")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(Theme.onPanel.opacity(0.85))
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(Theme.number(total))
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
                Text("جنيه").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.gold)
            }
            Text(owedWord)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.onPanel.opacity(0.9))
            Rectangle()
                .fill(Theme.onPanel.opacity(0.22))
                .frame(height: 1)
                .padding(.top, 4)
            HStack {
                Text("عهد مع المسؤولين")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.onPanel.opacity(0.85))
                Spacer()
                Text(Theme.number(custodySides.held))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
            }
            // وعليهم: الرقمين منفصلين، لأن واحد بيشيل ٢٠٠ وواحد عليه ٥٠ مش «١٥٠»
            if custodySides.owed > 0.005 {
                HStack {
                    Text("عليهم")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.onPanel.opacity(0.85))
                    Spacer()
                    Text(Theme.number(custodySides.owed))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.gold)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
    }

    private var custodySides: (held: Double, owed: Double) { BalanceEngine.custodySides(model.doc) }

    private var owedWord: String {
        switch owed.count {
        case 0: return "مفيش مورد ليه فلوس"
        case 1: return "مورد واحد ليه فلوس"
        case 2: return "موردين ليهم فلوس"
        default: return "\(owed.count) موردين ليهم فلوس"
        }
    }

    /// آخر حركة على المورد، من اللي في المستند: أحدث شراء أو أحدث سداد، أيهم بعد. مفيش حقل جديد.
    /// الشراء الممسوح بيتخطى، زي ما كل حساب بيتخطاه: الصف لسه في المستند بس مش حركة.
    private func lastMove(_ name: String) -> String {
        let buys = model.doc.buys.filter { $0.who == name && !$0.d.isEmpty && $0.del == nil }
        let pays = model.doc.spends.filter { $0.who == name && $0.k != "settle" && !$0.d.isEmpty }
        let lastBuy = buys.max { $0.d < $1.d }
        let lastPay = pays.max { $0.d < $1.d }
        switch (lastBuy, lastPay) {
        case (nil, nil):
            return "مفيش حركة مسجلة"
        case let (buy?, nil):
            return "آخر حركة — " + HomeEngine.dayLabel(buy.d) + " · شراء " + Theme.number(buy.total)
        case let (nil, pay?):
            return "آخر حركة — " + HomeEngine.dayLabel(pay.d) + " · سداد " + Theme.number(pay.amount)
        case let (buy?, pay?):
            if buy.d >= pay.d {
                return "آخر حركة — " + HomeEngine.dayLabel(buy.d) + " · شراء " + Theme.number(buy.total)
            }
            return "آخر حركة — " + HomeEngine.dayLabel(pay.d) + " · سداد " + Theme.number(pay.amount)
        }
    }

    /// السطر كامل: الحركة الأخيرة وتاريخها، وبعدها عمر الدين — من أقدم شراء لسه عليه فلوس لحد
    /// النهاردة، يعني من إمتى الدين واقف. التوزيع (كل سداد بيقفل أقدم شراء لسه مفتوح) في
    /// `BalanceEngine.oldestOpenBuyDate`، مش هنا، عشان يبقى متست ويبقى بنفس رقم `debts()`. الدين
    /// الافتتاحي مالوش تاريخ في المستند (Models.swift:658-667)، فلو الدين كله افتتاحي مفيش عمر
    /// يتحسب ومبنقولش رقم.
    private func lastMoveLine(_ name: String) -> String {
        guard let age = debtAgeText(name) else { return lastMove(name) }
        return lastMove(name) + " · " + age
    }

    private func debtAgeText(_ name: String) -> String? {
        guard let oldest = BalanceEngine.oldestOpenBuyDate(model.doc, supplier: name) else { return nil }
        let today = DayText.date(model.today) ?? Date()
        let days = Calendar.current.dateComponents([.day], from: oldest, to: today).day ?? 0
        switch days {
        case ..<1: return "عمر الدين بدأ النهارده"
        case 1: return "عمر الدين يوم"
        default: return "عمر الدين " + Theme.number(Double(days)) + " يوم"
        }
    }

    /// اللوحة: كل مورد في كارت، وفيه سطر آخر حركة، وزرار «حساب المورد وحركاته» جنب «سداد».
    /// اليوم اللي السداد بيتسجل عليه: اللي اتختار، أو يوم المستند لما مفيش اختيار.
    private var dayString: String { date.isEmpty ? model.today : date }

    /// اللوحة: كل مورد في كارت، وفيه سطر آخر حركة، وزرار «حساب المورد وحركاته» جنب «سداد».
    private func supplierCard(_ item: (name: String, value: Double)) -> some View {
        WhiteCard {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Theme.card2)
                        .frame(width: 40, height: 40)
                    Image(systemName: "shippingbox")
                        .font(.system(size: 17))
                        .foregroundColor(Theme.terra)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.label)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Theme.number(item.value))
                            .font(.system(size: 15, weight: .bold)).foregroundColor(Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                        Text("مستحقة").font(.system(size: 10)).foregroundColor(Theme.muted)
                    }
                    Text(lastMoveLine(item.name)).font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            if paying == item.name {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        TextField("المبلغ", text: $amount)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("suppliers.amount")
                        Button("سداد") { Task { await settle(item.name) } }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.onAction)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Theme.action).clipShape(Capsule())
                        Button("إلغاء") { paying = nil }
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                    // اليوم اللي الفلوس خرجت فيه، بيتختار مش بيتفترض: سداد اتسلّم امبارح كان
                    // بيتسجل بتاريخ النهاردة، فاليوم الغلط هو اللي بيتحرك في الخزنة
                    Button {
                        picking.toggle()
                    } label: {
                        HStack {
                            Text("تاريخ السداد").font(.system(size: 11)).foregroundColor(Theme.muted)
                            Spacer(minLength: 0)
                            Text(HomeEngine.dayLabel(dayString))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                            Image(systemName: "calendar").font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("suppliers.date")
                    if picking {
                        InlineDayPicker(label: "تاريخ السداد", day: dayString) { picked in
                            var chosen = dayString
                            var open = picking
                            DayPick.apply(picked, day: &chosen, open: &open)
                            date = chosen
                            picking = open
                        }
                    }
                }
            } else {
                // he asked for the way into the supplier's account and his movements back in the card,
                // quiet beside the payment: an outlined capsule next to the filled maroon «سداد»
                HStack(spacing: 8) {
                    // اللوحة: «سداد» المليان على اليمين و«حساب المورد وحركاته» المفرّغ على الشمال،
                    // فالزرار اللي بيحرّك فلوس هو اللي تحت الإيد الأول
                    Button("سداد") {
                        paying = item.name
                        amount = Theme.number(item.value)
                        date = ""
                        picking = false
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.action))
                    Button {
                        openedSupplier = item.name
                    } label: {
                        HStack(spacing: 4) {
                            Text("حساب المورد وحركاته")
                            Image(systemName: "chevron.left").font(.system(size: 9, weight: .bold))
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().stroke(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    // «حساب المورد وحركاته» is what opens his sheet; the card around it has no
                    // gesture, so a test (or a tap) aimed at the card's middle opens nothing
                    .accessibilityIdentifier("supplier.open." + item.name)
                }
            }
        }
    }

    var body: some View {
        ScreenList("suppliers.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: SuppliersView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            // the hero is a panel card of its own; wrapping it in a KitSection put it inside a
            // white card as well, which is two cards for one figure
            suppliersHero
                .kitRow()


            KitSection("موردين ليهم فلوس") {
                if owed.isEmpty {
                    Text("مفيش مستحقات.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(owed, id: \.name) { item in
                        supplierCard(item)
                            .listRowBackground(Color.clear)
                            // named by the supplier, so a walk can open his sheet and photograph the
                            // figure on it instead of guessing where his row fell
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("supplier.row." + item.name)
                    }
                }
            }


            // A supplier with nothing owed is still a supplier: the name exists in the books, and a
            // name that shows nowhere is a name he cannot check. Quiet rows, the amount said in
            // words rather than as a zero. No button on the row: a «سداد» that can never do anything
            // reads as broken. The counter above stays «موردين ليهم فلوس» and counts only the owed.
            if !noDebt.isEmpty {
                SectionHead(title: "موردين مسجلين")
                    .padding(.horizontal, 4)
                    .listRowBackground(Color.clear)

                KitSection {
                    ForEach(noDebt, id: \.name) { item in
                        // a supplier whose account is settled still has movements, and the way into
                        // them lives on his card. The row used to be plain text, so the man who had
                        // just paid off his account could not open his own history (١٥٥).
                        Button {
                            openedSupplier = item.name
                        } label: {
                            HStack(spacing: 10) {
                                Text(item.name)
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.label)
                                Spacer(minLength: 0)
                                Text("مفيش مستحقات")
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.muted)
                                HStack(spacing: 4) {
                                    Text("حركاته")
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.terra)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("suppliers.settled")
                        .listRowBackground(Theme.card)
                    }
                }
            }


            // Money already paid beyond the debt. The balance is negative, so the owed list could
            // never hold him and the total above must not move: it is money he has already spent,
            // and until now it appeared on no screen at all.
            if !overpaid.isEmpty {
                SectionHead(title: "موردين دفعوا زيادة")
                    .padding(.horizontal, 4)
                    .listRowBackground(Color.clear)

                KitSection {
                    ForEach(overpaid, id: \.name) { item in
                        HStack(spacing: 10) {
                            Text(item.name)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.label)
                            Spacer(minLength: 0)
                            Text("دفع زيادة")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                            Text(Theme.number(item.value))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }


            // الموردين اللي اتأرشفوا: مش في قوايم السداد والاختيار، لكن مستحقاتهم لسه محسوبة،
            // وتاريخهم لسه باسمهم. القسم ده هو الطريق الراجع.
            if !archivedNames.isEmpty {
                SectionHead(title: "موردين متأرشفين")
                    .padding(.horizontal, 4)
                    .listRowBackground(Color.clear)

                KitSection {
                    ForEach(archivedNames, id: \.self) { name in
                        Button {
                            openedSupplier = name
                        } label: {
                            HStack(spacing: 10) {
                                Text(name)
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.label)
                                Spacer(minLength: 0)
                                Text(Theme.number(debts[name] ?? 0))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }


            SectionHead(title: "العهد مع المسؤولين")
                .padding(.horizontal, 4)
                .listRowBackground(Color.clear)

            if custody.isEmpty {
                // اللوحة: الحالة الفاضية ليها شكلها، بحدود متقطّعة وعلامة صح هادية.
                VStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Theme.green.opacity(0.14)).frame(width: 44, height: 44)
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Theme.green)
                    }
                    Text("مفيش مستحقات ولا عهد.")
                        .font(.system(size: 13, weight: .medium)).foregroundColor(Theme.label)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(RoundedRectangle(cornerRadius: 14)
                    .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                .listRowBackground(Color.clear)
            } else {
                KitSection {
                    ForEach(custody, id: \.name) { item in
                        HStack {
                            Text(item.name).font(.system(size: 13)).foregroundColor(Theme.label)
                            Spacer()
                            Text(Theme.number(item.value))
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }



            KitSection {
                Text("سداد المورد بيخرج من الخزنة وبينقص اللي ليه. اللي ليه = ديون افتتاحية + اللي لسه على كل شراء − كل اللي اتدفع له من الخزنة. لو اتدفع له أكتر من اللي ليه بيظهر «دفع زيادة».")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted.opacity(0.9))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .listRowBackground(Color.clear)
            }

        }
        .sheet(item: Binding(
            get: { openedSupplier.map { SupplierTarget(id: $0) } },
            set: { openedSupplier = $0?.id }
        )) { target in
            SupplierDetailView(name: target.id, doc: model.doc) {
                // the account screen's «سداد» lands on the same flow the row's «سداد» starts (١٨٤)
                openedSupplier = nil
                paying = target.id
                amount = Theme.number(BalanceEngine.debts(model.doc)[target.id] ?? 0)
                date = ""
                picking = false
            }
        }
        .navigationTitle("الموردين والعهد")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The design pack's page for this screen has no «+»: he asked for one after failing to
            // find any way to add a supplier anywhere in the app, so the entry point outranks the
            // drawing. Same alert مصروف opens, so the name is written one way only.
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    addingSupplier = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                .accessibilityLabel("مورد جديد")
                .accessibilityIdentifier("suppliers.add")
            }
        }
        .newSupplierPrompt(isPresented: $addingSupplier)
    }

    private func settle(_ supplier: String) async {
        // the amount paid to the supplier (item 44): a figure bigger than zero, or its sentence
        let taken = NumberField.read(amount).takePositive("المبلغ")
        guard let value = taken.figure else { model.error = taken.sentence; return }
        // A payment bigger than the debt is refused. It leaves the debt negative, he drops off every
        // list that shows a debt, and the difference is money the drawer paid with nothing on any
        // screen pointing at it. An advance may be something he wants one day; it cannot be something
        // the app does quietly by default.
        let owed = BalanceEngine.debts(model.doc)[supplier] ?? 0
        if value > owed + 0.005 {
            model.error = "عليه " + Theme.number(max(0, owed)) + " جنيه بس لـ " + supplier
                + "، فمش هسدد " + Theme.number(value) + ". عدّل المبلغ."
            return
        }
        let day = date.isEmpty ? BooksTime.today() : date
        // سداد المورد كتابة فيها يوم: يوم قبل بداية الفترة بيترفض بنفس جملة المصروف قبل الكتابة
        if let problem = SpendDates.problem(date: day, periodStart: model.doc.perStart) {
            model.error = problem
            return
        }
        // the row carries its own id, like every spend SpendEngine writes: the trash finds a row by
        // id, and an id-less row decoded to "" — so deleting one payment took the first id-less row
        // in the document instead, and a different supplier's debt moved
        let id = UUID().uuidString
        let row = SpendEngine.row(who: supplier, amount: value, date: day,
                                  period: model.rawDoc["per"] as? Double ?? 0, id: id,
                                  at: Date().timeIntervalSince1970 * 1000)
        let ok = await model.appendRow("sp", row: row,
                                       log: "سداد \(Theme.number(value)) جنيه لـ \(supplier)")
        if ok { paying = nil; amount = ""; date = ""; picking = false }
    }
}
