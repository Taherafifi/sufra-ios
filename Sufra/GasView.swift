import SwiftUI

/// غاز الأنبوبة: the cylinder's money goes onto the meals that burned it, and from there onto
/// the men who ate them. The screen shows what the cylinder is holding, which meals are waiting
/// for their gas, and exactly what each will carry before anything is written.
struct GasView: View {
    @EnvironmentObject var model: AppModel

    @State private var leftText = ""
    @State private var busy = false
    /// the two presses that move the cylinder's money ask first, and the alert says the figure
    @State private var askEmpty = false
    @State private var askReverse = false

    private var cylinder: GasCylinder? { GasSource.active(model.doc) }
    private var parked: [GasCylinder] { GasSource.waiting(model.doc) }
    private var reminder: GasReminderEngine.State { GasReminderEngine.state(model.doc) }
    /// the last cylinder in use, which is the only one whose distribution can be taken back
    private var reversible: GasEngine.Reverse? {
        guard let last = model.doc.gasCylinders.filter({ !$0.waiting }).last else { return nil }
        return GasEngine.reverseCheck(model.doc, cylinderID: last.id)
    }
    /// Cylinders marked closed that still hold gas: their value is in neither غاز الأنبوبة nor
    /// المرحّل until one of the two ways out is taken.
    private var strandedGas: [GasEngine.Stranded] { GasEngine.stranded(model.doc) }
    private var waiting: [GasEngine.Pending] {
        guard let cylinder else { return [] }
        return GasEngine.pending(model.doc, cylinderID: cylinder.id)
    }
    private var charged: [Meal] {
        guard let cylinder else { return [] }
        return model.doc.meals.filter { $0.gasCylinder == cylinder.id && $0.gasCents != nil }
    }
    /// What is left in the cylinder (item 44). Empty means «مش عارف»: no plan, nothing written.
    /// Text that is not a figure is refused rather than read as zero, because the gas is money that
    /// gets spread over the meals.
    private var leftTaken: NumberField.Taken {
        NumberField.read(leftText).take("فاضل كام جنيه في الأنبوبة", .optional)
    }
    private var emptyMessage: String {
        guard let cylinder else { return "" }
        return GasEngine.emptyConfirmation(model.doc, cylinderID: cylinder.id)
    }
    private var leftValue: Double? { leftTaken.figure }
    private var plan: GasEngine.Plan? {
        guard let cylinder, let left = leftValue else { return nil }
        return GasEngine.plan(model.doc, cylinderID: cylinder.id, leftInCylinder: left)
    }

    var body: some View {
        ScreenList("gas.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: GasView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                CardBox {
                    if let cylinder {
                        MoneyLine(label: "الباقي في الأنبوبة", value: cylinder.remainingCents / 100, bold: true)
                        MoneyLine(label: "وجبات مستنية غازها", value: Double(waiting.count))
                        MoneyLine(label: "وجبات اتحسب عليها غاز", value: Double(charged.count))
                    } else {
                        Text("مفيش أنبوبة غاز مفتوحة. سجّل أنبوبة من المشتريات، وهي هتفتح لوحدها.")
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                    }
                }
                .listRowBackground(Theme.card)
            }


