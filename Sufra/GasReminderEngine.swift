import Foundation

/// تذكير الأنبوبة, ported from the web app's gasRemInit / gasRemCount / gasRemTh / gasRemState /
/// gasRemNext / gasRemReset (index.html:1244-1249).
///
/// The counter is the number of meals recorded since the stamp, so a month close resets it by
/// clearing the meals and nothing has to touch it. The learned life is a figure of its own: it is
/// written when a cylinder is changed after three meals or more, and a close leaves it alone.
enum GasReminderEngine {

    struct State {
        /// meals recorded since the stamp
        let n: Int
        /// the count at which the reminder starts asking
        let t1: Int
        /// the count at which it says the cylinder is done
        let t2: Int
        /// the learned life, 0 until it is known
        let life: Double
        /// 0 quiet, 1 «قربت تخلص», 2 «شكلك خلصت»
        let level: Int
        /// whether the reminder should be on the screen: a level, and not pushed away past it
        let shown: Bool
    }

    /// Meals recorded after the stamp. A meal with no stamp of its own is not counted, the same
    /// as the web app's `m.at && m.at >= R.at`.
    static func count(_ doc: BattalionData) -> Int {
        guard let reminder = doc.gasReminder, reminder.at > 0 else { return 0 }
        return doc.meals.filter { meal in
            guard let at = meal.at else { return false }
            return at >= reminder.at
        }.count
    }

    /// 20 and 25 meals until a cylinder's life is learned; then 80% of it and the life itself.
    static func thresholds(life: Double) -> (t1: Int, t2: Int) {
        guard life > 0 else { return (20, 25) }
        let t1 = max(3, Int((life * 0.8).rounded()))
        return (t1, max(t1 + 1, Int(life.rounded())))
    }

    static func state(_ doc: BattalionData) -> State {
        let life = doc.gasReminder?.life ?? 0
        let snooze = doc.gasReminder?.snooze ?? 0
        let (t1, t2) = thresholds(life: life)
        let n = count(doc)
        let level = n >= t2 ? 2 : (n >= t1 ? 1 : 0)
        return State(n: n, t1: t1, t2: t2, life: life, level: level,
                     shown: level != 0 && Double(n) >= snooze)
    }

    /// Where «لسه شغالة» pushes the reminder to: the next round number past the count, so it
    /// stays quiet until then. Below t2 that is t2 itself — 22 meals with the threshold at 25
    /// goes quiet until 25 — and from t2 up it is the next ten above the count, never the count
    /// itself: 25 goes to 30 and 31 to 40.
    static func next(_ n: Int, _ t2: Int) -> Int {
        n >= t2 ? (n / 10 + 1) * 10 : t2
    }

    /// Starts the counter if it has never been started. Returns the document to write, or nil
    /// when there is nothing to do.
    static func started(_ raw: [String: Any], at millis: Double) -> [String: Any]? {
        if let rem = raw["gasRem"] as? [String: Any], let at = figure(rem["at"]), at > 0 { return nil }
        var out = raw
        out["gasRem"] = ["at": millis, "life": 0, "snooze": 0, "hist": [[String: Any]]()]
        return out
    }

    /// The reset the web app runs when a cylinder is changed or started: the learned life takes
    /// the count if it was three meals or more, the stamp moves to now, and the reminder is quiet
    /// again.
    static func resetting(_ raw: [String: Any], doc: BattalionData, at millis: Double) -> [String: Any] {
        var out = raw
        var rem = out["gasRem"] as? [String: Any] ?? ["at": millis, "life": 0, "snooze": 0]
        let n = count(doc)
        if n >= 3 { rem["life"] = Double(n) }
        rem["at"] = millis
        rem["snooze"] = 0
        out["gasRem"] = rem
        return out
    }

    /// «خلصت»: the same reset, plus the change kept in the history and a line in the log.
    /// Nil when the history list holds an entry nobody can read: this builds a document that is
    /// pushed, so it refuses rather than writing over the row it could not read (item 77ب).
    static func changed(_ raw: [String: Any], doc: BattalionData, at millis: Double,
                        day: String) -> [String: Any]? {
        var out = resetting(raw, doc: doc, at: millis)
        var rem = out["gasRem"] as? [String: Any] ?? [:]
        guard var hist = DocRows.writable(rem["hist"]) else { return nil }
        hist.append(["d": day, "n": Double(count(doc))])
        if hist.count > 12 { hist.removeFirst(hist.count - 12) }
        rem["hist"] = hist
        out["gasRem"] = rem
        return out
    }

    /// «لسه شغالة»: quiet until the next round number.
    static func snoozed(_ raw: [String: Any], doc: BattalionData) -> [String: Any] {
        var out = raw
        var rem = out["gasRem"] as? [String: Any] ?? [:]
        let s = state(doc)
        rem["snooze"] = Double(next(s.n, s.t2))
        out["gasRem"] = rem
        return out
    }

    /// The figure the document wrote, or nil when it wrote nothing this build can read (item 264).
    /// The one reader, the same one a box uses: a reminder stamped with text that is not a figure is
    /// not «stamped at zero», it is a reminder with no readable stamp.
    private static func figure(_ v: Any?) -> Double? {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let s = v as? String { return NumberField.read(s).value }
        return nil
    }
}
