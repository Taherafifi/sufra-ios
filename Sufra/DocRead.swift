import Foundation

/// Reading the document without losing what it holds (items 77ب، 77ج، 113).
///
/// Two silent losses are closed here. A row that is not an object made `as? [[String: Any]] ?? []`
/// fail on the whole array, so the next write put the one row it carried in place of every row that
/// was already there. A row that does not decode made `try? … ?? []` empty the whole array, so the
/// account read zero while the raw document still held the money. Nothing is dropped quietly now:
/// every entry that cannot be read is counted, and that count is what the screens warn with.

/// A named array inside the raw document, read one row at a time.
enum DocRows {
    /// The rows, and how many entries were not rows at all.
    static func read(_ any: Any?) -> (rows: [[String: Any]], rejected: Int) {
        guard let any else { return ([], 0) }
        guard let array = any as? [Any] else { return ([], 1) }
        var rows: [[String: Any]] = []
        var rejected = 0
        for entry in array {
            if let row = entry as? [String: Any] { rows.append(row) } else { rejected += 1 }
        }
        return (rows, rejected)
    }

    static func read(_ doc: [String: Any], _ key: String) -> (rows: [[String: Any]], rejected: Int) {
        read(doc[key])
    }

    /// What a writer may replace. nil when the array holds anything that is not a row: a writer
    /// that cannot read the whole array must not overwrite the part it could not read.
    static func writable(_ any: Any?) -> [[String: Any]]? {
        let read = read(any)
        return read.rejected == 0 ? read.rows : nil
    }

    static func writable(_ doc: [String: Any], _ key: String) -> [[String: Any]]? {
        writable(doc[key])
    }
}

/// One entry in the document that could not be read (item 113), named so a screen can show it.
///
/// A count on its own is a warning nobody can act on: the man has to see which list, and where in
/// it, before he can do anything about the row.
struct RejectedEntry: Equatable {
    /// the array or map in the document: "buys", "cl", "mst" …
    let key: String
    /// where it sits, ready to read: «السطر 3» or «المفتاح «rice»»
    let position: String

    /// The Arabic name of the thing that holds the rows, so the list reads like the app does.
    var label: String {
        switch key {
        case "ost": return "رصيد البداية — بضاعة"
        case "buys": return "المشتريات"
        case "used": return "المستهلك"
        case "waste": return "الهالك"
        case "meals": return "الوجبات"
        case "pays": return "المدفوعات"
        case "sp": return "المصروف"
        case "cl": return "العهدة"
        case "officers": return "الضباط"
        case "deps": return "الإيداعات"
        case "offGone": return "الضباط اللي مشيوا"
        case "short": return "العجز"
        case "days": return "اليوميات"
        case "settle": return "التسويات"
        case "odebt": return "ديون الموردين"
        case "odue": return "مستحقات الضباط"
        case "ogas": return "الغاز القديم"
        case "gasCylinders": return "أنابيب الغاز"
        case "iss": return "الصرف"
        case "leaves": return "الأجازات"
        case "hand": return "التسليمات"
        case "log": return "السجل"
        case "att": return "الحضور المتوقع"
        case "mst": return "المخزون المتنوع"
        default: return key
        }
    }
}

/// A codable array that keeps the rows it can read and counts the rest.
struct LossyArray<T: Decodable>: Decodable {
    var items: [T] = []
    var rejected = 0
    /// where the entries that could not be read sit, from zero, so a screen can name them (item 113)
    var rejectedAt: [Int] = []

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var index = 0
        while !c.isAtEnd {
            let before = c.currentIndex
            if let item = try? c.decode(T.self) {
                items.append(item)
            } else {
                rejected += 1
                rejectedAt.append(index)
                // a decode that failed without moving the cursor would spin on the same entry
                if c.currentIndex == before { _ = try? c.decode(Skip.self) }
            }
            index += 1
        }
    }

    /// One entry thrown away so the container moves on.
    private struct Skip: Decodable { init(from decoder: Decoder) throws {} }

    /// The rows of one key, and how many entries it could not read.
    static func read<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> (items: [T], rejected: Int, rejectedAt: [Int]) {
        let read = try? c.decodeIfPresent(LossyArray<T>.self, forKey: key)
        return (read?.items ?? [], read?.rejected ?? 0, read?.rejectedAt ?? [])
    }
}

