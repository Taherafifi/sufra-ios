import SwiftUI

/// جولة سريعة: the five steps, one at a time, each opening the screen it talks about. He can walk
/// back and forth, skip it, or leave at any point; finishing or skipping stops الرئيسية offering it,
/// and الدليل opens it again whenever he wants.
struct TourView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var index = 0

    private var step: TourStep { TourEngine.step(index) }
    private var isLast: Bool { index >= TourEngine.steps.count - 1 }

    var body: some View {
        ScreenList("tour.root") {
            KitSection("الخطوات") {
                Text(TourEngine.heading(index))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                VStack(alignment: .leading, spacing: 6) {
                    Text(step.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Theme.label)
                    Text(step.body)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
                NavigationLink {
                    destination(step.place)
                } label: {
                    Text(step.action)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
            }


            KitSection {
                if index > 0 {
                    Button("السابق") { index -= 1 }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
                if isLast {
                    Button("خلصت") {
                        TourEngine.finish()
                        dismiss()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.green)
                    .listRowBackground(Theme.card)
                } else {
                    Button("التالي") { index += 1 }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
                Button("تخطّي الجولة") {
                    TourEngine.finish()
                    dismiss()
                }
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
                .listRowBackground(Theme.card)
                    Text("الجولة بتظهر مرة واحدة في الرئيسية. تقدر ترجعها من «الدليل» في أي وقت.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

        }
        .navigationTitle("جولة سريعة")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The screen a step talks about, so the tour ends on the thing itself.
    @ViewBuilder
    private func destination(_ place: TourStep.Place) -> some View {
        switch place {
        case .officers:
            OfficersView()
        case .purchases:
            PurchasesView()
        case .meals:
            MealsView()
        case .collection:
            CollectionView()
        case .monthClose:
            MonthCloseView()
        }
    }
}
