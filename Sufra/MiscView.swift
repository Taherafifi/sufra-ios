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
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: MiscView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            // the hero is its own panel card: it must not sit inside a white card as well
            miscHero
                .kitRow()


            KitSection("غاز") {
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
            }


            KitSection("أصناف النثريات") {
                if rows.isEmpty {
                    Text("لسه مفيش نثريات مسجلة.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(rows) { row in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(row.item).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                // اللوحة: الوحدة في شيب على سطر الاسم
                                Chip("\(Theme.number(row.available)) \(row.unit)", tint: Theme.gold)
                            }
                            // اللوحة: «المتبقي آخر الشهر» عنوان، والبوكس كامل العرض تحته
                            Text("المتبقي آخر الشهر")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            TextField("فاضي = اتستهلك كله",
                                      text: Binding(get: { remaining[row.key] ?? Theme.number(row.remaining) },
                                                    set: { remaining[row.key] = $0 }))
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: .infinity)
                                .environment(\.layoutDirection, .leftToRight)
                            Text("مستهلك \(Theme.number(row.usedValue)) جنيه")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .environment(\.layoutDirection, .leftToRight)
                            // اللوحة: «حفظ» جوه كارت الصنف نفسه، مش زرار واحد للقايمة كلها
                            PrimaryButton(title: "حفظ") { Task { await save() } }
                        }
                        .listRowBackground(Theme.card)
                    }
                    if let shown = note {
                        MiscNoteLine(text: shown.text, ok: shown.ok)
                    }
                }
            }


            SectionHead(title: "توزيعها على الضباط")
                .padding(.horizontal, 4)
                .listRowBackground(Color.clear)

            if BalanceEngine.accounts(model.doc).rows.isEmpty {
                KitSection {
                    Text("لسه مفيش ضباط في الكتيبة.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
            } else {
                ForEach(BalanceEngine.accounts(model.doc).rows, id: \.officerID) { row in
                    officerCard(name: row.name, incidentals: row.incidentals, gas: row.gas)
                        .listRowBackground(Color.clear)
                }
            }



            KitSection {
                Text("نثرياته = حصته من النثريات المستهلكة بالتساوي على كل الضباط + حصته من الهالك الموزّع، بعدد الوجبات اللي أكلها. غازه رقم لوحده: اللي وجباته سحبته من الأنبوبة، بيتحسب على اللي أكل. وسعر الوجبة اللي فوق رقم تاني بيوصف الشهر، مش حصة أحد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("النثريات")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// اللوحة: الأرقام التلاتة في كارت عنابي واحد جنب بعض بخط كبير، وسعر الوجبة تحتهم بعد خط
    /// فاصل. نفس الأرقام اللي كانت في أربع سطور، مفيش رقم اتغير.
    private var miscHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                heroFigure("المتاح", available, Theme.onPanel)
                heroFigure("المستهلك", used, Theme.onPanel.opacity(0.9))
                heroFigure("المتبقي", left, Theme.gold)
            }
            Rectangle()
                .fill(Theme.onPanel.opacity(0.22))
                .frame(height: 1)
                .padding(.vertical, 12)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("سعر الوجبة من النثريات")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Theme.onPanel.opacity(0.85))
                Spacer(minLength: 8)
                Text(Theme.number(perMeal))
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(Theme.gold)
                    .environment(\.layoutDirection, .leftToRight)
                Text("جنيه").font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.gold)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
    }

    private func heroFigure(_ label: String, _ value: Double, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundColor(Theme.onPanel.opacity(0.85))
            Text(Theme.number(value))
                .font(.system(size: 26, weight: .heavy))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// اللوحة: كل ضابط كارت، بدايرة أول حرف من اسمه، ورقمين في عمودين تحت عنوانين صغيرين،
    /// بدل سطر واحد الأرقام فيه لازقة في الاسم.
    private func officerCard(name: String, incidentals: Double, gas: Double) -> some View {
        WhiteCard {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Theme.sand).frame(width: 34, height: 34)
                    Text(String(name.prefix(1)))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.terra)
                }
                Text(name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer(minLength: 0)
            }
            HStack(alignment: .top, spacing: 8) {
                figureColumn("نثرياته", incidentals, Theme.label)
                figureColumn("غازه", gas, Theme.muted)
            }
        }
    }

    private func figureColumn(_ label: String, _ value: Double, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 10)).foregroundColor(Theme.muted)
            Text(Theme.number(value))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Only what he typed is written. A row he never touched keeps the figure it already had —
    /// the field shows that figure, so saving the screen must not turn it into zero. The field is
    /// keyed by the row's key, so two items that share a display name stay two rows.
    private func save() async {
        var update: [String: Double] = [:]
        for row in rows {
            guard let text = remaining[row.key] else { continue }
            // a row he cleared is not a row of zero: he writes the zero if that is what he means
            // (item 44). An unreadable figure stops the save and names the item.
            let taken = NumberField.read(text).take("المتبقي في \(row.item)", .figure)
            guard let value = taken.figure else { model.error = taken.sentence; return }
            update[row.key] = value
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
