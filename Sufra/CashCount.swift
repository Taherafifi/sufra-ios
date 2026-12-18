import Foundation

/// جرد الخزنة: the figure the manager actually counted in the drawer, and when he counted it.
///
/// It is a fact about the drawer, not a movement. A count that matches the book moves no money, and
/// an empty drawer is counted as zero, so the figure is kept beside the book (the web app's `count`)
/// instead of only living inside a journal entry that needs a difference to exist. The month close
/// reads it: `count` is the number, `countD` the day it was taken, `countAt` the instant, and
/// `countPer` the period it belongs to. The last three are this app's own keys — the web app reads
/// `count` and ignores the rest.
enum CashCount {

    /// The figure on the document, or nil when nobody has counted. Zero is a count.
    static func value(_ raw: [String: Any]) -> Double? {
        guard let stored = raw["count"] else { return nil }
        if let d = stored as? Double { return d }
        if let i = stored as? Int { return Double(i) }
        if let s = stored as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty {
            return parseNumber(s)
        }
        return nil
    }

    /// The day the count was taken, empty on documents written before the day was kept.
    static func day(_ raw: [String: Any]) -> String { (raw["countD"] as? String) ?? "" }

    /// The instant it was taken, when the build that wrote it kept one.
    static func at(_ raw: [String: Any]) -> Double? {
        if let d = raw["countAt"] as? Double, d > 0 { return d }
        if let i = raw["countAt"] as? Int, i > 0 { return Double(i) }
        return nil
    }

    /// The period the count belongs to, when it was written with one.
    static func period(_ raw: [String: Any]) -> Double? {
        if let d = raw["countPer"] as? Double { return d }
        if let i = raw["countPer"] as? Int { return Double(i) }
        if let s = raw["countPer"] as? String, let d = Double(s) { return d }
        return nil
    }

    /// The document with a count recorded against a day and a period. It is written the moment the
    /// manager says what he counted, so the figure cannot be lost with the screen that typed it.
    static func recorded(_ raw: [String: Any], value: Double, day: String, at millis: Double,
                         period: Double) -> [String: Any] {
        var out = raw
        out["count"] = (value * 100).rounded() / 100
        out["countD"] = day
        out["countAt"] = millis.rounded()
        out["countPer"] = period
        return out
    }
}
