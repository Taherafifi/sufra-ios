import SwiftUI

/// Where a finding sends him: the screen the finding names, so «مكانها» is a door and not a label.
/// A finding that names several men goes to the one screen that holds all of them — seven officers
/// missing a phone number all live on الضباط.
struct MonitorDestination: View {
    let place: String

    var body: some View {
        switch place {
        case "الوجبات": MealsView()
        case "المشتريات": PurchasesView()
        case "الضباط": OfficersView()
        case "الموردين": SuppliersView()
        case "التحصيل": CollectionView()
        case "غاز الأنبوبة": GasView()
        case "دفتر الخزنة": CashBookView()
        case "تقفيل اليوم": DailyCloseView()
        case "المخزون": InventoryView()
        case "الإعدادات": SettingsView()
        default: missing
        }
    }

    private var missing: some View {
        VStack(spacing: 8) {
            Text("مفيش شاشة بالاسم ده")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.label)
            Text(place)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }
}
