import SwiftUI

/// جرد موجّه: the real engine behind المخزون. One item at a time, a big number pad, and the
/// counted figure committed as an adjustment so the balance becomes what is on the shelf.
struct StocktakeView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted: [String: String] = [:]
    /// آخر نتيجة اتسجلت لكل صنف: الجرد المطابق كان بيسكت، فضمناه يبان مكتوب (١١٠)
    @State private var recorded: [String: String] = [:]
    @State private var search = ""

    private var lines: [StockLine] {
        let all = StockEngine.compute(model.doc).lines
        guard !search.isEmpty else { return all }
        return all.filter { $0.name.contains(search) }
    }

    var body: some View {
        ScreenList("stocktake.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: StocktakeView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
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
                                Button("جرد") { Task { await commit(line) } }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.onAction)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Theme.action).clipShape(Capsule())
                                Spacer()
                                Text("القيمة \(Theme.number(line.value))")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            if let note = recorded[line.name] {
                                Text(note)
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.terra)
                                    .accessibilityIdentifier("stocktake.recorded.\(line.name)")
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }



            KitSection {
                Text("الجرد بيثبت الفعلي كرصيد: الفرق بيتسجل تسوية على الصنف. أي عجز في الجرد بيتسجّل بتمنه.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("جرد موجّه")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func commit(_ line: StockLine) async {
        guard let text = counted[line.name], !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let value = parseNumber(text)
        let outcome = StockCount.outcome(counted: value, book: line.qty, unitCost: line.unitCost)
        let key = line.name
        let move = StockCount.delta(outcome)
        let loss = StockCount.loss(outcome)
        // الصنف بيتسجل في الحالات التلاتة، حتى لو الفعلي طلع زي الدفتري: إنه اتعدّ النهاردة
        // حقيقة، والضابط لازم يشوف إن الضغطة وصلت.
        _ = await model.writeDoc(StockCount.log(outcome, item: line.name,
                                                counted: value, book: line.qty)) { doc in
            var adj = doc["adj"] as? [String: Double] ?? [:]
            adj[key] = ((adj[key] ?? 0) + move)
            doc["adj"] = adj
            // مطابق: مفيش تسوية ومفيش هالك، الرصيد زي ما هو
            guard abs(move) > StockCount.tolerance else { return }
            // الفرق بيتسجل هالك على اللي شايله، زي ما كان
            var waste = doc["waste"] as? [[String: Any]] ?? []
            waste.append(["item": line.name, "qty": move, "src": "i", "v": -loss,
                          "mode": "d", "p": doc["per"] ?? 0])
            doc["waste"] = waste
        }
        counted[line.name] = nil
        recorded[line.name] = StockCount.note(outcome, unit: line.unit)
    }
}
