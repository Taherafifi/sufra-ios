import SwiftUI

/// الشاشات اللي تاب الوجبات بيفتحها: القيمة هي اللي بتتزق على مسار التاب.
enum MealsRoute: Hashable {
    case plan, suggest
}

/// الوجبات: the meals of the period, each with its per-head share, its guests and where its
/// ingredients came from.
///
/// The screen is only placement and state. The card, the saved-meal row, the meal row and the chip
/// group are each their own small view with plain stored properties. That shape is not tidying: one
/// body holding the rows, the chips and the swipe menu in a single expression is exactly what the
/// type checker could not solve in build 13 and build 14, and there is no compiler here to ask.
struct MealsView: View {
    @EnvironmentObject var model: AppModel

    @State private var showForm = false
    /// the type the form opens on when the card named the meal; empty means the form's own default
    @State private var formType = ""
    @State private var pendingDelete: Meal?
    /// the template being opened as a new meal
    @State private var opened: MealTemplate?
    /// the meal being edited
    @State private var editing: Meal?
    /// the chip the meals list is filtered by: -1 is «الكل»
    @State private var filter = -1
    /// the meal waiting to be kept as a template, when a template of that name is already saved (٢٠٩)
    @State private var replacingTemplate = PendingDecision<Meal>()
    @State private var replacedTemplateName = ""

