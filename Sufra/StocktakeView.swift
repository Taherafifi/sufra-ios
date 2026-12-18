import SwiftUI

/// جرد موجّه: the real engine behind المخزون. One item at a time, a big number pad, and the
/// counted figure committed as an adjustment so the balance becomes what is on the shelf.
struct StocktakeView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted: [String: String] = [:]
    @State private var search = ""
    /// the line waiting for a yes: a count that moves stock and money is not written on one tap
    @State private var confirming: StockLine?
    @State private var confirmText = ""

    private var lines: [StockLine] {
        let all = StockEngine.compute(model.doc).lines
        guard !search.isEmpty else { return all }
        return all.filter { $0.name.contains(search) }
    }

    var body: some View {
        ScreenList("stocktake.root") {
            KitSection {
                FieldRow(label: "بحث", text: $search, placeholder: "اسم الصنف")
                    .listRowBackground(Theme.card)
                MoneyLine(label: "قيمة المخزون", value: StockEngine.compute(model.doc).totalValue, bold: true)
                    .listRowBackground(Theme.card)
            }


            KitSection("الأصناف (\(lines.count))") {
                if lines.isEmpty {
                    Text("مفيش أصناف. سجّل مشتريات الأول.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(lines) { line in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(line.name).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(line.isNegative ? Theme.red : Theme.label)
                                Spacer()
                                Text("\(Theme.number(line.qty)) \(line.unit)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(line.isNegative ? Theme.red : Theme.terra)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            HStack(spacing: 8) {
                                Text("جرد فعلي").font(.system(size: 11)).foregroundColor(Theme.muted)
                                TextField(Theme.number(line.qty),
                                          text: Binding(get: { counted[line.name] ?? "" },
                                                        set: { counted[line.name] = $0 }))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 90)
                                    .environment(\.layoutDirection, .leftToRight)
                                Button("جرد") { ask(line) }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.onAction)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Theme.action).clipShape(Capsule())
                                Spacer()
                                Text("القيمة \(Theme.number(line.value))")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }


            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }

            }

            KitSection {
                Text("الجرد بيثبت الفعلي كرصيد: الفرق بيتسجل تسوية على الصنف. أي عجز في الجرد بيتسجّل بتمنه.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .alert("تأكيد الجرد", isPresented: Binding(
            get: { confirming != nil },
            set: { if !$0 { confirming = nil } }
        )) {
            if let line = confirming {
                Button("سجّل") { Task { await commit(line, text: confirmText) } }
            }
            Button("إلغاء", role: .cancel) { confirming = nil }
        } message: {
            Text(confirmMessage)
        }
        .navigationTitle("جرد موجّه")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The count moves stock and money, so it asks first and says what it is about to write: the
    /// difference, and what it costs. One tap used to write both.
    private func ask(_ line: StockLine) {
        guard let text = counted[line.name], !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        confirming = line
        confirmText = text
    }

    private var confirmMessage: String {
        guard let line = confirming else { return "" }
        let value = parseNumber(confirmText)
        return StocktakeEngine.outcome(name: line.name, current: line.qty, unitCost: line.unitCost,
                                       counted: value, period: model.doc.per)?.message
            ?? "الفعلي زي الدفتري، مفيش فرق يتسجل."
    }

    private func commit(_ line: StockLine, text: String) async {
        confirming = nil
        let value = parseNumber(text)
        guard let outcome = StocktakeEngine.outcome(name: line.name, current: line.qty,
                                                    unitCost: line.unitCost, counted: value,
                                                    period: model.doc.per) else {
            counted[line.name] = nil
            return
        }
        let key = line.name
        _ = await model.writeDoc(outcome.message) { doc in
            // a shortage is the waste row itself: writing an adjustment as well moved the stock twice
            if let waste = outcome.waste {
                var rows = doc["waste"] as? [[String: Any]] ?? []
                rows.append(waste)
                doc["waste"] = rows
            }
            if outcome.adj != 0 {
                var adj = doc["adj"] as? [String: Double] ?? [:]
                adj[key] = ((adj[key] ?? 0) + outcome.adj)
                doc["adj"] = adj
            }
        }
        counted[line.name] = nil
    }
}