            if !strandedGas.isEmpty {
                KitSection("أنبوبة مقفولة وفيها باقي") {
                    ForEach(strandedGas) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.text)
                                .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                            Text(item.fix)
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                        Button("افتح الأنبوبة تاني") {
                            Task { _ = await model.reopenStrandedCylinder(item.id) }
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                    }
                }

            }

            if let cylinder, cylinder.isFree {
                KitSection("قفل أنبوبة الصرف") {
                    Text("أنبوبة صرف — مجانية: مفيش مبلغ فيها، فمفيش حاجة تتحمّل على الوجبات. "
                         + "لما تقفلها العلامة بتتشال من الوجبات اللي كانت متعلّمة عليها.")
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                    if !waiting.isEmpty {
                        Text("\(waiting.count) وجبة متعلّم عليها استخدام الغاز وهيتشال عنها لما تقفلها.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                    PrimaryButton(title: busy ? "بيقفل..." : "الأنبوبة خلصت — اقفلها",
                                  enabled: !busy) {
                        Task { await closeFreeCylinder() }
                    }
                    .listRowBackground(Theme.card)
                }

            } else if cylinder != nil {
                KitSection("توزيع الغاز") {
                    FieldRow(label: "فاضل كام جنيه في الأنبوبة؟", text: $leftText,
                             keyboard: .decimalPad, latin: true, digitsOnly: true,
                             hint: NumberField.read(leftText).typedRefusal("فاضل كام جنيه في الأنبوبة", need: .optional))
                        .listRowBackground(Theme.card)
                    if let plan {
                        if plan.ok {
                            MoneyLine(label: "هيتوزّع على \(plan.meals.count) وجبة",
                                      value: Double(plan.costCents) / 100, tint: Theme.red)
                            MoneyLine(label: "يفضل في الأنبوبة",
                                      value: Double(plan.remainingCents) / 100, tint: Theme.green)
                            ForEach(Array(plan.meals.enumerated()), id: \.element) { index, mealID in
                                MoneyLine(label: mealLabel(mealID),
                                          value: Double(plan.cents(forMealAt: index)) / 100)
                            }
                        } else {
                            Text(plan.error)
                                .font(.system(size: 12)).foregroundColor(Theme.red)
                        }
                    }
                    PrimaryButton(title: busy ? "بيوزّع..." : "وزّع على الوجبات",
                                  enabled: !busy && (plan?.ok ?? false)) {
                        Task { await commit() }
                    }
                    Button("الأنبوبة خلصت — وزّع الباقي كله") { askEmpty = true }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .disabled(busy)
                        .listRowBackground(Theme.card)
                }

            }

            if let reversible {
                KitSection("التراجع عن توزيع") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("توزيع في الفترة المفتوحة")
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            Text("آخر توزيع حطّ \(Theme.number(reversible.cents / 100)) جنيه على \(reversible.mealIds.count) وجبة. تقدر تلغيه وترجّع الباقي للأنبوبة طول ما الفترة دي مفتوحة.")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                        Spacer()
                    }
                    .listRowBackground(Theme.card)
                    Button("إلغاء التوزيع") { askReverse = true }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                    .listRowBackground(Theme.card)
                }

            }

            if reminder.shown {
                KitSection("تذكير الأنبوبة") {
                    GasReminderRow(level: reminder.level, meals: reminder.n, life: reminder.life)
                        .listRowBackground(Theme.card)
                    Button("خلصت — سجّلها") {
                        Task { _ = await model.gasReminderChanged() }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                    Button("لسه شغالة") {
                        Task { await model.gasReminderLater() }
                    }
                    .font(.system(size: 13)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                }

            }

            if !parked.isEmpty {
                KitSection("أنبوبة مستنية دورها") {
                    ForEach(parked, id: \.id) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("مستنية دورها · لسه مقفولة، ومفيش وجبة اتحسب عليها")
                                .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                            Text("فاضل فيها \(Theme.number(c.remainingCents / 100)) جنيه، وباقيها هيفضل على الميس لحد ما تبدأها.")
                                .font(.system(size: 10)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                    if let problem = GasEngine.activationProblem(model.doc) {
                        Text(problem)
                            .font(.system(size: 11)).foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                        Button("اقفل الشغالة على الباقي وابدأ المستنية") {
                            Task { _ = await model.parkOpenCylinderAndStartWaiting() }
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                    } else if parked.count == 1 {
                        Button("ابدأ استخدامها") {
                            Task { _ = await model.activateWaitingCylinder(parked[0].id) }
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                    } else {
                        ForEach(parked, id: \.id) { c in
                            Button("ابدأ استخدام الأنبوبة \(String(c.id.suffix(4)))") {
                                Task { _ = await model.activateWaitingCylinder(c.id) }
                            }
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                            .listRowBackground(Theme.card)
                        }
                    }
                }

            }

            if !waiting.isEmpty {
                KitSection("مستنية غاز") {
                    ForEach(waiting) { meal in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meal.name).font(.system(size: 13)).foregroundColor(Theme.label)
                                Text(meal.date.isEmpty ? "من غير تاريخ" : HomeEngine.dayLabel(meal.date))
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            Spacer()
                            Text("\(meal.eaters.count) أكلوا")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                    }
                }

            }

            if !charged.isEmpty {
                KitSection("غاز اتحسب") {
                    ForEach(charged, id: \.id) { meal in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meal.name).font(.system(size: 13)).foregroundColor(Theme.label)
                                Text(meal.date.isEmpty ? "من غير تاريخ" : HomeEngine.dayLabel(meal.date))
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            Spacer()
                            Text(Theme.number(MealEngine.gasCost(meal)))
                                .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                }

            }


            KitSection {
                Text("غاز الأنبوبة بيتحسب على اللي أكل الوجبة بس. اللي بتكتبه هنا هو اللي فاضل في الأنبوبة، والفرق هو اللي بيتوزّع.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .task { await model.startGasReminder() }
        .navigationTitle("غاز الأنبوبة")
        .navigationBarTitleDisplayMode(.inline)
        .alert("تقفل الأنبوبة وتوزّع الباقي؟", isPresented: $askEmpty) {
            Button("وزّع", role: .destructive) { Task { await emptyCylinder() } }
            Button("إلغاء", role: .cancel) { }
        } message: {
            Text(emptyMessage)
        }
        .alert("تلغي التوزيع؟", isPresented: $askReverse) {
            Button("الغي", role: .destructive) {
                guard let reversible else { return }
                Task { _ = await model.reverseGasDistribution(cylinderID: reversible.cylinderID) }
            }
            Button("إلغاء", role: .cancel) { }
        } message: {
            Text(reversible.map(GasEngine.reverseConfirmation) ?? "")
        }
    }

    private func mealLabel(_ id: String) -> String {
        guard let meal = model.doc.meals.first(where: { $0.id == id }) else { return id }
        return meal.name + (meal.date.isEmpty ? "" : " · " + HomeEngine.dayLabel(meal.date))
    }

    private func commit() async {
        guard let cylinder else { return }
        if let why = leftTaken.sentence { model.error = why; return }
        guard let left = leftTaken.figure else { return }
        busy = true
        defer { busy = false }
        _ = await model.distributeGas(cylinderID: cylinder.id, leftInCylinder: left)
    }

    /// «أنبوبة صرف» holds nothing, so there is nothing to type: it is closed as it stands.
    private func closeFreeCylinder() async {
        guard let cylinder else { return }
        busy = true
        defer { busy = false }
        _ = await model.distributeGas(cylinderID: cylinder.id, leftInCylinder: 0)
    }

    private func emptyCylinder() async {
        guard let cylinder else { return }
        leftText = "0"
        busy = true
        defer { busy = false }
        _ = await model.distributeGas(cylinderID: cylinder.id, leftInCylinder: 0)
    }
}

/// The cylinder reminder: how many meals it has taken and whether it is nearly done.
struct GasReminderRow: View {
    let level: Int
    let meals: Int
    let life: Double

    private var title: String { level >= 2 ? "الأنبوبة شكلك خلصت" : "الأنبوبة قربت تخلص" }
    private var tint: Color { level >= 2 ? Theme.red : Theme.label }
    private var detail: String {
        var text = "عدّت \(meals) وجبة على الأنبوبة دي"
        if life > 0 { text += " · عمرها المعتاد \(Int(life)) وجبة" }
        return text
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(tint)
                Text(detail).font(.system(size: 11)).foregroundColor(Theme.muted)
            }
            Spacer()
        }
    }
}
