import Foundation

/// نتيجة محاولة دخول بسؤال الأمان. الفرق المهم هنا: «الجواب غلط» مش زي «مش عارفين نسأل السيرفر».
/// التاني مش محاولة من المستخدم، ومايصحّش يقرّبه من القفل.
enum RecoveryOutcome: Equatable {
    case signedIn
    case wrongAnswer
    /// الشبكة، أو رقم تشفير مش مقروء، أو كلمة سر قديمة: مش جوابه الغلط
    case problem(String)

    var countsAsWrong: Bool { self == .wrongAnswer }
}

/// عدّاد محاولات الدخول بسؤال الأمان. العدّاد عايش على الجهاز، مش في الشاشة: قبل كده كان `@State`،
/// فقفل الشيت وفتحه تاني كان بيرجّعه صفر، والقفل عمره ما كان بيقفل حاجة.
enum RecoveryLock {
    /// عشرين محاولة، زي حد السيرفر في `recovery_redeem_attempts` (٢٠/ساعة). قرار «وحّد التطبيق على
    /// ٢٠ محاولة» — قرار، مصدره مش ممسوك — مسجّل في supabase/notes/2026-12-29_door2-decisions.md. قبل كده كان ٥، فالتطبيق كان بيقفل الشاشة قبل ما حد السيرفر يوصل.
    static let maxTries = 20
    /// نفس مهلة قفل كلمة السر
    static var window: TimeInterval { TimeInterval(Config.lockoutMinutes) * 60 }

    static let triesKey = "sufra.recovery.tries"
    static let lockedAtKey = "sufra.recovery.lockedAt"

    static func locked(tries: Int, lockedAt: Date?, now: Date) -> Bool {
        guard tries >= maxTries, let lockedAt else { return false }
        return now.timeIntervalSince(lockedAt) < window
    }

    /// محاولة غلط واحدة: العدّاد بيزيد، وأول ما يوصل الحد بيتسجل وقت القفل.
    static func afterWrong(tries: Int, now: Date) -> (tries: Int, lockedAt: Date?) {
        let next = tries + 1
        return (next, next >= maxTries ? now : nil)
    }

    static func tries(_ defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: triesKey)
    }

    static func lockedAt(_ defaults: UserDefaults = .standard) -> Date? {
        let t = defaults.double(forKey: lockedAtKey)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    static func record(tries: Int, lockedAt: Date?, _ defaults: UserDefaults = .standard) {
        defaults.set(tries, forKey: triesKey)
        if let lockedAt { defaults.set(lockedAt.timeIntervalSince1970, forKey: lockedAtKey) }
        else { defaults.removeObject(forKey: lockedAtKey) }
    }

    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: triesKey)
        defaults.removeObject(forKey: lockedAtKey)
    }

    /// القفل بيعدّي لوحده بعد المهلة. العدّاد اللي لسه تحت الحد ما يتصفّرش هنا: هو محاولات حقيقية.
    static func resetIfExpired(now: Date, _ defaults: UserDefaults = .standard) {
        let t = tries(defaults)
        guard t >= maxTries else { return }
        if !locked(tries: t, lockedAt: lockedAt(defaults), now: now) { clear(defaults) }
    }
}
