import SwiftUI

/// وجبات شهر مقفول: what a closed month actually ate, read the way the open period reads it and
/// nothing more. The month is closed, so no row offers تعديل or احذف and no gas moves: every figure
/// here comes from the archived meal rows themselves.
struct ArchivedMealsView: View {
    @EnvironmentObject var model: AppModel

    /// The period the closed month closed, and the name it carries in الأرشيف.
    let per: Double
    let label: String

    private var meals: [Meal] { MonthCloseEngine.archivedMeals(model.rawDoc, per: per) }
    private var rows: [MealRow] { MealEngine.rows(meals) }
    private var food: Double { rows.reduce(0.0) { $0 + $1.food } }
    private var portions: Double { rows.reduce(0.0) { $0 + $1.portions } }

    var body: some View {
        ScreenList("archive.meals") {
            Section {
                if rows.isEmpty {
                    Text("مفيش وجبات محفوظة للشهر ده.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(rows.count) وجبة · \(Theme.number(portions)) نصيب")
                                .font(.system(size: 12)).foregroundColor(Theme.muted)
                            Text("الشهر مقفول — بتتقرا بس")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .accessibilityIdentifier("archive.meals.readonly")
                        }
                        Spacer()
                        Text(Theme.number(food))
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(Theme.terra)
                            .environment(\.layoutDirection, .leftToRight)
                        Text("جنيه").font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(Theme.card)
                }
            }

            if !rows.isEmpty {
                Section {
                    ForEach(rows, id: \.meal.id) { row in
                        mealRow(row)
                            .listRowBackground(Theme.card)
                    }
                } header: {
                    Text("الوجبات")
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.muted)
                }
            }
        }
        .navigationTitle("وجبات " + label)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One archived meal, laid out the way الوجبات lays out a live one: name, what it cost, the day
    /// and the share, the ingredients, and who ate.
    private func mealRow(_ row: MealRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.meal.name).font(.system(size: 15, weight: .semibold))
                if row.meal.sub {
                    Text("مدعومة")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.gold)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Theme.number(row.food))
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                    if row.gas > 0.005 {
                        Text("+ غاز \(Theme.number(row.gas))")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            Text(HomeEngine.dayLabel(row.meal.date) + " · " + MealEngine.typeLabel(row.meal.t)
                 + " · " + Theme.number(row.portions) + " نصيب · للفرد " + Theme.number(row.perHead))
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            Text("\(MealEngine.ingredientsLine(row.meal)) · \(row.kind)")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            let guests = MealEngine.guestLine(row.meal)
            if !guests.isEmpty {
                Text(guests)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.terra.opacity(0.8))
            }
        }
        .padding(.vertical, 2)
    }
}