    private var templates: [MealTemplate] { TemplateEngine.all(model.rawDoc) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            list
        }
        .navigationDestination(for: MealsRoute.self) { route in
            switch route {
            case .plan: MealPlanView()
            case .suggest: SuggestView()
            }
        }
        .navigationTitle("الوجبات")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { addButton }
        }
        .sheet(isPresented: $showForm) {
            MealFormView(type: formType)
                .environmentObject(model)
        }
        .sheet(item: $opened) { template in
            MealFormView(template: template)
                .environmentObject(model)
        }
        .sheet(item: $editing) { meal in
            MealFormView(editing: meal)
                .environmentObject(model)
        }
        .confirmationDialog("تحذف الوجبة دي؟", isPresented: deleteAsk, titleVisibility: .visible) {
            deleteButtons
        }
        .confirmationDialog("فيه قالب بنفس الاسم",
                            isPresented: Binding(get: { replacingTemplate.isAsking },
                                                 set: { if !$0 { replacingTemplate.cancel() } }),
                            titleVisibility: .visible) {
            Button("استبدل القالب", role: .destructive) {
                // taken before the dialog closes, like every other decision on a row
                if let meal = replacingTemplate.take() { Task { await saveTemplate(meal) } }
            }
            Button("سيب القديم", role: .cancel) { replacingTemplate.cancel() }
        } message: {
            Text("القالب «" + replacedTemplateName + "» هيتستبدل بالنسخة الجديدة.")
        }
    }

    // MARK: the page

    private var list: some View {
        List {
            summaryCard
            errorCard
            mealNudgeCard
            savedMeals
            mealsCard
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .tabBarClearance()
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .refreshable { await model.loadInventory() }
        .accessibilityIdentifier("meal.root")
    }

    private var summaryCard: some View {
        MealsSummaryCard(cost: costText, caption: summaryCaption, cells: summaryCells)
            .kitRow()
    }

    /// The meal type of today that is not written down yet, the same rule التقفيل uses.
    private var openMealType: String? {
        let recorded = Set(model.doc.meals.filter { $0.date == model.today }.map { $0.t })
        return MealEngine.types.first { !recorded.contains($0) }
    }

    /// اللوحة: كارت تنبيه بالوجبة اللي لسه ما اتسجلتش النهاردة، وزرار بيفتح الفورم عليها.
    @ViewBuilder
    private var mealNudgeCard: some View {
        if let target = MealNudgeTarget.target(open: openMealType) {
            // same rule as الرئيسية: the card's words and the form's type come from one target (١٥٦)
            MealNudge(title: target.title,
                      note: "سجّله عشان تكلفته ما تفوتش على الميس",
                      button: target.button,
                      buttonID: "meal.nudge") {
                formType = target.type
                showForm = true
            }
            .kitRow()
        }
    }

    @ViewBuilder
    private var errorCard: some View {
        if let message = model.error {
            StatusCard(.bad) {
                Text(message).foregroundColor(Theme.red)
            }
            .kitRow()
        }
    }

    @ViewBuilder
    private var savedMeals: some View {
        if !templates.isEmpty {
            SavedMealsCard(templates: templates,
                           onOpen: openTemplate,
                           onDelete: deleteTemplate)
                .kitRow()
        }
    }

    private var mealsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            chips
            mealsBody
        }
        .kitRow()
    }

    @ViewBuilder
    private var chips: some View {
        if !model.doc.meals.isEmpty {
            TypeChips(labels: typeLabels, selection: $filter, offset: 1)
        }
    }

    @ViewBuilder
    private var mealsBody: some View {
        if ListState.showsLoading(isLoading: model.loading, isEmpty: model.doc.meals.isEmpty) {
            LoadingRow()
        } else if model.doc.meals.isEmpty {
            EmptyState(line: "مفيش وجبات مسجلة. اضغط + وسجّل أول وجبة.")
        } else if shownRows.isEmpty {
            EmptyState(line: "مفيش وجبات من النوع ده في الفترة دي.")
        } else {
            mealDays
        }
    }

    /// The meals grouped by their day, the way the panel draws them: a quiet line with the day and
    /// what it came to, then one card per meal under it.
    ///
    /// The store's units are worked out once here and handed to every row: reading them per row ran
    /// a whole stock computation for each meal, so a long list got slower the longer it got.
    private var mealDays: some View {
        let units = MealEngine.unitsByItem(model.doc)
        return ForEach(shownDays) { day in
            VStack(alignment: .leading, spacing: 8) {
                dayHead(day.id, rows: day.rows)
                ForEach(day.rows, id: \.meal.id) { row in
                    MealCard(row: row, note: rowNote(row, units: units), arithmetic: arithmetic(row))
                        .contentShape(Rectangle())
                        .onTapGesture { editing = row.meal }
                        .contextMenu { rowActions(row) }
                }
            }
        }
    }

    private func dayHead(_ date: String, rows: [MealRow]) -> some View {
        var total = 0.0
        for row in rows { total += row.total }
        let word = rows.count == 1 ? "وجبة واحدة" : "\(rows.count) وجبات"
        let summary = word + " · " + Theme.number(total) + " جنيه"
        return HStack(spacing: 6) {
            Text(HomeEngine.dayLabel(date))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.label)
            Spacer(minLength: 6)
            Text(summary)
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
        }
    }

    /// The meals on the screen, grouped by day in the order the engine gives them.
    private var shownDays: [MealDay] {
        var order: [String] = []
        var byDay: [String: [MealRow]] = [:]
        for row in shownRows {
            if byDay[row.meal.date] == nil { order.append(row.meal.date) }
            byDay[row.meal.date, default: []].append(row)
        }
        return order.map { MealDay(id: $0, rows: byDay[$0] ?? []) }
    }

    @ViewBuilder
    private func rowActions(_ row: MealRow) -> some View {
        Button(role: .destructive) {
            pendingDelete = row.meal
        } label: {
            Label("احذف", systemImage: "trash")
        }
        Button {
            editing = row.meal
        } label: {
            Label("تعديل", systemImage: "pencil")
        }
        .tint(Theme.terra)
        Button {
            keepAsTemplate(row.meal)
        } label: {
            Label("كقالب", systemImage: "square.on.square")
        }
        .tint(Theme.gold)
        if MealEdit.hasGas(row.meal) {
            Button {
                returnGas(row.meal)
            } label: {
                Label("رجّع توزيع الغاز", systemImage: "arrow.uturn.backward")
            }
            .tint(Theme.red)
        }
    }

    // MARK: the toolbar

    private var moreMenu: some View {
        Menu {
            NavigationLink(value: MealsRoute.plan) { Label("الجدول", systemImage: "calendar") }
            NavigationLink(value: MealsRoute.suggest) { Label("اقتراح", systemImage: "lightbulb") }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityIdentifier("meals.more")
    }

    private var addButton: some View {
        Button {
            showForm = true
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityIdentifier("meal.add")
    }

    private var deleteAsk: Binding<Bool> {
        Binding(get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } })
    }

    @ViewBuilder
    private var deleteButtons: some View {
        // the row is carried by the button itself: the dialog clears `pendingDelete` as it closes, so
        // a button that read it afterwards always found nothing and the delete never ran
        if let meal = pendingDelete {
            Button("احذف", role: .destructive) { confirmDelete(meal) }
        }
        Button("إلغاء", role: .cancel) { pendingDelete = nil }
    }

    // MARK: the figures and the words

    private var costText: String {
        Theme.number(MealEngine.summary(model.doc).cost)
    }

    private var summaryCells: [HeroGrid.Cell] {
        let summary = MealEngine.summary(model.doc)
        let food = HeroGrid.Cell(caption: "الأكل", value: Theme.number(summary.cost))
        let gas = HeroGrid.Cell(caption: "غاز", value: Theme.number(summary.gas))
        let average = HeroGrid.Cell(caption: "متوسط الفرد", value: Theme.number(summary.average))
        return [food, gas, average]
    }

    /// «تكلفة الوجبات الكاملة · 7 وجبات · 30 نصيب»: the caption the panel puts above the figure,
    /// so the count and the shares are read as one line instead of taking two of the three cells.
    private var summaryCaption: String {
        let summary = MealEngine.summary(model.doc)
        let meals = summary.count == 1 ? "وجبة واحدة" : "\(summary.count) وجبات"
        return "تكلفة الوجبات الكاملة · " + meals + " · " + MealEngine.portionsText(summary.portions)
    }

    private var typeLabels: [String] {
        var labels: [String] = ["الكل"]
        for type in MealEngine.types {
            labels.append(MealEngine.typeLabel(type))
        }
        return labels
    }

    private var shownRows: [MealRow] {
        let rows = MealEngine.rows(model.doc)
        guard filter >= 0, filter < MealEngine.types.count else { return rows }
        let type = MealEngine.types[filter]
        return rows.filter { $0.meal.t == type }
    }

    /// The quiet line under a meal's name: the shares, then the ingredients with their units. The
    /// day is on the header above and the type is the chip beside the name, so neither is repeated
    /// here, and the per-head figure is the green one on the other side of the row.
    private func rowNote(_ row: MealRow, units: [String: String]) -> String {
        var parts: [String] = [MealEngine.portionsText(row.portions)]
        parts.append(MealEngine.ingredientsLine(row.meal, units: units))
        return parts.joined(separator: " · ")
    }

    /// The arithmetic the row's figures came from, as one thin line under a divider. Same wording
    /// as the panel, so the split can be checked without leaving the list; the bordered strip it
    /// used to sit in is what made the card tall.
    private func arithmetic(_ row: MealRow) -> String? {
        guard row.total > 0.005 else { return nil }
        let food = Theme.number(row.food)
        let gas = Theme.number(row.gas)
        if row.gas > 0.005, row.portions > 0.005 {
            return "أكل " + food + " + غاز " + gas + " = " + Theme.number(row.total)
                + " · للفرد " + Theme.number(row.food / row.portions)
                + " أكتر و" + Theme.number(row.gas / row.portions) + " غاز"
        }
        if row.gas > 0.005 {
            return "أكل " + food + " + غاز " + gas + " = " + Theme.number(row.total)
        }
        if row.portions > 0.005 {
            return "أكل " + food + " ÷ " + Theme.number(row.portions)
                + " نصيب = " + Theme.number(row.food / row.portions) + " للفرد"
        }
        return "أكل " + food + " = " + Theme.number(row.total)
    }

    // MARK: what the rows do

    private func openTemplate(_ template: MealTemplate) {
        opened = template
    }

    private func deleteTemplate(_ template: MealTemplate) {
        Task { await removeTemplate(template) }
    }

    private func keepAsTemplate(_ meal: Meal) {
        // a template of the same name is replaced by the web app's rule; the app says so first,
        // because the old version is gone once it is written (٢٠٩)
        if let existing = TemplateEngine.existing(model.rawDoc, name: meal.name) {
            replacedTemplateName = existing.name
            replacingTemplate.ask(meal)
            return
        }
        Task { await saveTemplate(meal) }
    }

    private func returnGas(_ meal: Meal) {
        Task { _ = await model.reverseMealGas(meal) }
    }

    private func confirmDelete(_ meal: Meal) {
        pendingDelete = nil
        Task { await model.deleteMeal(meal) }
    }

    private func saveTemplate(_ meal: Meal) async {
        let id = "t" + String(UUID().uuidString.prefix(8))
        guard let next = TemplateEngine.saved(model.rawDoc, from: meal, id: id) else {
            model.refuseRowsWrite()
            return
        }
        _ = await model.writeDoc("حفظ وجبة كقالب: " + meal.name) { doc in
            doc = next
        }
    }

    private func removeTemplate(_ template: MealTemplate) async {
        guard let next = TemplateEngine.removed(model.rawDoc, id: template.id) else {
            model.refuseRowsWrite()
            return
        }
        // بند ٢٥٨: مسح القالب بيسجّل نسخة على ستاك «تراجع» كمان.
        guard let snapshotted = UndoStack.push(model.rawDoc, label: "مسح قالب: " + template.name,
                                               at: Date().timeIntervalSince1970 * 1000) else {
            model.refuseRowsWrite()
            return
        }
        var merged = snapshotted
        if let rows = next["tmpl"] { merged["tmpl"] = rows }
        _ = await model.writeDoc("مسح قالب: " + template.name) { doc in
            doc = merged
        }
    }
}

