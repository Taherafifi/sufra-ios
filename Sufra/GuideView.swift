import SwiftUI

/// الدليل: الشاشات والقواعد مشروحة، بتتبحث، وبتشتغل من غير نت زي الويب.
///
/// كل مدخل كان نص وبس: تقرا عن قفل الشهر وتفتكر هو فين وتروح تدوّر عليه. المدخل اللي ليه
/// شاشة في المزيد بقى بيفتحها، واللي مكانه في تاب بيقول اسم التاب. وخانة البحث قعدت فوق
/// الليستة بدل ما تنزل معاها، والبحث بيقول لقى كام مدخل.
struct GuideView: View {
    @State private var search = ""

    struct Entry: Identifiable {
        let id: String
        let title: String
        let body: String
        /// الشاشة اللي المدخل بيتكلم عنها، لو ليها مدخل في المزيد
        let route: MoreRoute?
        /// لو مالهاش مدخل في المزيد: مكانها بكلام المستخدم
        let place: String?

        init(id: String, title: String, body: String, route: MoreRoute? = nil, place: String? = nil) {
            self.id = id
            self.title = title
            self.body = body
            self.route = route
            self.place = place
        }
    }

    static let entries: [Entry] = [
        Entry(id: "meal", title: "نصيب الفرد في الوجبة",
              body: "تكلفة الأكل ÷ كل اللي أكل، ضباط وضيوف. الغاز مش داخل في نصيب الفرد: الغاز بيتحمّل على الوجبة اللي استخدمته، وبعدها على اللي أكلوها.",
              place: "تبويب الوجبات"),
        Entry(id: "sub", title: "الوجبة المدعومة",
              body: "نصيب كل ضابط فيها صفر، وتكلفتها بتتوزع على الضباط كنصيب مدعوم، وأكلها بيفضل محسوب مصروف.",
              place: "تبويب الوجبات"),
        Entry(id: "misc", title: "النثريات",
              body: "بتتوزع بالتساوي على كل الضباط على الكشف، مش بعدد وجبات اللي أكل. سعر الوجبة من النثريات رقم بيوصف الشهر بس. الغاز مش من النثريات: بيتحمّل على الوجبات اللي استخدمته.",
              route: .misc),
        Entry(id: "custody", title: "عهدة",
              body: "فلوس استلمها مسؤول ولسه في إيده. بتظهر في الميزان كأصل، وبتنقص لما يرجعها أو يصرف منها.",
              route: .custody),
        Entry(id: "close", title: "قفل اليوم",
              body: "بتعدّ الخزنة، والفرق بين العدّ والمتوقع لازم يتوزع قبل ما تقفل. الفرق الصغير بيتوزع بالتساوي وبيتدوّر على الضباط.",
              place: "الرئيسية"),
        Entry(id: "month", title: "قفل الشهر",
              body: "جرد ونثريات وغاز وعدّ ومراجعة وكشوف ونسخة، وبعدها القفل بيرحّل الأرصدة للشهر الجديد.",
              route: .monthClose),
        Entry(id: "simple", title: "الوضع المبسّط",
              body: "من الإعدادات ← طريقة العرض. بيخلي الأساسي بس ظاهر: الرئيسية والوجبات والمشتريات والمزيد، وجوّه المزيد الحساب والتحصيل والإعدادات. الاختيار بيتخزن على الموبايل ده ومش بيوصل للكتيبة.",
              route: .settings),
        Entry(id: "tour", title: "الجولة السريعة",
              body: "خمس خطوات لأول أسبوع: ضيف الضباط، سجّل المشتريات، سجّل وجبة، حصّل الفلوس، اقفل الشهر. بتظهر مرة واحدة في الرئيسية، وتقدر ترجعها من الدليل.",
              place: "فوق في نفس الشاشة"),
        Entry(id: "remind", title: "التنبيهات",
              body: "تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول، ومفيش حاجة بتيجي من السيرفر.",
              route: .settings),
        Entry(id: "gas", title: "الغاز",
              body: "مصدر واحد: أنبوبة المشتريات. التوزيع على الوجبات بيتم من شاشة الغاز، وهي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل.",
              route: .misc),
        Entry(id: "debt", title: "آجل",
              body: "شراء مش مدفوع كامل بيبقى دين على المورد، ومش بيخرج من الخزنة غير المدفوع.",
              route: .suppliers),
        Entry(id: "trash", title: "السلة",
              body: "أي حاجة بتتمسح بتفضل 30 يوم وترجع منها، وبعد كده بتتشال.",
              place: "الرئيسية ← السلة"),
        Entry(id: "audit", title: "مراجعة الأرقام",
              body: "البرنامج بيراجع أرقامه بنفسه. أي اختلاف بيظهر بالبند والفرق، ومفيش كتابة من الشاشة دي.",
              route: .audit)
    ]

    /// المداخل اللي بتطابق البحث: العنوان أو النص، بعد تطبيع العربي (`ArabicText`)،
    /// فـ«اجل» بتلاقي «آجل» و«قفله» بتلاقي «قفلة». البحث الفاضي بيرجّع الكل.
    static func matches(_ query: String, in entries: [Entry] = GuideView.entries) -> [Entry] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return entries }
        return entries.filter { ArabicText.contains($0.title, needle) || ArabicText.contains($0.body, needle) }
    }

    private var trimmed: String { search.trimmingCharacters(in: .whitespaces) }
    private var shown: [Entry] { GuideView.matches(search) }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            ScreenList("guide.root") {
                if trimmed.isEmpty {
                    KitSection("جولة سريعة") {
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
                    }
                }

                KitSection(trimmed.isEmpty ? "الشاشات والقواعد" : "نتايج البحث (\(shown.count))") {
                    if shown.isEmpty {
                        Text("مفيش نتائج.").font(.system(size: 13)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    } else {
                        ForEach(shown) { entry in
                            entryRow(entry)
                        }
                    }
                }
            }
        }
        .background(Theme.bg)
        .navigationTitle("الدليل")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// خانة البحث مثبتة فوق الليستة: مش بتنزل معاها، وليها مسح سريع.
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            TextField("اكتب كلمة: آجل، عهدة، قفل...", text: $search)
                .font(.system(size: 14))
                .foregroundColor(Theme.label)
                .accessibilityIdentifier("guide.search")
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("guide.search.clear")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Capsule().fill(Theme.card2))
        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.bg)
    }

    /// المدخل: العنوان والنص، وتحته الشاشة اللي بيفتحها أو مكانها. المدخل اللي ليه شاشة
    /// بيتداس ويفتحها، عشان الدليل ما يبقاش نص وبس.
    @ViewBuilder
    private func entryRow(_ entry: Entry) -> some View {
        if let route = entry.route {
            NavigationLink(value: route) {
                entryText(entry)
            }
            .listRowBackground(Theme.card)
        } else {
            entryText(entry)
                .listRowBackground(Theme.card)
        }
    }

    private func entryText(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title).font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.label)
            Text(entry.body).font(.system(size: 12)).foregroundColor(Theme.muted)
            if let place = entry.place {
                Text("مكانها: " + place)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.terra)
            }
        }
    }
}
