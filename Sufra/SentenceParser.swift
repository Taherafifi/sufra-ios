import Foundation

/// «اشتريت خمسة كيلو طماطم بخمسين جنيه» → صنف وكمية ووحدة وسعر.
///
/// Arabic number words, the units the app knows, and the price after بـ or جنيه. It is a
/// reading aid, not an authority: what it fills into the form is shown before saving, and
/// anything it cannot read it leaves alone rather than guessing.
enum SentenceParser {

    struct Parsed: Equatable {
        var item: String
        var qty: Double
        var unit: String
        var total: Double
    }

    private static let words: [(String, Double)] = [
        ("مية", 100), ("ميتين", 200), ("ألف", 1000), ("الف", 1000),
        ("عشرين", 20), ("تلاتين", 30), ("ثلاثين", 30), ("أربعين", 40), ("اربعين", 40),
        ("خمسين", 50), ("ستين", 60), ("سبعين", 70), ("تمانين", 80), ("ثمانين", 80), ("تسعين", 90),
        ("واحد", 1), ("اتنين", 2), ("اثنين", 2), ("تلاتة", 3), ("ثلاثة", 3),
        ("أربعة", 4), ("اربعة", 4), ("خمسة", 5), ("ستة", 6), ("سبعة", 7),
        ("تمانية", 8), ("ثمانية", 8), ("تسعة", 9), ("عشرة", 10), ("عشر", 10)
    ]

    /// The same list the pickers offer, plus any word Units.info already knows — so «كيلوجرام» in a
    /// spoken sentence still reads as a unit without a second list to keep in step.
    private static let units = Units.all

    private static func isUnit(_ token: String) -> Bool {
        units.contains(token) || Units.info(token) != nil
    }

    private static func value(of token: String) -> Double? {
        if let value = Double(token.replacingOccurrences(of: "٫", with: ".")) { return value }
        return words.first(where: { $0.0 == token })?.1
    }

    private static func number(in tokens: [String]) -> Double? {
        for token in tokens {
            if let value = value(of: token) { return value }
        }
        return nil
    }

    /// «بخمسين» ← ٥٠. الكلمة تبقى سعر بس لو اللي بعد «ب» رقم أو كلمة رقم: «بطاطس» و«بصل»
    /// و«بامية» كلهم بيبدأوا بباء، وكانوا بيتاخدوا سعر، والكمية اللي بعدهم كانت بتتقرا سعر.
    private static func price(in token: String) -> Double? {
        guard token.hasPrefix("ب"), token.count > 1 else { return nil }
        return value(of: String(token.dropFirst()))
    }

    static func parse(_ text: String) -> Parsed? {
        let cleaned = text
            .replacingOccurrences(of: "،", with: " ")
            .replacingOccurrences(of: "بـ", with: " ب")
            .replacingOccurrences(of: "بخمسين", with: "ب خمسين")
        let tokens = cleaned.split(whereSeparator: { $0 == " " }).map(String.init)
        guard !tokens.isEmpty else { return nil }

        var unit = ""
        if let found = tokens.first(where: { isUnit($0) }) { unit = found }

        // the quantity is the number that comes before the unit when there is one
        var qty = 0.0
        var qtyIndex: Int? = nil
        if let unitIndex = tokens.firstIndex(of: unit), unitIndex > 0 {
            for index in 0..<unitIndex where value(of: tokens[index]) != nil {
                qty = value(of: tokens[index]) ?? 0
                qtyIndex = index
                break
            }
        }

        // the price sits after a بـ that carries a number, or before جنيه
        var total = 0.0
        if let priceIndex = tokens.firstIndex(where: { price(in: $0) != nil }) {
            total = price(in: tokens[priceIndex]) ?? 0
        }
        if total == 0, let poundIndex = tokens.firstIndex(of: "جنيه"), poundIndex > 0 {
            total = number(in: Array(tokens[..<poundIndex].reversed())) ?? 0
        }
        // مفيش سعر صريح: أول رقم متبقّي بعد ما شيلنا رقم الكمية. رقم الكمية ما بيتاخدش سعر
        // أبدًا — «اشتريت خمسة كيلو بطاطس» كانت بتطلع بخمسة جنيه سعر، والرقم ده هو الكمية.
        if total == 0 {
            total = tokens.enumerated()
                .filter { $0.offset != qtyIndex }
                .compactMap { value(of: $0.element) }
                .first ?? 0
        }

        // the item is the word right after the unit, or the longest word left
        var item = ""
        if let unitIndex = tokens.firstIndex(of: unit), unitIndex + 1 < tokens.count {
            item = tokens[unitIndex + 1]
        }
        if item.isEmpty {
            let wordSet = Set(words.map { $0.0 })
            item = tokens
                .filter { token in
                    Double(token) == nil && !isUnit(token) && !wordSet.contains(token)
                }
                .max { $0.count < $1.count } ?? ""
        }
        let stop: Set<String> = ["اشتريت", "اشترينا", "جنيه", "ب", "من", "و", "شرينا", "كيلو"]
        if stop.contains(item) { item = "" }

        guard qty > 0 || total > 0 else { return nil }
        return Parsed(item: item, qty: qty, unit: unit, total: total)
    }
}
