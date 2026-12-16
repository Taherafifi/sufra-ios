import SwiftUI

/// الأرشيف: the months that were closed, each with its figures, and its approval. Approving
/// is a money action, so removing the approval asks for a second press, the same way the
/// web app does.
struct ArchiveView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirming: String?

    private struct Month: Identifiable {
        let id: String
        let label: String
        let meals: Double
        let total: Double
        let average: Double
        let miscPerMeal: Double
        let approved: Bool
        let approvedBy: String
    }

    private var months: [Month] {
        model.rows("months").reversed().enumerated().map { index, row in
            Month(id: (row["id"] as? String) ?? "m\(index)",
                  label: (row["label"] as? String) ?? "",
                  meals: (row["meals"] as? Double) ?? 0,
                  total: (row["total"] as? Double) ?? 0,
                  average: (row["average"] as? Double) ?? 0,
                  miscPerMeal: (row["miscPerMeal"] as? Double) ?? 0,
                  approved: (row["approved"] as? Bool) ?? false,
                  approvedBy: (row["approvedBy"] as? String) ?? "")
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
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(month.label).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(month.approved ? "معتمدة" : "غير معتمدة")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(month.approved ? Theme.green : Theme.muted)
                            }
                            HStack(spacing: 12) {
                                Text("\(Theme.number(month.meals)) وجبة")
                                Text("\(Theme.number(month.total)) جنيه")
                                Text("متوسط \(Theme.number(month.average))")
                            }
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                            if month.approved && !month.approvedBy.isEmpty {
                                Text("معتمدة من \(month.approvedBy)")
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                            }
                            Button(month.approved
                                   ? (confirming == month.id ? "اضغط تاني لفك الاعتماد" : "فك الاعتماد")
                                   : "اعتماد") {
                                Task { await toggle(month) }
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(month.approved ? Theme.red : Theme.terra)
                        }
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
