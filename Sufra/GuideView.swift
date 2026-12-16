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
              body: "تكلفة الأكل ÷ كل اللي أكل، ضباط وضيوف. الغاز بيتحسب لوحده على الضباط، ومش داخل في نصيب الفرد."),
        Entry(id: "sub", title: "الوجبة المدعومة",
              body: "نصيب كل ضابط فيها صفر، وتكلفتها بتتوزع على الضباط كنصيب مدعوم، وأكلها بيفضل محسوب مصروف."),
        Entry(id: "misc", title: "النثريات والغاز",
              body: "بتتوزع بالتساوي على كل الضباط على الكشف، مش بعدد وجبات اللي أكل. سعر الوجبة من النثريات رقم بيوصف الشهر بس."),
        Entry(id: "custody", title: "عهدة",
              body: "فلوس استلمها مسؤول ولسه في إيده. بتظهر في الميزان كأصل، وبتنقص لما يرجعها أو يصرف منها."),
        Entry(id: "close", title: "قفل اليوم",
              body: "بتعدّ الخزنة، والفرق بين العدّ والمتوقع لازم يتوزع قبل ما تقفل. الفرق الصغير بيتوزع بالتساوي وبيتدوّر على الضباط."),
        Entry(id: "month", title: "قفل الشهر",
              body: "جرد ونثريات وغاز وعدّ ومراجعة وكشوف ونسخة، وبعدها القفل بيرحّل الأرصدة للشهر الجديد."),
        Entry(id: "gas", title: "الغاز",
              body: "مصدر واحد: أنبوبة المشتريات. الخانة اليدوية في الإعدادات بتتقفل لو فيه أنبوبة مسجلة، عشان مايتخصمش مرتين."),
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

/// فحص الجهاز: the checks that only mean something on the phone itself.
struct DeviceCheckView: View {
    @EnvironmentObject var model: AppModel

    @State private var ran = false

    private struct Check: Identifiable {
        let id: String
        let title: String
        let detail: String
        let ok: Bool
    }

    private var checks: [Check] {
        let storage = freeSpace()
        return [
            Check(id: "storage", title: "التخزين", detail: storage, ok: !storage.contains("مش")),
            Check(id: "photos", title: "حفظ الصور", detail: PhotoStore.isAvailable ? "الصور بتتحفظ على الجهاز" : "حفظ الصور مش متاح",
                  ok: PhotoStore.isAvailable),
            Check(id: "arabic", title: "العمل بالعربي", detail: "النصوص والأرقام بتتعرض من اليمين لليسار", ok: true),
            Check(id: "share", title: "المشاركة على واتساب", detail: "الكشف والنسخة بيتشاركوا من شاشة المشاركة", ok: true),
            Check(id: "offline", title: "الشغل من غير نت", detail: model.session != nil ? "البيانات المحمّلة بتفضل معروضة" : "محتاج تسجيل دخول",
                  ok: model.session != nil)
        ]
    }

    var body: some View {
        ScreenList("devicecheck.root") {
            Section {
                if !ran {
                    Text("جاري الفحص...").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(checks) { check in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: check.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundColor(check.ok ? Theme.green : Theme.red)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(check.title).font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(check.detail).font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                        }
                        .listRowBackground(Theme.card)
                    }
                }
                PrimaryButton(title: ran ? "أعد الفحص" : "ابدأ الفحص") { ran = true }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }
        }
        .navigationTitle("فحص الجهاز")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func freeSpace() -> String {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let bytes = values.volumeAvailableCapacityForImportantUsage {
            return "متاح \(bytes / 1_000_000) ميجا"
        }
        return "مقدرتش أقيس التخزين"
    }
}
