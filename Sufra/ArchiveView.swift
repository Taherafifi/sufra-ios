import SwiftUI

/// الأرشيف: the months that were closed, each with its figures, and its approval. Approving
/// is a money action, so removing the approval asks for a second press, the same way the
/// web app does.
struct ArchiveView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming: String?
    /// the closed month whose meals are open on top of the archive
    /// the month whose meals the archive is opening. A reference so the destination closure reads
    /// the month that was tapped, not the one the body saw before it (١٦٧).
    @StateObject private var opened = RouteSlot<Month>()

    struct Month: Identifiable {
        let id: String
        let label: String
        /// the period the month closed: what its archived meals are stamped with
        let per: Double
        let meals: Double
        let total: Double
        let average: Double
        let miscPerMeal: Double
        let approved: Bool
        let approvedBy: String
        /// what the audit said about the month at the moment it was closed
        let audit: [(title: String, why: String, severity: String)]
        /// مدة الفترة من صف الشهر نفسه (`perStart` و`daysElapsed`). nil للصف القديم اللي اتقفل
        /// قبل ما الحقلين يتكتبوا — يعني «مش مسجّلة»، مش صفر (حكم seq306).
        let length: MonthCloseEngine.PeriodLength?
    }

    private var months: [Month] {
        model.rows("months").reversed().enumerated().map { index, row in
            Month(id: (row["id"] as? String) ?? "m\(index)",
                  label: (row["label"] as? String) ?? "",
                  per: (row["per"] as? Double) ?? 0,
                  meals: (row["meals"] as? Double) ?? 0,
                  total: (row["total"] as? Double) ?? 0,
                  average: (row["average"] as? Double) ?? 0,
                  miscPerMeal: (row["miscPerMeal"] as? Double) ?? 0,
                  approved: (row["approved"] as? Bool) ?? false,
                  approvedBy: (row["approvedBy"] as? String) ?? "",
                  length: MonthCloseEngine.monthLength(row),
                  audit: ((row["audit"] as? [[String: Any]]) ?? []).map { f in
                      (title: (f["title"] as? String) ?? "",
                       why: (f["why"] as? String) ?? "",
                       severity: Severity.normalized((f["severity"] as? String) ?? ""))
                  })
        }
    }

    private var current: (meals: Int, total: Double, average: Double, miscPerMeal: Double) {
        let summary = MealEngine.summary(model.doc)
        let meals = summary.count
        let misc = BalanceEngine.miscUsed(model.doc)
        return (meals, summary.cost, summary.average, meals > 0 ? misc / Double(meals) : 0)
    }

    /// The four figures of the open period, finished before the card is built.
    private var heroCells: [HeroGrid.Cell] {
        let now = current
        let meals = HeroGrid.Cell(caption: "عدد الوجبات", value: "\(now.meals)")
        let total = HeroGrid.Cell(caption: "إجمالي الجنيهات", value: Theme.number(now.total))
        let average = HeroGrid.Cell(caption: "متوسط الفرد", value: Theme.number(now.average))
        let misc = HeroGrid.Cell(caption: "نثريات للوجبة", value: Theme.number(now.miscPerMeal))
        return [meals, total, average, misc]
    }

    var body: some View {
        ScreenList("archive.root") {
            heroCard
            monthsCard
            errorCard
        }
        .navigationTitle("الأرشيف")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: openedAsk) {
            if let month = opened.route {
                ArchivedMealsView(per: month.per, label: month.label)
            }
        }
    }

    private var heroCard: some View {
        ArchiveHeroCard(cells: heroCells)
            .kitRow()
    }

    @ViewBuilder
    private var monthsCard: some View {
        ClosedMonthsCard(months: months,
                         confirming: confirming,
                         onOpen: { opened.put($0) },
                         onToggle: { month in Task { await toggle(month) } })
            .kitRow()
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

    private var openedAsk: Binding<Bool> {
        Binding(get: { opened.isSet },
                set: { if !$0 { opened.clear() } })
    }

    private func toggle(_ month: Month) async {
        if month.approved && confirming != month.id {
            confirming = month.id
            return
        }
        confirming = nil
        let name = model.member?.displayName ?? ""
        let approved = !month.approved
        // the month list is read whole before it is written: an entry nobody can read would be
        // dropped by the write, and an approval is not a thing to lose quietly (item 77ب)
        guard var rows = model.writableRows("months") else { model.refuseRowsWrite(); return }
        guard let index = rows.firstIndex(where: { ($0["id"] as? String) == month.id }) else { return }
        rows[index]["approved"] = approved
        rows[index]["approvedBy"] = approved ? name : ""
        _ = await model.writeDoc(approved ? "اعتماد شهر \(month.label)" : "فك اعتماد شهر \(month.label)") { doc in
            doc["months"] = rows
        }
    }
}

// MARK: - the pieces

/// The maroon card: the open period's four figures, handed over finished.
private struct ArchiveHeroCard: View {
    let cells: [HeroGrid.Cell]