/// `{ "rice": {…}, "oil": "oops" }` — a map whose values are records, read entry by entry.
///
/// The same loss as the arrays, one level up: `try? c.decodeIfPresent([String: MiscStock].self …)`
/// threw on a single entry and the `?? [:]` after it made the map empty, so the stock read zero
/// over a document that still held it (item 77ج). An entry that does not read costs its own entry
/// and is counted; the rest of the map stands.
struct LossyRecords<T: Decodable>: Decodable {
    var items: [String: T] = [:]
    var rejected = 0
    /// the keys whose entries could not be read, so a screen can name them (item 113)
    var rejectedAt: [String] = []

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: LooseKey.self)
        for key in c.allKeys {
            if let value = try? c.decode(T.self, forKey: key) {
                items[key.stringValue] = value
            } else {
                rejected += 1
                rejectedAt.append(key.stringValue)
            }
        }
    }

    static func read<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> (items: [String: T], rejected: Int, rejectedAt: [String]) {
        let read = try? c.decodeIfPresent(LossyRecords<T>.self, forKey: key)
        return (read?.items ?? [:], read?.rejected ?? 0, read?.rejectedAt ?? [])
    }
}

/// A key the document chose, so a map of figures can be walked key by key.
struct LooseKey: CodingKey {
    var stringValue: String
    var intValue: Int?
    init(stringValue: String) { self.stringValue = stringValue; self.intValue = nil }
    init?(intValue: Int) { self.intValue = intValue; self.stringValue = String(intValue) }
}

/// `{ "محمود": 40, "سيد": "12" }` — a map of figures where one entry is text.
struct LooseMap: Decodable {
    var values: [String: Double] = [:]
    var rejected = 0

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: LooseKey.self)
        for key in c.allKeys {
            if let n = (try? c.decodeIfPresent(Double.self, forKey: key)) ?? nil {
                values[key.stringValue] = n
            } else if let s = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil {
                // a figure written as text goes through the one reader (item 264). An entry that is
                // not a figure is counted as rejected and gets no figure at all: the zero the old
                // reader put there was invented, and item 113 is where he sees the entry named.
                switch NumberField.read(s) {
                case .number(let n):
                    values[key.stringValue] = n
                case .blank:
                    // the document wrote nothing under this key. The map is keyed by item, so the
                    // item stays with a figure of nothing rather than disappearing from the screen.
                    values[key.stringValue] = 0
                case .unreadable:
                    rejected += 1
                }
            } else {
                rejected += 1
            }
        }
    }
}

/// The same for a map of flags.
struct LooseFlags: Decodable {
    var values: [String: Bool] = [:]
    var rejected = 0

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: LooseKey.self)
        for key in c.allKeys {
            if let b = (try? c.decodeIfPresent(Bool.self, forKey: key)) ?? nil {
                values[key.stringValue] = b
            } else if let n = (try? c.decodeIfPresent(Double.self, forKey: key)) ?? nil {
                values[key.stringValue] = n != 0
            } else if let s = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil {
                values[key.stringValue] = Loose.truth(s)
            } else {
                rejected += 1
            }
        }
    }
}

/// Figures and flags the way the document actually writes them: a figure can arrive as text, a flag
/// as 1/0 or "true" (item 77ج). Every reader here is total — a value it cannot read gives the zero
/// the old `?? 0` gave, never a thrown decode that empties the row around it.
enum Loose {
    static func double<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> Double {
        optionalDouble(c, key) ?? 0
    }

    /// The figure the field holds, or nil when it holds nothing this build can read (item 264).
    ///
    /// A figure written as text goes through the one reader, so `1.234,5` is refused here as it is
    /// refused in a box, and text that is not a figure is **absent**, not zero: the old
    /// `parseNumber` answer invented a zero the document never carried, and the screens then showed
    /// a figure nobody wrote.
    static func optionalDouble<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> Double? {
        if let n = (try? c.decodeIfPresent(Double.self, forKey: key)) ?? nil { return n }
        if let n = (try? c.decodeIfPresent(Int.self, forKey: key)) ?? nil { return Double(n) }
        if let s = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil {
            return NumberField.read(s).value
        }
        return nil
    }

    static func flag<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> Bool {
        if let b = (try? c.decodeIfPresent(Bool.self, forKey: key)) ?? nil { return b }
        if let n = (try? c.decodeIfPresent(Double.self, forKey: key)) ?? nil { return n != 0 }
        if let s = (try? c.decodeIfPresent(String.self, forKey: key)) ?? nil { return truth(s) }
        return false
    }

    static func map<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> [String: Double] {
        (try? c.decodeIfPresent(LooseMap.self, forKey: key))?.values ?? [:]
    }

    static func flags<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> [String: Bool] {
        (try? c.decodeIfPresent(LooseFlags.self, forKey: key))?.values ?? [:]
    }

    static func truth(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t == "1" || t == "true" || t == "yes" || t == "صح"
    }
}
