import Foundation

/// قرار التفريغ: الكسور اللي على الضباط قبل التحصيل.
///
/// الكاش مش بيتدفع بالفرش، فالجنيه المنصّف على ضابط لازم يتفرّغ قبل ما التحصيل يتسجل. الشاشة
/// كانت بتقول الجملة وبس: «محتاجين قرار تفريغ» — مفيش زرار، والقرار بيتنفذ بتعديل المبلغ بإيده
/// واحد واحد (١٨١). هنا الحساب اللي الشيت بيعرضه، واللي بيحط الأرقام في الخانات.
enum FractionDecision {

    struct Row: Equatable, Identifiable {
        let id: String
        let name: String
        /// اللي واقف عليه الضابط
        let standing: Double
        /// الكسر اللي بيتفرّغ
        var dropped: Double { ((standing - floor(standing)) * 100).rounded() / 100 }
        /// اللي هيتحصّل بعد التفريغ: جنيه صحيح
        var after: Double { standing - dropped }
    }

    /// اللي عليه كسر حقيقي بس. اللي واقف على جنيه صحيح مابيدخلش القرار.
    static func rows(_ items: [(id: String, name: String, standing: Double)]) -> [Row] {
        items.compactMap { item in
            guard item.standing > 0.005 else { return nil }
            let row = Row(id: item.id, name: item.name, standing: item.standing)
            return row.dropped > 0.005 ? row : nil
        }
    }

    /// مجموع اللي بيتفرّغ.
    static func total(_ rows: [Row]) -> Double {
        ((rows.reduce(0.0) { $0 + $1.dropped }) * 100).rounded() / 100
    }

    /// الخانات اللي بتتملا بالجنيه الصحيح. اللي كتب فيه رقم بنفسه مابنلمسوش: ده قراره هو.
    static func fill(_ rows: [Row], into amounts: [String: String]) -> [String: String] {
        var out = amounts
        for row in rows where (out[row.id] ?? "").isEmpty {
            out[row.id] = Theme.number(row.after)
        }
        return out
    }

    /// السطر اللي فوق الشيت.
    static func summary(_ rows: [Row]) -> String {
        "لو فرّغت الكسور، التحصيل بيبقى بالجنيه الصحيح، وبيتفرّغ "
            + Theme.number(total(rows)) + " جنيه كسور على " + String(rows.count) + " ضابط."
    }
}
