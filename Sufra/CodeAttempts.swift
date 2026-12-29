import Foundation

/// عدّاد محاولات كود الكتيبة. الحد الحقيقي لازم يبقى على السيرفر (شوف الـmigration)، وده بيمنع
/// المحاولة السهلة من التطبيق وبيقول للمستخدم يستنى بدل ما يفضل يجرّب.
enum CodeAttempts {
    /// عشرين محاولة في الساعة، زي حد السيرفر بالحرف. قرار «وحّد التطبيق على ٢٠ محاولة» —
    /// قرار، مصدره مش ممسوك — مسجّل في supabase/notes/2026-12-29_door2-decisions.md. الحد الحقيقي على السيرفر، وده اللي بيمنع المحاولة السهلة من التطبيق.
    static let maxTries = 20
    static var window: TimeInterval { 60 * 60 }

    static let triesKey = "sufra.code.tries"
    static let firstAtKey = "sufra.code.firstAt"

    static func locked(tries: Int, firstAt: Date?, now: Date) -> Bool {
        guard tries >= maxTries, let firstAt else { return false }
        return now.timeIntervalSince(firstAt) < window
    }

    /// محاولة غلط واحدة. أول محاولة في النافذة هي اللي بتسجل بدايتها.
    static func afterWrong(tries: Int, firstAt: Date?, now: Date) -> (tries: Int, firstAt: Date?) {
        if let firstAt, now.timeIntervalSince(firstAt) < window {
            return (tries + 1, firstAt)
        }
        return (1, now)
    }

    static func tries(_ defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: triesKey)
    }

    static func firstAt(_ defaults: UserDefaults = .standard) -> Date? {
        let t = defaults.double(forKey: firstAtKey)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    static func record(tries: Int, firstAt: Date?, _ defaults: UserDefaults = .standard) {
        defaults.set(tries, forKey: triesKey)
        if let firstAt { defaults.set(firstAt.timeIntervalSince1970, forKey: firstAtKey) }
        else { defaults.removeObject(forKey: firstAtKey) }
    }

    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: triesKey)
        defaults.removeObject(forKey: firstAtKey)
    }

    /// كود صح بيصفّر العدّاد: المحاولات اللي فاتت مش مشكلة، والمستخدم دخل.
    static func lockedNow(_ defaults: UserDefaults = .standard) -> Bool {
        locked(tries: tries(defaults), firstAt: firstAt(defaults), now: Date())
    }

    static func recordWrong(_ defaults: UserDefaults = .standard) {
        let step = afterWrong(tries: tries(defaults), firstAt: firstAt(defaults), now: Date())
        record(tries: step.tries, firstAt: step.firstAt, defaults)
    }

    static let lockedNote = "جرّبت كتير على الأكواد. استنى شوية وجرّب تاني، أو كلّم مسؤول الميس."
}
