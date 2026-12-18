import Foundation

/// تغيير إيميل الدخول: اللي بيحصل للجلسة بعده.
enum EmailChange {

    /// الجلسة اللي ما عاشتش التغيير مش جلسة: ما تتخزنش، وما تتكتبش في الكيتشين. الميتة اللي بتفضل
    /// هناك بتفشل في كل نداء بعدها لحد ما تتمسح.
    enum SessionAfter: Equatable {
        case keep
        case clear
    }

    static func sessionAfter(alive: Bool) -> SessionAfter {
        alive ? .keep : .clear
    }
}
