import Foundation

/// What the two boxes on اقتراح mean, read by the one reader (items 44، 264). The screen is a
/// preview, so a box that holds something that is not a figure previews one man and one day: the
/// zero the old reader answered with would have previewed nothing at all, and silently.
enum SuggestRules {
    static func people(_ text: String) -> Int {
        guard let n = NumberField.read(text).value else { return 1 }
        return max(1, Int(n))
    }

    static func days(_ text: String) -> Int {
        guard let n = NumberField.read(text).value else { return 1 }
        return max(1, min(31, Int(n)))
    }
}
