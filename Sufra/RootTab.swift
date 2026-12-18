import Foundation

/// Which tab is showing.
enum RootTab: Hashable {
    case home, purchases, meals, stock, more
}

/// Which tab to stand on once a tab is gone.
///
/// طريقة العرض المبسّطة بتشيل تاب المخزون من الشريط، والاختيار بيفضل عليه: الشريط مابيبانش عليه حاجة
/// مفتوحة، والشاشة اللي وراه بقت شاشة مالهاش باب تاني يوصله منها (١٤٧). القاعدة هنا، والرئيسية هي
/// اللي بيتوقف عليها لما اللي هو واقف عليه يتشال.
enum TabChoice {

    static func afterHiding(_ hidden: RootTab, from current: RootTab) -> RootTab {
        current == hidden ? .home : current
    }
}
