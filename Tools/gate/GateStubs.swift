import Foundation

enum Theme {
    static func number(_ value: Double) -> String { String(format: "%.2f", value) }
}

enum DayText {
    static func day(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

/// نسخة من PaymentsEngine.millis بالحرف: PaymentsEngine نفسه بيعتمد على SettleEngine اللي في ملف
/// واجهة مش في البوابة، والوظيفة دي بس اللي InvitesEngine محتاجها.
enum PaymentsEngine {
    static func millis(_ iso: String?) -> Double? {
        guard let iso, !iso.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: iso) { return d.timeIntervalSince1970 * 1000 }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso).map { $0.timeIntervalSince1970 * 1000 }
    }
}
