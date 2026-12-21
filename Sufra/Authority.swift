import Foundation

/// قواعد السلطة في الكتيبة، في مكان واحد.
///
/// قبل كده كانت متناثرة على تلات إجابات لنفس السؤال: `MembersView` بيسأل `role != "officer"`،
/// و`ChatEngine` بيسأل `role == "owner" || role == "deputy"`، و`AccountDeletion` بيسأل
/// `role == "owner"` بس. الأولى بتعدّي أي دور مش معروف كمسؤول، والتالتة مش بتشوف النائب خالص.
///
/// القاعدة اللي هنا: النائب بيفصل زي صاحب الكتيبة، ما عدا صاحب الكتيبة — ما يتفصلش، ما يتشالش
/// من الكتيبة، ودوره ما يتخفّضش — وما عدا نائب تاني: **نائب ما يفصلش نائب** (قرار طاهر
/// ٢٠٢٦-١٢-٢١). الحمايتين في نفس الحارس، مش في الواجهة.
///
/// **مفيش هنا قاعدة على حذف الحساب.** بند «آخر مسؤول» اتوقف بقرار ٢٠٢٦-١٢-١٩: القاعدة عند طاهر إن
/// مفيش مسح قبل **تسليم ناجح**، والتسليم هو اللي بينقل المسؤولية — مش تعيين نائب. والحاجة دي بتتحل
/// على السيرفر (نقل الدور بحارسه) مش في الملف ده.
enum Authority {

    static let owner = "owner"
    static let deputy = "deputy"
    static let officer = "officer"

    /// المسؤولين: صاحب الكتيبة ونائبه. أي دور تاني — أو دور لسه ما اتقراش — مش مسؤول.
    static let managers: Set<String> = [owner, deputy]

    static func isOwner(_ role: String?) -> Bool { role == owner }
    static func isManager(_ role: String?) -> Bool { managers.contains(role ?? "") }

    /// الحساب المفصول ما يفتحش شاشات الكتيبة، حتى لو دوره لسه مكتوب مسؤول. أي حاجة غير
    /// `discharged` — بما فيهم قيمة لسه ما وصلتش — بتتعامل كـ`active`، زي `coalesce(status,'active')`
    /// على السيرفر بالحرف.
    static func isDischarged(_ status: String?) -> Bool { status == "discharged" }

    static let notManager = "الحاجة دي بتتعمل من صاحب الكتيبة أو نائبه."
    static let ownerUntouchable = "صاحب الكتيبة مايتفصلش، ومايتشالش من الكتيبة، ودوره مايتخفّضش."

    /// نائب قدامه نائب تاني: ممنوع، زي حماية صاحب الكتيبة بالظبط. الحماية دي على الهدف، مش على
    /// الفاعل — فأي نائب، بما فيهم هو نفسه، ما يتفصلش من نائب. فصل النواب لصاحب الكتيبة.
    static let deputyUntouchable = "النائب ما يفصلش نائب. فصل النواب لصاحب الكتيبة."

    /// الرفض الوحيد لمسّ صاحب الكتيبة أو نائب تاني، في مكان واحد. التلات دوال اللي تحت بيسألوه،
    /// فالفصل والتخفيض والإخراج من الكتيبة ما يقدروش يتفرّقوا في القواعد مع الوقت.
    ///
    /// الترتيب مقصود: صاحب الكتيبة الأول (لأنه أهم رفض)، وبعده النائب. الحماية على **الهدف**:
    /// `actor == target` برضه بيمر من هنا، فنائب ما يفصلش نفسه كمان — نفس اللي اتقرر لصاحب
    /// الكتيبة على نفسه (سؤال مفتوح رقم ١ في `docs/scenarios/2026-12-19_deputy-and-last-manager.md`).
    private static func touchProblem(actor: String?, target: String?) -> String? {
        guard isManager(actor) else { return notManager }
        if isOwner(target) { return ownerUntouchable }
        if actor == deputy && target == deputy { return deputyUntouchable }
        return nil
    }

    /// فصل عضو من الكتيبة.
    static func dischargeProblem(actor: String?, target: String?) -> String? {
        touchProblem(actor: actor, target: target)
    }

    /// إخراج عضو من الكتيبة من غير ما يتفصل حسابه.
    static func removeFromBattalionProblem(actor: String?, target: String?) -> String? {
        touchProblem(actor: actor, target: target)
    }

    /// تخفيض دور عضو (مثلاً نائب بقى ضابط).
    static func demoteProblem(actor: String?, target: String?) -> String? {
        touchProblem(actor: actor, target: target)
    }
}
