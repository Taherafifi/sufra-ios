import SwiftUI

/// النثريات: the month's incidentals — what was available, what is left, what was used —
/// and the per-meal figure that comes out of them. «المتبقي» is written at the end of the
/// month; an empty box means the whole item was used.
struct MiscView: View {
    @EnvironmentObject var model: AppModel

    @State private var remaining: [String: String] = [:]
    /// What the last «حفظ» did. Every other write in the app says what it did, so this one does too
    /// rather than leaving a button that reads as dead after it worked.
    @State private var note: (text: String, ok: Bool)?

    private var rows: [BalanceEngine.MiscItem] { BalanceEngine.miscRows(model.doc) }
    private var used: Double { BalanceEngine.miscUsed(model.doc) }
    private var mealCount: Double { Double(MealEngine.summary(model.doc).count) }
    private var perMeal: Double { mealCount > 0 ? used / mealCount : 0 }

    /// The two halves of the incidentals pot, added up once here instead of inside the card.
    private var available: Double { rows.reduce(0.0) { $0 + $1.availableValue } }
    private var left: Double { rows.reduce(0.0) { $0 + $1.remainingValue } }

    var body: some View {
        ScreenList("misc.root") {
            Section {
                CardBox {
                    MoneyLine(label: "المتاح", value: available)
                    MoneyLine(label: "المستهلك", value: used, tint: Theme.red)
                    MoneyLine(label: "المتبقي", value: left, tint: Theme.green)
                    MoneyLine(label: "سعر الوجبة من النثريات", value: perMeal, bold: true)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                NavigationLink {
                    GasView()
                } label: {
                    HStack {
                        Text("غاز الأنبوبة").font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                        Spacer()
                        Text(GasSource.active(model.doc).map { Theme.number($0.remainingCents / 100) + " جنيه" } ?? "مفيش أنبوبة")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
                .listRowBackground(Theme.card)
            } header: {
                Text("غاز")
            }

            Section {
                if rows.isEmpty {
                    Text("لسه مفيش نثريات مسجلة.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(rows) { row in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(row.item).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text("\(Theme.number(row.available)) \(row.unit)")
                                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            HStack(spacing: 8) {
                                Text("المتبقي آخر الشهر")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                TextField("فاضي = اتستهلك كله",
                                          text: Binding(get: { remaining[row.key] ?? Theme.number(row.remaining) },
                                                        set: { remaining[row.key] = $0 }))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 90)
                                    .environment(\.layoutDirection, .leftToRight)
                                Text("مستهلك \(Theme.number(row.usedValue)) جنيه")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                                Spacer()
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                    PrimaryButton(title: "حفظ") { Task { await save() } }
                        .listRowBackground(Theme.card)
                        .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    if let shown = note {
                        MiscNoteLine(text: shown.text, ok: shown.ok)
                    }
                }
            } header: {
                Text("أصناف النثريات")
            }

            Section {
                ForEach(BalanceEngine.accounts(model.doc).rows, id: \.officerID) { row in
                    HStack(spacing: 10) {
                        Text(row.name).font(.system(size: 13)).foregroundColor(Theme.label)
                        Spacer()
                        Text("نثرياته \(Theme.number(row.incidentals))")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                        Text("غازه \(Theme.number(row.gas))")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("توزيعها على الضباط")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("نثرياته = حصته من النثريات المستهلكة بالتساوي على كل الضباط + حصته من الهالك الموزّع، بعدد الوجبات اللي أكلها. غازه رقم لوحده: اللي وجباته سحبته من الأنبوبة، بيتحسب على اللي أكل. وسعر الوجبة اللي فوق رقم تاني بيوصف الشهر، مش حصة أحد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("النثريات")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Only what he typed is written. A row he never touched keeps the figure it already had —
    /// the field shows that figure, so saving the screen must not turn it into zero. The field is
    /// keyed by the row's key, so two items that share a display name stay two rows.
    private func save() async {
        var update: [String: Double] = [:]
        for row in rows {
            guard let text = remaining[row.key] else { continue }
            update[row.key] = text.trimmingCharacters(in: .whitespaces).isEmpty ? 0 : parseNumber(text)
        }
        guard !update.isEmpty else {
            remaining = [:]
            note = ("مفيش حاجة اتغيرت — عدّل «المتبقي» في صنف الأول.", false)
            return
        }
        let ok = await model.writeDoc("تحديث متبقي النثريات (\(update.count) صنف)") { doc in
            var mrem = doc["mrem"] as? [String: Double] ?? [:]
            for (key, value) in update { mrem[key] = value }
            doc["mrem"] = mrem
        }
        guard ok else { return }
        remaining = [:]
        let nowLeft = rows.reduce(0.0) { $0 + $1.remainingValue }
        note = ("اتحفظ ✓ — المتبقي بقى " + Theme.number(nowLeft) + " جنيه، والمستهلك "
            + Theme.number(BalanceEngine.miscUsed(model.doc)) + " جنيه.", true)
    }
}

/// The line under «حفظ» in النثريات: green when the write landed, muted when there was nothing to
/// write. A named sub-view so the screen's body stays one lookup and one ternary.
private struct MiscNoteLine: View {
    let text: String
    let ok: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(ok ? Theme.green : Theme.muted)
            .listRowBackground(Theme.card)
    }
}
