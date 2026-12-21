import SwiftUI

/// A man who left the mess: the record of the settle that took him off the roll, and the rows he left
/// behind. Readable and read-only — he is not on the roll any more, and a screen that could reach him
/// to edit his phone number is the thing this screen exists to avoid.
struct DepartedView: View {
    @EnvironmentObject var model: AppModel
    let settle: SettleRecord

    private var meals: [Meal] {
        model.doc.meals.filter { $0.eaters.contains(settle.officer) }
            .sorted { $0.date > $1.date }
    }

    private var pays: [Payment] {
        model.doc.pays.filter {
            $0.officer == settle.officer && !$0.id.hasPrefix(SettleEngine.movementPrefix)
        }
    }

    private var deposits: [Deposit] {
        model.doc.deposits.filter { $0.officer == settle.officer }
    }

    var body: some View {
        List {
            recordSection
            mealsSection
            paysSection
            depositsSection
            KitSection {
                Text("السطور دي للقراءة بس. هو مش على القايمة، فمفيش تعديل من هنا.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }

        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle(settle.name)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("departed.root")
    }

    private var recordSection: some View {
        Section("تصفية \(settle.name)") {
            figure("خرج", HomeEngine.dayLabel(settle.d))
            figure("الصافي وقت التصفية", Theme.number(abs(settle.net)))
            figure("أساسي الميس اللي دفعه وقتها", Theme.number(settle.feePaid))
            if !settle.why.isEmpty {
                Text(settle.why).font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }
            Text("الضابط ما يخرجش ولا يتفصل غير لما يصفّي وتبقى ذمته صفر. الأرقام دي هي اللي اتسجلت وقت ما خرج، وبتفضل للقراءة. اللي يتسجل عليه دين بيفضل محسوب في «اللي على الضباط» لحد ما يتقفل، ومش بيتشال بخروجه.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
                .listRowBackground(Theme.card)
        }
    }

    private var mealsSection: some View {
        Section("اللي أكله (\(meals.count))") {
            if meals.isEmpty {
                Text("مفيش أكل مسجل باسمه.")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(meals, id: \.id) { meal in
                    figure(HomeEngine.dayLabel(meal.date) + " — " + meal.name,
                           Theme.number(MealEngine.share(meal, for: settle.officer)))
                }
            }
        }
    }

    private var paysSection: some View {
        Section("اللي دفعه (\(pays.count))") {
            if pays.isEmpty {
                Text("مفيش دفعات مسجلة باسمه.")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(pays.enumerated()), id: \.offset) { _, pay in
                    figure(HomeEngine.dayLabel(pay.d) + (pay.why.isEmpty ? "" : " — " + pay.why), Theme.number(pay.amount))
                }
            }
        }
    }

    private var depositsSection: some View {
        Section("أساسي الميس اللي دخل الخزنة (\(deposits.count))") {
            if deposits.isEmpty {
                Text("مفيش سطور أساسي باسمه.")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(deposits.enumerated()), id: \.offset) { _, dep in
                    figure(HomeEngine.dayLabel(dep.d) + (dep.cash ? "" : " — مش نقدي"), Theme.number(dep.amount))
                }
            }
        }
    }

    private func figure(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundColor(Theme.muted)
            Spacer()
            Text(value).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }
}
