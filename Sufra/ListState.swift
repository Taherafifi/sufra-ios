import Foundation

/// ١٤٦ — إمتى الشاشة تقول «بيحمّل» بدل «مفيش». التحميل بيكسب بس لما القايمة فاضية فعلاً، عشان
/// تحديث شاشة فيها بيانات ما يقلبهاش على سطر تحميل.
///
/// في ملف Foundation لوحده (مش مع `LoadingRow` في `Components.swift`): القرار ده منطق، والبوابة
/// المحلية بتفحص المنطق بالـtypecheck وتشغّل تستّه؛ الشكل بيفضل في ملف الواجهة.
enum ListState {
    static func showsLoading(isLoading: Bool, isEmpty: Bool) -> Bool { isLoading && isEmpty }
}
