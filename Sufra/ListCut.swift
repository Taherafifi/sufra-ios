import Foundation

/// القوايم اللي بتتقص: السطر اللي بيقول إن اللي على الشاشة مش الكل.
///
/// الشاشة كانت بتعرض آخر ١٢ وجبة وأول ١٠ أيام من غير ما تقول إن فيه غيرهم، فاللي بيبص
/// بيحسب اللي شايفه هو الكل. السطر هنا بيتولد مرة واحدة عشان الاتنين يقولوا نفس الكلام.
enum ListCut {

    enum Side {
        /// آخر الصفوف (الأحدث)
        case last
        /// أول الصفوف (الأقدم)
        case first

        var word: String {
            switch self {
            case .last: return "آخر"
            case .first: return "أول"
            }
        }
    }

    /// «بتبان آخر ١٢ وجبة من ٤٠». بيرجع nil لما مفيش قص، عشان الشاشة ماتقولش سطر زيادة.
    static func line(shown: Int, total: Int, side: Side, unit: String) -> String? {
        guard total > shown else { return nil }
        return "بتبان \(side.word) \(shown) \(unit) من \(total)"
    }
}
