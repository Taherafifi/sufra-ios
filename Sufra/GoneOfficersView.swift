import SwiftUI

/// اللي مشيوا وعليهم رصيد مسجّل: سطور قديمة جاية من الويب في `offGone`، وكانت بتتحسب في إجمالي
/// الميس ومحدش بيعرضها. الرقم اللي بيدخل التقفيل من غير شاشة هو رقم مالوش صاحب في عين اللي
/// بيقرا — الشاشة دي بتفتحه.
///
/// كل السطور بتتعرض: **مفيش فلترة ومفيش إخفاء**. السطر اللي مالوش اسم بيتقال عليه كده صريح
/// بدل ما يتشال، والسطر اللي نوعه مش داخل في الإجمالي بيتقال عليه كمان — عشان اللي بيعدّ
/// الأرقام يعرف مين داخل ومين لأ.
struct GoneOfficersView: View {
    @EnvironmentObject var model: AppModel

    private struct Row: Identifiable {
        let id: Int
        /// فاضي لما السطر القديم ما كتبش اسم — بيتعرض «بلا اسم»
        let name: String
        let amount: Double
        let kind: String
        let per: Double
        /// داخل في `BalanceEngine.departedOwed`؟ الإجمالي بيعد نوع `debt` بس
        let counted: Bool
    }

    private var rows: [Row] {
        model.rows("offGone").enumerated().map { index, raw in
            let kind = (raw["how"] as? String) ?? ""
            let who = (raw["who"] as? String) ?? (raw["name"] as? String) ?? ""
            let amount = (raw["a"] as? Double) ?? 0
            let per = (raw["per"] as? Double) ?? (raw["p"] as? Double) ?? 0
            return Row(id: index, name: who, amount: amount, kind: kind, per: per,
                       counted: kind == "debt")
        }
    }

    /// نفس الرقم اللي التقفيل بيقراه — مش حساب تاني.
    private var counted: Double { BalanceEngine.departedOwed(model.doc) }

    var body: some View {
        ScreenList("gone.root") {
            KitSection("داخل في إجمالي الميس") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("اللي على ضابط مشي: " + NumberText.plain(counted) + " جنيه")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.terra)
                    Text("الرقم ده هو نفسه اللي في التقفيل باسم «اللي على ضابط مشي (دين مسجّل عليه)». السطور اللي تحت هي اللي بتعمله — مفيش رقم هنا برّه الحساب.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
            }

            KitSection("السجل (\(rows.count))") {
                if rows.isEmpty {
                    Text("مفيش سجل لضابط مشي برصيد.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(rows) { row in
                        line(row)
                    }
                }
            }

            KitSection {
                Text("السطور دي للقراءة بس: مش بتتعدّل ومش بتتمسح من هنا، ومفيش تصفية بتتعمل عليها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("مشيوا وعليهم رصيد")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func line(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if row.name.isEmpty {
                    Text("بلا اسم")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.red.opacity(0.12))
                        .clipShape(Capsule())
                } else {
                    Text(row.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.label)
                }
                Spacer()
                Text(NumberText.plain(row.amount) + " جنيه")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(row.amount > 0 ? Theme.red : Theme.green)
            }
            Text(kindLabel(row.kind) + " · الفترة " + NumberText.plain(row.per))
                .font(.system(size: 11)).foregroundColor(Theme.muted)
            if !row.counted {
                Text("مش داخل في الإجمالي: نوعه مش دين مسجّل")
                    .font(.system(size: 11)).foregroundColor(Theme.terra)
            }
        }
        .listRowBackground(Theme.card)
    }

    private func kindLabel(_ kind: String) -> String {
        switch kind {
        case "debt": return "دين عليه"
        case "": return "نوع مش مسجّل"
        default: return "نوع: " + kind
        }
    }
}
