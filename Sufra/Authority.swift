import Foundation

/// قواعد السلطة في الكتيبة، في مكان واحد.
///
/// قبل كده كانت متناثرة على تلات إجابات لنفس السؤال: `MembersView` بيسأل `role != "officer"`،
/// و`ChatEngine` بيسأل `role == "owner" || role == "deputy"`، و`AccountDeletion` بيسأل
/// `role == "owner"` بس. الأولى بتعدّي أي دور مش معروف كمسؤول، والتالتة مش بتشوف النائب خالص.
///
/// القاعدتين اللي هنا:
///   ١) النائب بيفصل زي صاحب الكتيبة، ما عدا صاحب الكتيبة: ما يتفصلش، ما يتشالش من الكتيبة،
///      ودوره ما يتخفّضش.
///   ٢) آخر مسؤول في الكتيبة ما يمسحش حسابه قبل ما يعيّن مسؤول تاني.
enum Authority {

    static let owner = "owner"
    static let deputy = "deputy"
    static let officer = "officer"

    /// المسؤولين: صاحب الكتيبة ونائبه. أي دور تاني — أو دور لسه ما اتقراش — مش مسؤول.
    static let managers: Set<String> = [owner, deputy]

    static func isOwner(_ role: String?) -> Bool { role == owner }
    static func isManager(_ role: String?) -> Bool { managers.contains(role ?? "") }

    static let notManager = "الحاجة دي بتتعمل من صاحب الكتيبة أو نائبه."
    static let ownerUntouchable = "صاحب الكتيبة مايتفصلش، ومايتشالش من الكتيبة، ودوره مايتخفّضش."

    /// الرفض الوحيد لمسّ صاحب الكتيبة، في مكان واحد. التلات دوال اللي تحت بيسألوه، فالفصل
    /// والتخفيض والإخراج من الكتيبة ما يقدروش يتفرّقوا في القواعد مع الوقت.
    private static func ownerTouchProblem(actor: String?, target: String?) -> String? {
        guard isManager(actor) else { return notManager }
        if isOwner(target) { return ownerUntouchable }
        return nil
    }

    /// فصل عضو من الكتيبة.
    static func dischargeProblem(actor: String?, target: String?) -> String? {
        ownerTouchProblem(actor: actor, target: target)
    }

    /// إخراج عضو من الكتيبة من غير ما يتفصل حسابه.
    static func removeFromBattalionProblem(actor: String?, target: String?) -> String? {
        ownerTouchProblem(actor: actor, target: target)
    }

    /// تخفيض دور عضو (مثلاً نائب بقى ضابط).
    static func demoteProblem(actor: String?, target: String?) -> String? {
        ownerTouchProblem(actor: actor, target: target)
    }

    static let lastManagerRefusal =
        "أنت آخر مسؤول في الكتيبة. عيّن نائب أو مسؤول تاني الأول، وبعدها اقدر تحذف حسابك."

    /// سبب رفض حذف الحساب، أو nil لو مسموح.
    ///
    /// الضابط مش مسؤول، فمفيش حاجة بتمسكه. والعدد لو لسه ما اتقراش (nil) ما بيمنعش هنا: السيرفر
    /// بيرفض بكوده، والتطبيق بيترجمه. الفرق عن الأول إن الشرط بقى على المسؤولين مش على الأعضاء:
    /// كتيبة فيها صاحب ونائب، أي واحد فيهم يقدر يمشي.
    static func accountDeletionProblem(role: String?, managersInBattalion: Int?) -> String? {
        guard isManager(role) else { return nil }
        guard let count = managersInBattalion else { return nil }
        return count > 1 ? nil : lastManagerRefusal
    }
}
