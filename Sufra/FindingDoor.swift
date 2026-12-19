import Foundation

/// Where a finding's «مكانها» sends him.
///
/// The chip said the place in words and nothing else: a label that reads like a door and does not open
/// is worse than a label that never claimed to be one (١٣٣). The map is here so a test can check that
/// every place the engines write has a door, and so a new place without one fails loudly.
enum FindingDoor: String, CaseIterable {
    case settings, collection, officers, stock, purchases, suppliers, meals, dayClose, cashbook, gas

    /// The text the engines write in `Finding.place`.
    var place: String {
        switch self {
        case .settings: return "الإعدادات"
        case .collection: return "التحصيل"
        case .officers: return "الضباط"
        case .stock: return "المخزون"
        case .purchases: return "المشتريات"
        case .suppliers: return "الموردين"
        case .meals: return "الوجبات"
        case .dayClose: return "تقفيل اليوم"
        case .cashbook: return "دفتر الخزنة"
        case .gas: return "غاز الأنبوبة"
        }
    }

    /// The door for a place, or nil when the place is one the app has no screen for.
    static func door(for place: String) -> FindingDoor? {
        let wanted = place.trimmingCharacters(in: .whitespacesAndNewlines)
        return allCases.first { $0.place == wanted }
    }
}
