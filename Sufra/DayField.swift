import SwiftUI

/// خانة يوم بتفتح منتقي، مش خانة كتابة حرة.
///
/// كل خانة تاريخ في التطبيق كانت `TextField`، فبتاخد أي نص، والشاشة بتحفظه زي ما هو — و«٣٠ فبراير»
/// بيعدي (١٧٨). الخانة دي بتقرا اليوم من `DayPick` وبتكتبه بالشكل اللي الدفتر بيخزنه، فاليوم الغلط
/// مش بيتكتب أصلاً.
struct DayField: View {
    let label: String
    @Binding var day: String
    /// اسم الخانة في اختبارات الواجهة، زي «buy.date»
    var id: String?

    @State private var picking = false

    /// المنتقي بيقرا وبيعيد كتابة اليوم المخزّن، ومن غير تاريخ سليم بيفتح على النهاردة.
    private var pick: Binding<Date> {
        Binding(get: { DayPick.date(day) ?? Date() },
                set: { day = DayPick.day($0) })
    }

    private var shown: String {
        day.isEmpty ? DayPick.day(Date()) : day
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                picking.toggle()
            } label: {
                HStack {
                    Text(label)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                    Spacer(minLength: 4)
                    Text(HomeEngine.dayLabel(shown))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .environment(\.layoutDirection, .leftToRight)
                    Image(systemName: "calendar")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(id ?? "")

            if picking {
                DatePicker(label, selection: pick, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.locale, Locale(identifier: "ar_EG@numbers=latn"))
            }
        }
    }
}
