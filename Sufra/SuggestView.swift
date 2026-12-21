import SwiftUI

/// اقتراح: what the kitchen can cook out of what is actually in the store, for how many men and
/// how many days, what is one ingredient short, and a plan that avoids repeating a dish inside
/// three days. The arithmetic is ChefEngine's, which is a port of the web app's chef.

struct SuggestView: View {
    @EnvironmentObject var model: AppModel

    @State private var people = ""
    @State private var days = ""
    @State private var from = ""
    @State private var types: Set<String> = ["b", "l", "d"]
    /// ١٧٠: رد الكتابة — نجاح أو فشل — مكان الزرار نفسه.
    @State private var planNote = ""

    private var head: Int { SuggestRules.people(people) }
    private var span: Int { SuggestRules.days(days) }
    private var start: String { from.isEmpty ? model.today : from }

    private var store: ChefEngine.Store { ChefEngine.store(model.doc) }
    private var result: (slots: [ChefEngine.Slot], left: ChefEngine.Store) {
        ChefEngine.plan(people: head, days: span, types: ["b", "l", "d"].filter { types.contains($0) },
                        start: start, store: store)
    }

    /// The dishes one item short of enough, and the dishes there is enough of. Both are worked out
    /// here so no view expression carries three lookups in a row.
    private var shortRecipes: [(ChefEngine.Recipe, [String])] {
        ChefEngine.recipes
            .filter { ChefEngine.servings($0, store) < head }
            .map { ($0, ChefEngine.missing($0, store, people: head)) }
            .filter { $0.1.count == 1 }
    }

    private var readyRecipes: [(ChefEngine.Recipe, Int)] {
        ChefEngine.recipes
            .map { ($0, ChefEngine.servings($0, store)) }
            .filter { $0.1 >= 1 }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        ScreenList("suggest.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: SuggestView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection("لمين ولكام يوم") {
                FieldRow(label: "عدد الأفراد", text: $people, keyboard: .numberPad, latin: true, digitsOnly: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "عدد الأيام", text: $days, keyboard: .numberPad, latin: true, digitsOnly: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "من تاريخ", text: $from, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                HStack(spacing: 8) {
                    ForEach(["b", "l", "d"], id: \.self) { t in
                        let on = types.contains(t)
                        Button {
                            if on { types.remove(t) } else { types.insert(t) }
                        } label: {
                            Text(ChefEngine.typeLabel(t))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(on ? .white : Theme.terra)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(on ? Theme.terra : Theme.gold.opacity(0.16))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
                .listRowBackground(Theme.card)
            }


            KitSection("الموجود عندك") {
                if store.order.isEmpty {
                    Text("المخزون فاضي. سجّل مشتريات أو صرف الأول.")
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    Text(store.order.map { key in
                        (ChefEngine.ingredient(key)?.name ?? key) + ": " + ChefEngine.amountText(key, store.available(key))
                    }.joined(separator: "، "))
                        .font(.system(size: 12)).foregroundColor(Theme.label)
                        .listRowBackground(Theme.card)
                }
                if !store.unknown.isEmpty {
                    Text("أصناف مش داخلة في الاقتراح: " + store.unknown.joined(separator: "، "))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
            }


            KitSection("تقدر تعمل دلوقتي") {
                let ready = readyRecipes
                if ready.isEmpty {
                    Text("الموجود مش كفاية لأي أكلة.").font(.system(size: 12)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(Array(ready.enumerated()), id: \.offset) { _, pair in
                        let recipe = pair.0
                        let enough = pair.1
                        let costEach = perManCost(recipe)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(recipe.name).font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(recipe.types.map { ChefEngine.typeLabel($0) }.joined(separator: " / "))
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("يكفي \(enough) فرد").font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.green)
                                Text(costEach > 0 ? "للفرد \(Theme.number(costEach))" : "من المخزون/الصرف")
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }


            let short = shortRecipes
            if !short.isEmpty {
                KitSection("ناقصها حاجة واحدة بس") {
                    ForEach(Array(short.enumerated()), id: \.offset) { _, pair in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pair.0.name).font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text(pair.1[0]).font(.system(size: 11)).foregroundColor(Theme.terra)
                        }
                        .listRowBackground(Theme.card)
                    }
                }

            }

            KitSection("خطة \(span) يوم لـ \(head) فرد") {
                let slots = result.slots
                let grouped = Dictionary(grouping: slots, by: { $0.date })
                ForEach(grouped.keys.sorted(), id: \.self) { date in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(HomeEngine.dayLabel(date))
                            .font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                        ForEach(Array((grouped[date] ?? []).enumerated()), id: \.offset) { _, slot in
                            HStack(alignment: .top, spacing: 6) {
                                Text(ChefEngine.typeLabel(slot.type))
                                    .font(.system(size: 10, weight: .semibold)).foregroundColor(Theme.terra)
                                    .frame(width: 34, alignment: .leading)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(slot.recipe?.name ?? "مفيش مخزون يكفي \(head) فرد")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(slot.recipe == nil ? Theme.muted : Theme.label)
                                    if slot.recipe != nil {
                                        Text(slot.used.joined(separator: "، "))
                                            .font(.system(size: 10)).foregroundColor(Theme.muted)
                                        Text(slot.cost > 0 ? "تكلفة \(Theme.number(slot.cost))" : "من المخزون/الصرف")
                                            .font(.system(size: 10)).foregroundColor(Theme.muted)
                                            .environment(\.layoutDirection, .leftToRight)
                                    }
                                }
                                Spacer()
                            }
                        }
                    }
                    .listRowBackground(Theme.card)
                }
                Text("الخطة بتوزّع الموجود على الأيام من غير ما تكرر نفس الأكلة قريب، وبتقف لما المخزون يخلص.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection {
                PrimaryButton(title: "حط الخطة في الجدول",
                              enabled: result.slots.contains { $0.recipe != nil }) {
                    Task { await commitPlan() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                Text("بيتكتب في الجدول اسم الأكلة بس — الحساب بيتم وقت ما تسجّل الوجبة بمكوناتها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                if !planNote.isEmpty {
                    Text(planNote)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                        .accessibilityIdentifier("suggest.planNote")
                }
            }


        }
        .navigationTitle("اقتراح")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if people.isEmpty { people = String(model.doc.officers.count) }
            if days.isEmpty { days = "7" }
        }
    }

    private func perManCost(_ recipe: ChefEngine.Recipe) -> Double {
        var copy = store
        return ChefEngine.cook(recipe, &copy, people: 1).cost
    }

    /// ١٧٠: الكتابة كانت بتحصل والنتيجة بتترمى، فمفيش أي رد. النتيجة بتتمسك والنص بيقول
    /// اللي حصل — والمسار نفسه زي ما هو.
    private func commitPlan() async {
        let slots = result.slots.filter { $0.recipe != nil }
        guard !slots.isEmpty else { return }
        let written = await model.writeDoc("حط الخطة في الجدول: \(slots.count) وجبة") { doc in
            var plan = doc["plan"] as? [String: String] ?? [:]
            for slot in slots {
                guard let recipe = slot.recipe else { continue }
                plan[slot.date + "|" + slot.type] = recipe.name
            }
            doc["plan"] = plan
        }
        if written {
            planNote = "اتحطت في الجدول: " + String(slots.count) + " وجبة."
        } else {
            planNote = model.error ?? "الخطة ما اتحطتش. جرّب تاني."
        }
    }
}
