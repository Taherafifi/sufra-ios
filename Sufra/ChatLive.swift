import Foundation

/// الشات بيفتح ويفضل ساكت: اللي بيكتب وقراءة الرسايل بيتحدّثوا كل ٤ ثواني، بس السطور نفسها
/// مابتنزلش تاني. يعني رسالة جديدة من حد تاني مش بتظهر غير لما تقفل الشات وتفتحه من الأول (١٧٥).
///
/// هنا بس الحساب: اللي وصل جديد، وإزاي يتلم على اللي عندنا من غير تكرار ومن غير ما السطر
/// اللي اتشال عند حد تاني يفضل قاعد.
enum ChatLive {

    /// آخر رقم سطر عندنا. القراءة الجديدة بتبدأ من بعده.
    static func newest(_ messages: [ChatMessage]) -> Double {
        messages.map { $0.id }.max() ?? 0
    }

    /// اللي في الجاي ولسه مش عندنا، بالأقدم الأول.
    static func fresh(_ loaded: [ChatMessage], _ incoming: [ChatMessage]) -> [ChatMessage] {
        let known = Set(loaded.map { $0.id })
        return incoming.filter { !known.contains($0.id) }.sorted { $0.id < $1.id }
    }

    /// اللي عندنا + الجاي، سطر واحد لكل رقم، بالأقدم الأول، وآخر نافذة بس.
    ///
    /// السطر اللي جاي بيغلب اللي عندنا بنفس الرقم: لو اتعدّل أو اتشال من حد تاني، النسخة
    /// الجديدة هي الصح.
    static func merge(_ loaded: [ChatMessage], _ incoming: [ChatMessage],
                      cap: Int = 150) -> [ChatMessage] {
        var byID: [Double: ChatMessage] = [:]
        for m in loaded { byID[m.id] = m }
        for m in incoming { byID[m.id] = m }
        let sorted = byID.values.sorted { $0.id < $1.id }
        return sorted.count > cap ? Array(sorted.suffix(cap)) : sorted
    }
}
