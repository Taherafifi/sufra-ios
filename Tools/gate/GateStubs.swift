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
