import Foundation

/// الأرقام المرحّلة: the per-item figures a document carries from one month to the next
/// (`used`, `usedI`, `adj`, `adjI`).
///
/// The close used to read them with `as? Double`, so a figure written as a whole number was not a
/// Double and was dropped without a word: the carried consumption vanished and the kitchen's
/// balance came back as if nothing had been eaten. A number is a number whichever way it was
/// written, and this reads all of them the same way.
enum CarriedFigure {

    /// The map as the document holds it, with every figure read as a number.
    static func map(_ raw: Any?) -> [String: Double] {
        var out: [String: Double] = [:]
        if let typed = raw as? [String: Double] {
            for (key, value) in typed { out[key] = value }
            return out
        }
        guard let any = raw as? [String: Any] else { return out }
        for (key, value) in any {
            if let number = number(value) { out[key] = number }
        }
        return out
    }

    /// A figure written as a whole number, a decimal, an NSNumber or text.
    static func number(_ value: Any?) -> Double? {
        switch value {
        case let d as Double: return d
        case let i as Int: return Double(i)
        case let n as NSNumber: return n.doubleValue
        case let s as String:
            let t = s.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
            return t.isEmpty ? nil : Double(t)
        default: return nil
        }
    }
}
