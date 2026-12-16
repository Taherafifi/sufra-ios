import SwiftUI

/// اقتراح: what the store can feed, for how many men and for how many days, and what it
/// cannot. Reading only; «حط الخطة» is the one button that writes, and it says so first.
struct SuggestView: View {
    @EnvironmentObject var model: AppModel

    @State private var people = ""
    @State private var days = ""
    @State private var from = ""
    @State private var excluded = ""

    private struct Suggestion: Identifiable {
        let id: String
        let day: String
        let type: String
        let dish: String
        let enough: Double
        let missing: String
    }

    private var suggestions: [Suggestion] {
        let head = max(1, parseNumber(people))
        let span = max(1, Int(parseNumber(days)))
        let skip = Set(excluded.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        let lines = StockEngine.compute(model.doc).lines
            .filter { !skip.contains($0.name) && $0.qty > 0.01 }
            .sorted { $0.qty > $1.qty }
        guard !lines.isEmpty else { return [] }

        var out: [Suggestion] = []
        var pool = lines
        for day in 0..<span {
            for type in ["b", "l", "d"] {
                guard !pool.isEmpty else { break }
                let pick = pool.removeFirst()
                // one head eats roughly a quarter of a kilo of the main item per meal
                let need = head * 0.25
                let enough = need > 0 ? pick.qty / need : 0
                out.append(Suggestion(id: "\(day)-\(type)", day: date(day), type: type,
                                      dish: pick.name, enough: enough,
                                      missing: enough < 1 ? "ناقص \(Theme.number((need - pick.qty) * 100 / 100)) \(pick.unit)" : ""))
                if pool.isEmpty { pool = lines }
            }
        }
        return out
    }

    private func date(_ offset: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let base = formatter.date(from: from.isEmpty ? model.today : from) ?? Date()
        let calendar = Calendar.current
        return formatter.string(from: calendar.date(byAdding: .day, value: offset, to: base) ?? base)
    }

    private func typeLabel(_ t: String) -> String {
        t == "b" ? "فطار" : t == "l" ? "غداء" : "عشاء"
    }

    var body: some View {
        ScreenList("suggest.root") {
            Section {
                FieldRow(label: "عدد الأفراد", text: $people, keyboard: .numberPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "عدد الأيام", text: $days, keyboard: .numberPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "من تاريخ", text: $from, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                FieldRow(label: "أصناف مش داخلة", text: $excluded, placeholder: "مفصولة بفاصلة")
                    .listRowBackground(Theme.card)
            } header: {
                Text("الاقتراح")
            }

            Section {
                if suggestions.isEmpty {
                    Text("المخزون فاضي. سجّل مشتريات أو صرف الأول.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(suggestions) { suggestion in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(suggestion.day) · \(typeLabel(suggestion.type))")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(suggestion.dish)
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            }
                            Spacer()
                            Text(suggestion.enough >= 1 ? "يكفي" : "ناقص")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(suggestion.enough >= 1 ? Theme.green : Theme.red)
                        }
                        .listRowBackground(Theme.card)
                    }
                    PrimaryButton(title: "حط الخطة في الجدول", enabled: !people.isEmpty && !days.isEmpty) {
                        Task { await putPlan() }
                    }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }
            } header: {
                Text("الخطة المقترحة")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("الاقتراح قراءة بس. «حط الخطة» هو اللي بيكتب، وبيحط اسم الأكلة في الجدول من غير ما يسجّل وجبة ولا يصرف حاجة من المخزون.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("اقتراح")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func putPlan() async {
        let list = suggestions
        guard !list.isEmpty else { return }
        _ = await model.writeDoc("حط خطة \(list.count) وجبة في الجدول") { doc in
            var plan = doc["plan"] as? [String: String] ?? [:]
            for suggestion in list {
                plan[suggestion.day + "|" + suggestion.type] = suggestion.dish
            }
            doc["plan"] = plan
        }
    }
}
