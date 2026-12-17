import SwiftUI

/// الدليل: the screens and the rules explained, searchable, and offline like the web app.
struct GuideView: View {
    @State private var search = ""

    private struct Entry: Identifiable {
        let id: String
        let title: String
        let body: String
    }

    private let entries: [Entry] = [
        Entry(id: "meal", title: "نصيب الفرد في الوجبة",
              body: "تكلفة الأكل ÷ كل اللي أكل، ضباط وضيوف. الغاز مش داخل في نصيب الفرد: الغاز بيتحمّل على الوجبة اللي استخدمته، وبعدها على اللي أكلوها."),
        Entry(id: "sub", title: "الوجبة المدعومة",
              body: "نصيب كل ضابط فيها صفر، وتكلفتها بتتوزع على الضباط كنصيب مدعوم، وأكلها بيفضل محسوب مصروف."),
        Entry(id: "misc", title: "النثريات",
              body: "بتتوزع بالتساوي على كل الضباط على الكشف، مش بعدد وجبات اللي أكل. سعر الوجبة من النثريات رقم بيوصف الشهر بس. الغاز مش من النثريات: بيتحمّل على الوجبات اللي استخدمته."),
        Entry(id: "custody", title: "عهدة",
              body: "فلوس استلمها مسؤول ولسه في إيده. بتظهر في الميزان كأصل، وبتنقص لما يرجعها أو يصرف منها."),
        Entry(id: "close", title: "قفل اليوم",
              body: "بتعدّ الخزنة، والفرق بين العدّ والمتوقع لازم يتوزع قبل ما تقفل. الفرق الصغير بيتوزع بالتساوي وبيتدوّر على الضباط."),
        Entry(id: "month", title: "قفل الشهر",
              body: "جرد ونثريات وغاز وعدّ ومراجعة وكشوف ونسخة، وبعدها القفل بيرحّل الأرصدة للشهر الجديد."),
        Entry(id: "simple", title: "الوضع المبسّط",
              body: "من الإعدادات ← طريقة العرض. بيخلي الأساسي بس ظاهر: الرئيسية والوجبات والمشتريات والمزيد، وجوّه المزيد الحساب والتحصيل والإعدادات. الاختيار بيتخزن على الموبايل ده ومش بيوصل للكتيبة."),
        Entry(id: "tour", title: "الجولة السريعة",
              body: "خمس خطوات لأول أسبوع: ضيف الضباط، سجّل المشتريات، سجّل وجبة، حصّل الفلوس، اقفل الشهر. بتظهر مرة واحدة في الرئيسية، وتقدر ترجعها من الدليل."),
        Entry(id: "remind", title: "التنبيهات",
              body: "تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول، ومفيش حاجة بتيجي من السيرفر."),
        Entry(id: "gas", title: "الغاز",
              body: "مصدر واحد: أنبوبة المشتريات. التوزيع على الوجبات بيتم من شاشة الغاز، وهي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل."),
        Entry(id: "debt", title: "آجل",
              body: "شراء مش مدفوع كامل بيبقى دين على المورد، ومش بيخرج من الخزنة غير المدفوع."),
        Entry(id: "trash", title: "السلة",
              body: "أي حاجة بتتمسح بتفضل 30 يوم وترجع منها، وبعد كده بتتشال."),
        Entry(id: "audit", title: "مراجعة الأرقام",
              body: "البرنامج بيراجع أرقامه بنفسه. أي اختلاف بيظهر بالبند والفرق، ومفيش كتابة من الشاشة دي.")
    ]

    private var shown: [Entry] {
        guard !search.trimmingCharacters(in: .whitespaces).isEmpty else { return entries }
        let needle = search.trimmingCharacters(in: .whitespaces)
        return entries.filter { $0.title.contains(needle) || $0.body.contains(needle) }
    }

    var body: some View {
        ScreenList("guide.root") {
            Section {
                NavigationLink {
                    TourView()
                } label: {
                    Text("جولة سريعة").font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("خمس خطوات لأول أسبوع، وكل خطوة بتفتح الشاشة اللي بتتكلم عنها. تقدر تمشيها تاني من هنا في أي وقت.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("جولة سريعة")
            }

            Section {
                FieldRow(label: "بحث", text: $search, placeholder: "اكتب كلمة: آجل، عهدة، قفل...")
                    .listRowBackground(Theme.card)
            }
            Section {
                if shown.isEmpty {
                    Text("مفيش نتائج.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(shown) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.title).font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text(entry.body).font(.system(size: 12)).foregroundColor(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الشاشات والقواعد")
            }
        }
        .navigationTitle("الدليل")
        .navigationBarTitleDisplayMode(.inline)
    }
}