    var body: some View {
        HeroCard("الفترة الحالية") {
            HeroGrid(cells: cells)
        }
    }
}

/// The closed months: the head, then one card holding a row per month.
private struct ClosedMonthsCard: View {
    let months: [ArchiveView.Month]
    let confirming: String?
    let onOpen: (ArchiveView.Month) -> Void
    let onToggle: (ArchiveView.Month) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHead(title: "الشهور المقفولة", trailing: countText)
            WhiteCard { rows }
        }
    }

    private var countText: String? {
        guard !months.isEmpty else { return nil }
        return "\(months.count)"
    }

    @ViewBuilder
    private var rows: some View {
        if months.isEmpty {
            EmptyState(line: "لسه ما اتقفلش أي شهر. بعد أول قفل بيظهر هنا بكل تفاصيله.")
        } else {
            monthRows
        }
    }

    private var monthRows: some View {
        let last = months.count - 1
        return ForEach(Array(months.enumerated()), id: \.element.id) { index, month in
            ArchiveMonthRow(month: month,
                            confirming: confirming == month.id,
                            last: index == last,
                            onOpen: onOpen,
                            onToggle: onToggle)
        }
    }
}

/// One closed month as the archive shows it: its figures, what the audit said at the close, and its
/// approval. Every decision is worked out in a computed property so the body is a plain layout.
struct ArchiveMonthRow: View {
    let month: ArchiveView.Month
    let confirming: Bool
    let last: Bool
    let onOpen: (ArchiveView.Month) -> Void
    let onToggle: (ArchiveView.Month) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            figures
            periodLine
            auditBlock
            approvedByLine
            toggleButton
            if !last { divider }
        }
        .contentShape(Rectangle())
        .onTapGesture { onOpen(month) }
    }

    private var figures: some View {
        KitRow(name: month.label,
               note: noteText,
               figure: Theme.number(month.total),
               unit: "جنيه",
               chip: approvedText,
               chipTint: approvedTint,
               divider: false)
    }

    /// مدة الفترة اللي الشهر ده قفلها: العدّ الشامل مشتق من الفرق المخزّن في الصف.
    private var periodLine: some View {
        Text(month.length.map { MonthCloseEngine.lengthText($0) }
             ?? "مدة الفترة مش مسجّلة — الشهر ده اتقفل قبل ما التطبيق يكتبها.")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var auditBlock: some View {
        if month.audit.isEmpty {
            noAuditLine
        } else {
            auditLines
        }
    }

    private var noAuditLine: some View {
        Text("وقت القفل ما كانش فيه ملاحظات.")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
    }

    private var auditLines: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionHead(title: auditLine, tint: auditTint)
            auditNotes
        }
    }

    private var auditNotes: some View {
        ForEach(Array(month.audit.enumerated()), id: \.offset) { _, note in
            ArchiveAuditNote(title: note.title, why: note.why, severity: note.severity)
        }
    }

    @ViewBuilder
    private var approvedByLine: some View {
        if showsApprover {
            Text("معتمدة من " + month.approvedBy)
                .font(.system(size: 10))
                .foregroundColor(Theme.muted)
        }
    }

    @ViewBuilder
    private var toggleButton: some View {
        if month.approved {
            DangerButton(title: toggleTitle, action: toggleAction)
        } else {
            SecondaryButton(title: toggleTitle, action: toggleAction)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }

    private func toggleAction() {
        onToggle(month)
    }

    private var noteText: String {
        Theme.number(month.meals) + " وجبة · متوسط " + Theme.number(month.average)
    }

    private var approvedText: String {
        month.approved ? "معتمدة" : "غير معتمدة"
    }

    private var approvedTint: Color {
        month.approved ? Theme.green : Theme.muted
    }

    private var showsApprover: Bool {
        month.approved && !month.approvedBy.isEmpty
    }

    private var hasBad: Bool {
        month.audit.contains { $0.severity == "bad" }
    }

    private var auditLine: String {
        if month.audit.count == 1 { return "وقت القفل كان فيه ملاحظة واحدة" }
        return "وقت القفل كان فيه \(month.audit.count) ملاحظات"
    }

    private var auditTint: Color {
        hasBad ? Theme.red : Theme.muted
    }

    private var toggleTitle: String {
        if !month.approved { return "اعتماد" }
        return confirming ? "اضغط تاني لفك الاعتماد" : "فك الاعتماد"
    }
}

/// One line the audit left on a closed month.
struct ArchiveAuditNote: View {
    let title: String
    let why: String
    let severity: String

    private var tint: Color {
        severity == "bad" ? Theme.red : Theme.label
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            titleLine
            whyLine
        }
    }

    private var titleLine: some View {
        Text("• " + title)
            .font(.system(size: 11))
            .foregroundColor(tint)
    }

    @ViewBuilder
    private var whyLine: some View {
        if !why.isEmpty {
            Text(why)
                .font(.system(size: 10))
                .foregroundColor(Theme.muted)
        }
    }
}
