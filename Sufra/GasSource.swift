import Foundation

/// One source for gas.
///
/// A cylinder bought in المشتريات already leaves the drawer as a paid purchase, and its
/// cost reaches the officers through that cylinder's shares. The manual gas figure in
/// الإعدادات posts to the same drawer a second time, so using both charges the same gas
/// twice: once as a purchase and once as an expense.
///
/// The purchase wins, because it carries the stock, the shares and the remaining gas in
/// the cylinder. The manual figure therefore only counts in a period with no cylinder
/// purchase; otherwise it resolves to zero, and the screen that shows it says why.
enum GasSource {

    struct Resolved: Equatable {
        /// what actually leaves the drawer as gas this period
        let amount: Double
        /// what was typed into الإعدادات
        let manualEntry: Double
        /// how many cylinders were bought in this period
        let cylinderPurchases: Int

        var isBlocked: Bool { cylinderPurchases > 0 && abs(manualEntry) > 0.005 }

        /// Why the manual figure is being ignored, in the words the screen shows.
        var blockedReason: String {
            guard isBlocked else { return "" }
            let cylinders = cylinderPurchases == 1 ? "أنبوبة واحدة" : "\(cylinderPurchases) أنابيب"
            return "الغاز محسوب من \(cylinders) في المشتريات، فالخانة اليدوية متقفلة عشان مايتخصمش مرتين"
        }
    }

    /// The cylinder the mess is drawing from: the first one that is neither finished nor
    /// waiting its turn. Gas on a meal comes out of this one's remaining value.
    static func active(_ doc: BattalionData) -> GasCylinder? {
        doc.gasCylinders.first { !$0.closed && !$0.waiting }
    }

    static func resolve(_ doc: BattalionData) -> Resolved {
        let cylinders = doc.buys.filter { $0.k == "gas" && $0.per == doc.per }.count
        return Resolved(amount: cylinders > 0 ? 0 : doc.gas,
                        manualEntry: doc.gas,
                        cylinderPurchases: cylinders)
    }
}
