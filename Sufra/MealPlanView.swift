import SwiftUI

/// الجدول: the month's meals by day and type, the plan written ahead of time, and a
/// «سجّل» in every empty slot. On a phone the month is a week at a time rather than a grid.
struct MealPlanView: View {
    @EnvironmentObject var model: AppModel

    @State private var planDraft: [String: String] = [:]
    @State private var weekOffset = 0

    private let types = [("b", "فطار"), ("l", "غداء"), ("d", "عشاء")]

    private var days: [String] {
        // seven days from the start of the period, moved by the week arrows
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let base = formatter.date(from: model.doc.perStart.isEmpty ? model.today : model.doc.perStart) ?? Date()
        let start = calendar.date(byAdding: .day, value: weekOffset * 7, to: base) ?? base
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            .map { formatter.string(from: $0) }
    }

    private var plan: [String: String] { model.rawDoc["plan"] as? [String: String] ?? [:] }

    private func meal(_ day: String, _ type: String) -> Meal? {
        model.doc.meals.first { $0.date == day && $0.t == type }
    }

    private func planKey(_ day: String, _ type: String) -> String { day + "|" + type }

    var body: some View {
        ScreenList("mealplan.root") {
            Section {
                HStack {
                    Button("الأسبوع اللي فات") { weekOffset -= 1 }
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                    Spacer()
                    Text(days.first ?? "").font(.system(size: 12)).foregroundColor(Theme.muted)
                        .environment(\.layoutDirection, .leftToRight)
                    Spacer()
                    Button("الأسبوع الجاي") { weekOffset += 1 }
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
            }

            ForEach(days, id: \.self) { day in
                Section {
                    ForEach(types, id: \.0) { type in
                        let existing = meal(day, type.0)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(type.1).font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Spacer()
                                if let existing {
                                    Text(existing.name)
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                                    Text("· للفرد \(Theme.number(FinanceEngine.perHead(existing)))")
                                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                            }
                            if existing == nil {
                                TextField("المخطط (اختياري)",
                                          text: Binding(get: { planDraft[planKey(day, type.0)] ?? plan[planKey(day, type.0)] ?? "" },
                                                        set: { planDraft[planKey(day, type.0)] = $0 }))
                                    .font(.system(size: 12))
                                    .textFieldStyle(.roundedBorder)
                                HStack(spacing: 10) {
                                    Button("سجّل") { Task { await savePlan(day, type.0) } }
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                    Text("يفتح الوجبات بنفس اليوم والنوع")
                                        .font(.system(size: 10)).foregroundColor(Theme.muted)
                                }
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                } header: {
                    Text(day)
                        .font(.system(size: 11, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("الجدول")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func savePlan(_ day: String, _ type: String) async {
        let key = planKey(day, type)
        let text = (planDraft[key] ?? "").trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        _ = await model.writeDoc("خطة \(day) \(type == "b" ? "فطار" : type == "l" ? "غداء" : "عشاء"): \(text)") { doc in
            var plan = doc["plan"] as? [String: String] ?? [:]
            plan[key] = text
            doc["plan"] = plan
        }
        planDraft[key] = nil
    }
}
