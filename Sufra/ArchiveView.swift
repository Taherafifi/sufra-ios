import SwiftUI

/// الأرشيف: the months that were closed, each with its figures, and its approval. Approving
/// is a money action, so removing the approval asks for a second press, the same way the
/// web app does.
struct ArchiveView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming: String?
    /// the closed month whose meals are open on top of the archive
    @State private var opened: Month?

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
                  audit: ((row["audit"] as? [[String: Any]]) ?? []).map { f in
                      (title: (f["title"] as? String) ?? "",
                       why: (f["why"] as? String) ?? "",
                       severity: (f["severity"] as? String) ?? "warn")
                  })
        }
    }

    private var current: (meals: Int, total: Double, average: Double, miscPerMeal: Double) {
        let summary = MealEngine.summary(model.doc)
        let meals = summary.count
        let misc = BalanceEngine.miscUsed(model.doc)
        return (meals, summary.cost, summary.average, meals > 0 ? misc / Double(meals) : 0)
    }

    var body: some View {
        ScreenList("archive.root") {
            Section {
                CardBox("الفترة الحالية") {
                    TextLine(label: "عدد الوجبات", value: "\(current.meals)")
                    MoneyLine(label: "إجمالي الجنيهات", value: current.total)
                    MoneyLine(label: "متوسط الفرد", value: current.average)
                    MoneyLine(label: "نثريات للوجبة", value: current.miscPerMeal)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if months.isEmpty {
                    Text("لسه ما اتقفلش أي شهر. بعد أول قفل بيظهر هنا بكل تفاصيله.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(months) { month in
                        ArchiveMonthRow(month: month,
                                        confirming: confirming == month.id,
                                        onToggle: { Task { await toggle(month) } })
                        // the month opens: a closed month keeps its meals, and the archive was the
                        // only place they were counted without a door to them. «اعتماد» keeps its
                        // own press, so the row's tap opens and the button still approves.
                        .contentShape(Rectangle())
                        .onTapGesture { opened = month }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الشهور المقفولة")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("الأرشيف")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: Binding(get: { opened != nil },
                                                    set: { if !$0 { opened = nil } })) {
            if let month = opened {
                ArchivedMealsView(per: month.per, label: month.label)
            }
        }
    }

    private func toggle(_ month: Month) async {
        if month.approved && confirming != month.id {
            confirming = month.id
            return
        }
        confirming = nil
        let name = model.member?.displayName ?? ""
        let approved = !month.approved
        _ = await model.writeDoc(approved ? "اعتماد شهر \(month.label)" : "فك اعتماد شهر \(month.label)") { doc in
            var rows = doc["months"] as? [[String: Any]] ?? []
            if let index = rows.firstIndex(where: { ($0["id"] as? String) == month.id }) {
                rows[index]["approved"] = approved
                rows[index]["approvedBy"] = approved ? name : ""
                doc["months"] = rows
            }
        }
    }
}

/// One closed month as the archive shows it: its figures, what the audit said at the close, and its
/// approval. Every decision is worked out in a computed property so the body is a plain layout.
struct ArchiveMonthRow: View {
    let month: ArchiveView.Month
    let confirming: Bool
    let onToggle: () -> Void

    private var approvedText: String { month.approved ? "معتمدة" : "غير معتمدة" }
    private var approvedTint: Color { month.approved ? Theme.green : Theme.muted }
    private var hasBad: Bool { month.audit.contains { $0.severity == "bad" } }
    private var auditLine: String {
        if month.audit.count == 1 { return "وقت القفل كان فيه ملاحظة واحدة" }
        return "وقت القفل كان فيه \(month.audit.count) ملاحظات"
    }
    private var auditTint: Color { hasBad ? Theme.red : Theme.muted }
    private var toggleTitle: String {
        if !month.approved { return "اعتماد" }
        return confirming ? "اضغط تاني لفك الاعتماد" : "فك الاعتماد"
    }
    private var toggleTint: Color { month.approved ? Theme.red : Theme.terra }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(month.label).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer()
                Text(approvedText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(approvedTint)
            }
            HStack(spacing: 12) {
                Text("\(Theme.number(month.meals)) وجبة")
                Text("\(Theme.number(month.total)) جنيه")
                Text("متوسط \(Theme.number(month.average))")
            }
            .font(.system(size: 11)).foregroundColor(Theme.muted)
            .environment(\.layoutDirection, .leftToRight)
            if month.audit.isEmpty {
                Text("وقت القفل ما كانش فيه ملاحظات.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
            } else {
                Text(auditLine)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(auditTint)
                ForEach(Array(month.audit.enumerated()), id: \.offset) { _, note in
                    ArchiveAuditNote(title: note.title, why: note.why, severity: note.severity)
                }
            }
            if month.approved && !month.approvedBy.isEmpty {
                Text("معتمدة من \(month.approvedBy)")
                    .font(.system(size: 10)).foregroundColor(Theme.muted)
            }
            Button(toggleTitle, action: onToggle)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(toggleTint)
        }
    }
}

/// One line the audit left on a closed month.
struct ArchiveAuditNote: View {
    let title: String
    let why: String
    let severity: String

    private var tint: Color { severity == "bad" ? Theme.red : Theme.label }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("• " + title)
                .font(.system(size: 11))
                .foregroundColor(tint)
            if !why.isEmpty {
                Text(why)
                    .font(.system(size: 10)).foregroundColor(Theme.muted)
            }
        }
    }
}
