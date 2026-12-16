import Foundation

/// Splitting a day's cash difference over the officers.
///
/// **Nothing calls this any more.** The day close now splits with BooksEngine.piastreShares, so
/// the odd piastre lands on the last name, the same man the closing screen puts it on. This is
/// kept, with its tests, until he decides whether the rotating split should stay anywhere at all.
///
/// Every share is a whole number of piastres and the shares add up to the difference
/// exactly, so nothing is left over and nothing is invented. The piastres that do not
/// divide evenly rotate with a stable seed (the closing date), so over a month the extra
/// piastre visits everyone.
///
/// The result is deterministic for a given amount, name list and seed, so it can be
/// tested without a clock.
enum DeficitSplit {

    /// - Parameters:
    ///   - amount: the difference to split, in pounds; its sign is ignored.
    ///   - names: the people it is split over, in the order they should be considered.
    ///   - seed: which of them takes the first leftover piastre. Use `seed(for:)` with the
    ///     closing date so the remainder moves from day to day.
    static func even(_ amount: Double, over names: [String], seed: Int = 0) -> [(name: String, amount: Double)] {
        guard !names.isEmpty else { return [] }
        let cents = Int((abs(amount) * 100).rounded())
        let count = names.count
        let base = cents / count
        let leftover = cents % count
        let start = ((seed % count) + count) % count

        return names.enumerated().map { index, name in
            let gets = ((index - start + count) % count) < leftover ? 1 : 0
            return (name, Double(base + gets) / 100)
        }
    }

    /// The seed the closing screen uses: the day and month of the closing date, so the
    /// leftover piastre moves to the next officer each day and never sticks to one name.
    static func seed(for date: String) -> Int {
        let parts = date.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), let day = Int(parts[2]) else { return 0 }
        return day + month * 31
    }
}
