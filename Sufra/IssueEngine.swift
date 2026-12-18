import Foundation

/// تسجيل صرف: goods leaving the store for the kitchen. It is a transfer, not a note — the store is
/// worth less by exactly what the kitchen gained, or the same sacks are counted in two places.
enum IssueEngine {

    /// What recording an issue takes out of the store, in the store's own unit.
    ///
    /// The incidental store (`kind == "m"`) has its own inventory and its own count, so it takes
    /// nothing from here. Anything else is a transfer: the row feeds the kitchen's store and this
    /// figure leaves the store, so the two together still add up to what was there before.
    static func stockOut(_ doc: BattalionData, item: String, unit: String, qty: Double,
                         kind: String) -> (used: (name: String, qty: Double)?, problem: String?) {
        guard kind != "m" else { return (nil, nil) }
        guard qty > 0 else { return (nil, "اكتب الكمية اللي اتصرفت") }
        guard let line = StockEngine.compute(doc).lines.first(where: { $0.name == item }) else {
            return (nil, "الصنف ده مش في المخزون، فمفيش حاجة تتصرف منه.")
        }
        guard let converted = Units.convert(qty, from: unit, to: line.unit) else {
            return (nil, "الوحدة «" + unit + "» مش بتتحول لـ«" + line.unit + "».")
        }
        return ((line.name, converted), nil)
    }
}