// MARK: - the pieces

/// The maroon card: one big figure and the four small ones under it, handed over finished.
private struct MealsSummaryCard: View {
    let cost: String
    let caption: String
    let cells: [HeroGrid.Cell]

    var body: some View {
        HeroCard {
            HeroFigure(caption: caption, value: cost, unit: "جنيه")
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("meal.cost")
            GoldRule(width: nil, height: 1)
            // three cells on one line, the way the panel draws them: the meals, their portions and
            // what a head came to. The gas cell the grid used to carry is not in the panel.
            HStack(alignment: .top, spacing: 10) {
                ForEach(cells) { cell in
                    HeroFigure(caption: cell.caption, value: cell.value, tint: cell.tint, big: false)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

/// The saved meals: one row each, tap to open it as a new meal, swipe to drop the template.
private struct SavedMealsCard: View {
    let templates: [MealTemplate]
    let onOpen: (MealTemplate) -> Void
    let onDelete: (MealTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHead(title: "وجبات محفوظة", trailing: countText)
            WhiteCard {
                rows
                hint
            }
        }
    }

    private var countText: String { "\(templates.count)" }

    private var rows: some View {
        let last = templates.count - 1
        return ForEach(Array(templates.enumerated()), id: \.element.id) { index, template in
            SavedMealRow(template: template,
                         last: index == last,
                         onOpen: onOpen,
                         onDelete: onDelete)
        }
    }

    private var hint: some View {
        Text("دوس على وجبة محفوظة تفتح وجبة جديدة بنفس المكوّنات.")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
    }
}

private struct SavedMealRow: View {
    let template: MealTemplate
    let last: Bool
    let onOpen: (MealTemplate) -> Void
    let onDelete: (MealTemplate) -> Void

    var body: some View {
        VStack(spacing: 0) {
            openButton
            if !last {
                divider
            }
        }
    }

    private var openButton: some View {
        Button {
            onOpen(template)
        } label: {
            KitRow(name: template.name, note: noteText, initial: initialText, divider: false)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            deleteButton
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            onDelete(template)
        } label: {
            Label("امسح القالب", systemImage: "trash")
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    private var noteText: String {
        "\(template.ings.count) مكوّن · \(template.eaters.count) أكلوا"
    }

    private var initialText: String {
        String(template.name.prefix(1))
    }
}

/// One meal: its name, its figures, its gas if it has any, and the line that says what went into it.
/// One day of meals: the date it belongs to and the meals under it.
private struct MealDay: Identifiable {
    let id: String
    let rows: [MealRow]
}

/// One meal as its own card: the dish and its line, the figure on the other side, the ingredients,
/// the guests when there are any, the gas when the meal drew one, and the arithmetic under it.
private struct MealCard: View {
    let row: MealRow
    let note: String
    let arithmetic: String?

    /// The panel's row, at a phone's scale: the name with its type chip, one quiet line, the total
    /// and the per-head figure in green, then the arithmetic as a thin line under a divider. The
    /// guest's cash and the gas lines live on تفاصيل الوجبة; this is what lets six meals sit on a
    /// screen instead of three.
    var body: some View {
        WhiteCard {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(row.meal.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.label)
                        Chip(MealEngine.typeLabel(row.meal.t), tint: Theme.gold)
                        if row.meal.sub {
                            Chip("مدعومة", tint: Theme.terra)
                        }
                    }
                    Text(note)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(Theme.number(row.total))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Text("جنيه")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    // a meal with no shares has no per-head figure: a zero here would be a number
                    // that is not one
                    if !row.meal.sub && row.portions > 0.005 {
                        Text("للفرد " + Theme.number(row.totalPerHead))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.green)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            if let arithmetic {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                Text(arithmetic)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// The type chips. `offset` is 1 because «الكل» is the first chip and -1 is the unfiltered state.
private struct TypeChips: View {
    let labels: [String]
    @Binding var selection: Int
    let offset: Int

    var body: some View {
        PillTabs(tabs: labels, selected: chipSelection)
            .accessibilityIdentifier("meal.filter")
    }

    private var chipSelection: Binding<Int> {
        Binding(get: { selection + offset },
                set: { selection = $0 - offset })
    }
}

// MARK: - the form

/// The ingredient as a choice, not a typed word: the store's own two shelves, with what is left of
/// each. The web app's meal form is a select over the same two groups, and typing a name that is not in
/// the store is what put a meal against an item that was never bought.
struct IngredientPicker: View {
    let doc: BattalionData
    @Binding var line: MealDraft.Line

    var body: some View {
        Menu {
            Button("اختار الصنف") { line.n = "" }
            let food = ItemNames.foodOptions(doc)
            if !food.isEmpty {
                Section("مشتريات (بفلوس)") {
                    ForEach(food, id: \.name) { item in
                        Button(item.label) {
                            line.n = item.name
                            // the shelf that actually holds it: issued goods are already paid for and
                            // spoil if they sit, so they go first when there are any
                            let shelf = MealEngine.shelf(doc, item: item.name)
                            line.s = MealEngine.defaultShelf(issued: shelf.issued,
                                                             store: shelf.store)
                            line.s = "b"
                            // ١٦١ — الصنف بيجيب سعره معاه بدل ما السعر يتساب للتخمين، وما
                            // بيدوسش على سعر كتبه هو بنفسه
                            if line.p.trimmingCharacters(in: .whitespaces).isEmpty {
                                let cost = MealEngine.unitCost(doc, item: item.name)
                                if cost > 0 { line.p = NumberText.plain(cost) }
                            }
                        }
                    }
                }
            }
            let issued = ItemNames.issuedOptions(doc)
            if !issued.isEmpty {
                Section("صرف (من غير فلوس)") {
                    ForEach(issued, id: \.name) { item in
                        Button(item.label) {
                            line.n = item.name
                            line.s = "i"
                        }
                    }
                }
            }
            if food.isEmpty && issued.isEmpty {
                Text("مفيش أصناف في المخزن. سجّل المشتريات الأول.")
            }
        } label: {
            HStack(spacing: 6) {
                Text(line.n.isEmpty ? "اختار الصنف" : line.n)
                    .font(.system(size: 14))
                    .foregroundColor(line.n.isEmpty ? Theme.muted : Theme.label)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
        }
        .accessibilityIdentifier("meal.ingredient")
    }
}


struct MealFormView: View {
    @EnvironmentObject var model: AppModel

    /// What the two shelves hold for this item, printed beside the shelf picker: he chooses with the
    /// figures in front of him instead of guessing where the goods are.
    private func shelfNote(_ name: String) -> String {
        let shelf = MealEngine.shelf(model.doc, item: name)
        let issued = shelf.issued
        let store = shelf.store
        var parts: [String] = []
        if issued > 1e-6 { parts.append("في الصرف " + Theme.number(issued)) }
        if store > 1e-6 { parts.append("في المخزون " + Theme.number(store)) }
        if parts.isEmpty { return "مش في المخزون ولا في الصرف — سجّل مشتريات أو صرف الأول." }
        return parts.joined(separator: " · ")
    }
    @Environment(\.dismiss) private var dismiss

    /// when the form is opened from a saved dish, the dish it fills itself from
    private let template: MealTemplate?
    /// when the form is opened on a meal that exists, the meal it edits
    private let editing: Meal?

    /// written out because the draft is private: the generated memberwise initializer would be
    /// private too, and MealsView could not open the form with a dish.
    /// - Parameter type: the meal the form opens on, when the screen that opened it names one
    ///   («سجّل فطار»). Empty keeps the form's own default.
    init(template: MealTemplate? = nil, editing: Meal? = nil, type: String = "") {
        self.template = template
        self.editing = editing
        self.startType = type
    }

    /// the type the screen that opened the form named, if any (١٥٦)
    private let startType: String

    @State private var draft = MealDraft()
    @State private var saving = false
    @State private var filled = false

    private struct Choice: Identifiable { let id: String; let label: String }
    private let types = [Choice(id: "b", label: "فطار"),
                         Choice(id: "l", label: "غداء"),
                         Choice(id: "d", label: "عشاء")]
    private let guestModes = [Choice(id: "f", label: "ضيوف مش تابعين لحد"),
                              Choice(id: "c", label: "الضيف بيدفع كاش"),
                              Choice(id: "o", label: "على ضابط (المضيف)")]

    /// A form opened to edit fills from that meal; one opened from a saved dish fills from the
    /// dish; a new one stays empty.
    private func fill() {
        guard !filled else { return }
        if let editing {
            filled = true
            draft = MealDraft(meal: editing)
            return
        }
        fillFromTemplate()
        // a saved dish names its own type; otherwise the screen that opened the form does
        if draft.type.isEmpty, !startType.isEmpty { draft.type = startType }
    }

    /// A saved dish fills the form once: its name, its type, who ate it, and its ingredient
    /// lines. The date, the guests and the gas stay empty — a template is the dish, not the day.
    private func fillFromTemplate() {
        guard !filled, let template else { return }
        filled = true
        let fields = TemplateEngine.fields(template)
        draft.name = fields.name
        draft.type = fields.type
        draft.eaters = Set(fields.eaters)
        draft.lines = fields.lines.map { line in
            var row = MealDraft.Line()
            row.n = line.n
            row.q = line.q
            row.p = line.p
            row.s = line.s
            row.pieces = line.pieces
            return row
        }
    }

    /// The share of a supported meal that lands on each officer, in the same figure the
    /// accounts charge them.
    private var subsidyEach: Double {
        draft.subsidyEach(officers: BalanceEngine.accounts(model.doc).count)
    }

    /// Whose money the guests land on, said under the picker — this is the only place he
    /// decides who pays for them.
    private func guestConsequence(_ mode: String) -> String {
        switch mode {
        case "c": return "بيدفعوا كاش: نصيبهم بيدخل الخزنة، ومش بيتحمّل على حد."
        case "o": return "على المضيف: نصيب ضيوفه بيتحسب على الضابط اللي مختاره."
        default: return "مش تابعين لحد: نصيبهم على الميس، بيتحسب مصروف عليه."
        }
    }

    /// One row per officer for «مين أكل»: the leave check and the tick are worked out here, once,
    /// so the row body is a plain layout.
    private var eaterRows: [MealEaterRow] {
        let day = draft.date.isEmpty ? model.today : draft.date
        return model.doc.officers.map { officer in
            MealEaterRow(id: officer.id,
                         name: officer.name,
                         away: RosterEngine.onLeave(model.doc, officerID: officer.id, date: day) != nil,
                         eaten: draft.eaters.contains(officer.id))
        }
    }

    private func toggleEater(_ row: MealEaterRow) {
        if draft.eaters.contains(row.id) {
            draft.eaters.remove(row.id)
        } else {
            draft.eaters.insert(row.id)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: Choice
                if let err = model.error {
                KitSection {
                Text(err).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                .accessibilityIdentifier("meal.error")
                }
                
                }
                // the reason a save was refused goes where the eye already is: «سجّل» sits in the
                // toolbar above this form, and the same line at the bottom of a long form was a button
                // that did nothing as far as the man pressing it could tell
                KitSection("الوجبة") {
                    TextField("اسم الوجبة", text: $draft.name)
                        .accessibilityIdentifier("meal.name")
                    Picker("النوع", selection: $draft.type) {
                        ForEach(types) { Text($0.label).tag($0.id) }
                    }
                    DayField(label: "التاريخ", day: $draft.date, id: "meal.date")
                    Toggle("وجبة مدعومة", isOn: $draft.sub)
                    if draft.sub {
                        Text("مجانية للي أكلها، وتكلفتها بتتقسم بالتساوي على كل الضباط — فاللي ماكلش بيدفع نصيب اللي أكل.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }


                KitSection("المكونات") {
                    ForEach($draft.lines) { $line in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                IngredientPicker(doc: model.doc, line: $line)
                                Picker("", selection: $line.s) {
                                    Text("مخزن").tag("b")
                                    Text("صرف").tag("i")
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                // he picks the shelf himself: the web locks it to the item, but a
                                // line whose goods sit on the other shelf could never be corrected,
                                // and the decision is his to make on the line, not the app's
                            }
                            if !line.n.isEmpty {
                                Text(shelfNote(line.n))
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.muted)
                                    .accessibilityIdentifier("meal.shelf")
                            }
                            HStack {
                                // ١٦١ — الكمية بتقول وحدتها: «الكمية كيلو» مش «الكمية» وتسيب
                                // اللي بيدوس يخمّن الوحدة
                                TextField(quantityLabel(for: line), text: $line.q)
                                    .keyboardType(.decimalPad)
                                // ١٦١-٤ — الصرف من غير فلوس: الخانة ظاهرة ومقفولة ومكتوب ليه
                                TextField(line.s == "i" ? "صرف — بدون سعر" : "سعر الوحدة", text: $line.p)
                                    .keyboardType(.decimalPad)
                                    .disabled(line.s == "i")
                                    .accessibilityIdentifier("meal.linePrice")
                            }
                            // ١٦١ — علامة القطع: الحقل كان موجود في المسودة والكاتب بيقراه، ومفيش
                            // أي عنصر في النموذج بيغيّره
                            Toggle("بالقطعة", isOn: $line.pieces)
                                .font(.system(size: 12))
                                .accessibilityIdentifier("meal.pieces")
                        }
                    }
                    .onDelete { idx in draft.lines.remove(atOffsets: idx) }
                    Button {
                        draft.lines.append(MealDraft.Line())
                    } label: {
                        Label("ضيف صنف", systemImage: "plus.circle")
                    }
                    .accessibilityIdentifier("meal.addLine")
                    // ١٦١ — خانة التكلفة الجاهزة كانت بتختفي أول ما فيه سطر مكوّن، فاللي بيدوس
                    // يفتكرها اتشالت. بقت ظاهرة دايمًا، وبسطر بيقول امتى بتُستخدم.
                    TextField("أو اكتب تكلفة الوجبة جاهزة", text: $draft.flatTotal)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("meal.flatTotal")
                    if !draft.lines.isEmpty {
                        Text("التكلفة الجاهزة بتُستخدم بس لو مفيش أصناف مسجلة.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                }


                KitSection("مين أكل") {
                    ForEach(eaterRows) { row in
                        MealEaterRowView(row: row, onToggle: { toggleEater(row) })
                    }
                    Text("\(draft.eaters.count) من \(model.doc.officers.count) ضابط")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }


                KitSection("الضيوف") {
                    TextField("عدد الضيوف", text: $draft.guestCount)
                        .keyboardType(.numberPad)
                    if draft.guestN > 0 {
                        Picker("الضيوف", selection: $draft.guestMode) {
                            ForEach(guestModes) { Text($0.label).tag($0.id) }
                        }
                        Text(guestConsequence(draft.guestMode))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                        if draft.guestMode == "o" {
                            Picker("المضيف", selection: $draft.host) {
                                Text("اختار الضابط").tag("")
                                ForEach(model.doc.officers, id: \.id) { Text($0.name).tag($0.id) }
                            }
                        }
                        TextField("اسم الضيف (اختياري)", text: $draft.guestWho)
                    }
                }


                KitSection("الحساب") {
                    HStack {
                        Text("إجمالي التكلفة")
                        Spacer()
                        Text(Theme.number(draft.total))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    HStack {
                        // a supported meal is not free: its cost comes off the Mays and is
                        // shared equally over every officer on the books, which is what the
                        // accounts charge — so say that instead of «مش على الضباط»
                        Text(draft.sub
                             ? "مدعومة — التكلفة على الميس وبتتوزع على كل الضباط"
                             : "نصيب كل واحد من الـ \(Theme.number(draft.portions))")
                        Spacer()
                        Text(Theme.number(draft.sub ? subsidyEach : draft.perHead))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }


                // ١٦١ — الخانة كانت بتختفي لو مفيش أنبوبة، واللي بيدوس ما كانش عارف هو نسيها
                // ولا الشاشة مخبياها. بقت ظاهرة ومقفولة، والسبب مكتوب تحتها.
                KitSection("غاز") {
                    let cylinder = GasSource.active(model.doc)
                    HStack {
                        Text("غاز من الأنبوبة")
                        Spacer()
                        TextField("0", text: $draft.gasAmount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 100)
                            .environment(\.layoutDirection, .leftToRight)
                            .disabled(cylinder == nil)
                            .accessibilityIdentifier("meal.gas")
                    }
                    if let cylinder {
                        Text("الباقي في الأنبوبة \(Theme.number(cylinder.remainingCents / 100)) جنيه. اللي تكتبه هنا بيتقسم على اللي أكلوا، وبيتخصم من الأنبوبة.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                        if draft.gasCents > 0 && !draft.eaters.isEmpty {
                            Text("نصيب الواحد غاز \(Theme.number(draft.gasCents / 100 / Double(draft.eaters.count))) جنيه")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                    } else {
                        Text("مفيش أنبوبة غاز مفتوحة دلوقتي، فمفيش غاز يتحسب على الوجبة دي. سجّل الأنبوبة من المشتريات لو الوجبة استخدمت غاز.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .accessibilityIdentifier("meal.gasNoCylinder")
                    }
                }


            }
            .keyboardDone()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(editing == nil ? "وجبة جديدة" : "تعديل وجبة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "بيحفظ..." : (editing == nil ? "سجّل" : "احفظ")) {
                        Task { await save() }
                    }
                    .disabled(saving)
                    .accessibilityIdentifier("meal.save")
                }
            }
            .onAppear {
                fill()
                // اليوم من الساعة وقت فتح المسودة، مش القيمة اللي اتقرت وقت فتح الشاشة:
                // مسودة فتحت قبل نص الليل كانت بتكتب يوم أمس
                if draft.date.isEmpty { draft.date = BooksTime.today() }
                if draft.name.isEmpty { draft.name = "وجبة" }
            }
        }
            // the save error belongs to the attempt, not to the screen behind the sheet: it goes
            // when the sheet goes, and a fresh sheet never opens on the last one's failure
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
    }

    /// ١٦١ — عنوان خانة الكمية بوحدة الصنف، عشان ما يبقاش «الكمية» وتسيب الوحدة للتخمين.
    private func quantityLabel(for line: MealDraft.Line) -> String {
        let unit = MealEngine.unit(model.doc, item: line.n)
        return unit.isEmpty ? "الكمية" : "الكمية (\(unit))"
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let ok: Bool
        if let editing {
            ok = await model.updateMeal(editing, draft: draft)
        } else {
            ok = await model.saveMeal(draft)
        }
        if ok { dismiss() }
    }
}

/// A row of «مين أكل»: the officer, whether he is on leave that day, and whether the meal has him.
struct MealEaterRow: Identifiable {
    let id: String
    let name: String
    let away: Bool
    let eaten: Bool
}

struct MealEaterRowView: View {
    let row: MealEaterRow
    let onToggle: () -> Void

    private var tick: String { row.eaten ? "checkmark.circle.fill" : "circle" }
    private var tint: Color { row.eaten ? Theme.green : Theme.muted }

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Text(row.name).foregroundColor(Theme.label)
                if row.away {
                    Text("(إجازة)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.terra)
                }
                Spacer()
                Image(systemName: tick).foregroundColor(tint)
            }
        }
    }
}
