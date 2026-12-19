import SwiftUI

/// جرد موجّه: the real engine behind المخزون. One item at a time, a big number pad, and the
/// counted figure committed as an adjustment so the balance becomes what is on the shelf.
struct StocktakeView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted: [String: String] = [:]
    @State private var search = ""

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
                                // ٢١٨ — الخانة كانت بتعرض الرصيد كـplaceholder، فخانة العدّ بتبان
                                // مليانة بالرصيد ومحدش عارف يكتب فيها إيه. الرصيد فوقها في سطره،
                                // والخانة بتقول «العدّ».
                                TextField("العدّ",
                                          text: Binding(get: { counted[line.name] ?? "" },
                                                        set: { counted[line.name] = $0 }))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 90)
                                    .environment(\.layoutDirection, .leftToRight)
                                    .accessibilityIdentifier("stocktake.count")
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
        .navigationTitle("جرد موجّه")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func commit(_ line: StockLine) async {
        // the count of this item, read once (item 44). An empty box is not a count of zero: the
        // press does nothing and says why. A written zero IS a count here — the shelf can be empty.
        let taken = NumberField.read(counted[line.name]).take("عدّ \(line.name)", .figure)
        guard let value = taken.figure else { model.error = taken.sentence; return }
        let delta = value - line.qty
        guard abs(delta) > 0.0001 else { counted[line.name] = nil; return }
        let key = line.name
        // the count moves money as well as quantity: the shelf is worth less by what is missing,
        // and that loss is named on the men who carry it — the same way هالك is. Without it the
        // close showed a gap nobody had written down.
        let loss = ((delta * line.unitCost) * 100).rounded() / 100
        var adj = (model.rawDoc["adj"] as? [String: Double]) ?? [:]
        adj[key] = ((adj[key] ?? 0) + delta)
        guard var waste = model.writableRows("waste") else { model.refuseRowsWrite(); return }
        waste.append(["item": line.name, "qty": delta, "src": "i", "v": -loss,
                      "mode": "d", "p": model.rawDoc["per"] ?? 0])
        _ = await model.writeDoc("جرد \(line.name): الفعلي \(Theme.number(value)) بدل \(Theme.number(line.qty)) — \(Theme.number(abs(loss))) جنيه") { doc in
            doc["adj"] = adj
            doc["waste"] = waste
        }
        counted[line.name] = nil
    }
}
