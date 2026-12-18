import Foundation

/// نتيجة جرد صنف واحد: الفرق بين الفعلي والدفتري، والكلام اللي بيتكتب على الشاشة بعده.
///
/// الجرد المطابق كان بيمسح الخانة ويسكت: الضابط يكتب الرقم، يدوس «جرد»، الخانة تفضى، ومفيش
/// أي كلمة تقول له إنه اتسجل. يعني إما يعيده تاني أو يفتكر إنه بايظ (١١٠).
enum StockCount {

    /// الفرق اللي بيتحسب: تحته الرقمين متساويين، مش «فرق صغير».
    static let tolerance = 0.0001

    enum Outcome: Equatable {
        /// الفعلي زي الدفتري
        case same
        /// زيادة على الدفتري: الكمية، وتمنها
        case more(Double, Double)
        /// عجز: الكمية، وتمنها
        case less(Double, Double)
    }

    static func outcome(counted: Double, book: Double, unitCost: Double) -> Outcome {
        let delta = counted - book
        if abs(delta) <= tolerance { return .same }
        let money = ((abs(delta) * unitCost) * 100).rounded() / 100
        return delta > 0 ? .more(abs(delta), money) : .less(abs(delta), money)
    }

    /// اللي بيتكتب تحت الصنف بعد ما يتسجل، في الحالات التلاتة.
    static func note(_ outcome: Outcome, unit: String) -> String {
        switch outcome {
        case .same:
            return "اتسجّل: الفعلي زي الدفتري، مفيش فرق."
        case let .more(qty, money):
            return "اتسجّل: زيادة \(Theme.number(qty)) \(unit) بقيمة \(Theme.number(money)) جنيه."
        case let .less(qty, money):
            return "اتسجّل: عجز \(Theme.number(qty)) \(unit) بتمن \(Theme.number(money)) جنيه."
        }
    }

    /// سطر السجل. الجرد المطابق بيتسجل كمان: إن الصنف اتعدّ النهاردة حقيقة تستاهل تبان.
    static func log(_ outcome: Outcome, item: String, counted: Double, book: Double) -> String {
        switch outcome {
        case .same:
            return "جرد \(item): الفعلي \(Theme.number(counted)) زي الدفتري \(Theme.number(book)) — مفيش فرق"
        case let .more(qty, money):
            return "جرد \(item): الفعلي \(Theme.number(counted)) بدل \(Theme.number(book)) — زيادة \(Theme.number(qty)) بـ\(Theme.number(money)) جنيه"
        case let .less(qty, money):
            return "جرد \(item): الفعلي \(Theme.number(counted)) بدل \(Theme.number(book)) — \(Theme.number(qty)) بتمن \(Theme.number(money)) جنيه"
        }
    }

    /// اللي بيتحط على الصنف من فلوس: بالسالب للعجز، بالموجب للزيادة، وصفر للمطابق.
    static func loss(_ outcome: Outcome) -> Double {
        switch outcome {
        case .same: return 0
        case let .more(_, money): return money
        case let .less(_, money): return -money
        }
    }

    /// الكمية اللي بتتضاف على الرصيد.
    static func delta(_ outcome: Outcome) -> Double {
        switch outcome {
        case .same: return 0
        case let .more(qty, _): return qty
        case let .less(qty, _): return -qty
        }
    }
}
