import SwiftUI

/// الإعدادات: the numbers and names the whole app reads — who holds the Mays and his
/// WhatsApp, the default mais deposit, extra incidentals, the opening drawer figure — plus the
/// backup and the way into the month close.
///
/// There is no manual gas field. It was ignored whenever a cylinder covered the period, so a
/// figure typed into it could read as counted when it was not; gas is distributed from the
/// cylinder over the meals that used it, and gas paid with no cylinder is an ordinary drawer
/// expense.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    /// طريقة العرض: kept on this phone, not in the battalion document.
    @AppStorage(AppMode.storeKey) private var simple = false

    @State private var maisName = ""
    @State private var whatsapp = ""
    @State private var fee = ""

    @State private var cash0 = ""
    @State private var backupDays = ""
    @State private var miscDate = ""

    var body: some View {
        ScreenList("settings.root") {
            Section {
                Toggle(isOn: $simple) {
                    Text("الوضع المبسّط").font(.system(size: 13))
                }
                .tint(Theme.terra)
                .accessibilityIdentifier("settings.simpleMode")
                .listRowBackground(Theme.card)
                Text(AppMode.summary(simple: simple))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("طريقة العرض")
            }

            Section {
                FieldRow(label: "اسم اللي ماسك الميس", text: $maisName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "رقم واتساب المسؤول", text: $whatsapp, keyboard: .phonePad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "أساسي الميس الافتراضي", text: $fee, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "رصيد الخزنة الافتتاحي", text: $cash0, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("البيانات الأساسية")
            }

            Section {
                // The hand-typed incidental figure has no input any more: it was a number the app asked
                // him for instead of working out. A battalion that already carries one keeps it, counted
                // exactly as before, and this row says so instead of hiding it.
                if model.doc.misc > 0.005 {
                    HStack {
                        Text("نثريات إضافية يدوي")
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                        Spacer()
                        Text(Theme.number(model.doc.misc))
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .listRowBackground(Theme.card)
                    .accessibilityIdentifier("settings.miscLeftover")
                    Text("الرقم ده مكتوب بإيده في المستند ومفيش حاجة بتحسبه، ولسه بيتحسب في الخزنة وفي النثريات زي ما هو. مفيش خانة بتعدّله من هنا، ومراجعة الأرقام بتسمّيه.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "تاريخ النثريات في دفتر الخزنة", text: $miscDate, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                Text("لو سيبت تاريخ النثريات فاضي، دفتر الخزنة بيحسب الحركة على أول يوم في الفترة.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                Text("مفيش خانة للغاز: الغاز بيتوزّع من الأنبوبة على الوجبات اللي استخدمته. ولو دفعت غاز من غير أنبوبة، سجّله من شاشة «مصروف» في المزيد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("النثريات")
            }

            Section {
                PrimaryButton(title: "حفظ") { Task { await save() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            Section {
                NavigationLink { RemindersView() } label: {
                    Text("التنبيهات").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("التنبيهات")
            }

            Section {
                FieldRow(label: "فكّرني بالنسخة كل (أيام)", text: $backupDays, keyboard: .numberPad, latin: true)
                    .listRowBackground(Theme.card)
                NavigationLink { BackupView() } label: {
                    Text("النسخة الاحتياطية").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("السلة والسجل ودليل الاستخدام ومعالج القفل في «المزيد»، عشان كل حاجة ليها باب واحد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("النسخة والصيانة")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("تغيير أساسي الميس مش بيغيّر اللي دفعوه، بس بيحدد المطلوب من كل ضابط ليه رقمه الخاص.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("الإعدادات")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    private func load() {
        guard fee.isEmpty else { return }
        maisName = (model.rawDoc["maisName"] as? String) ?? ""
        whatsapp = (model.rawDoc["wa"] as? String) ?? ""
        fee = Theme.number(model.doc.fee)

        cash0 = Theme.number(model.doc.cash0)
        backupDays = Theme.number((model.rawDoc["backupDays"] as? Double) ?? 7)
        miscDate = (model.rawDoc["miscD"] as? String) ?? ""
    }

    private func save() async {
        let feeValue = parseNumber(fee)
        let cashValue = parseNumber(cash0)
        _ = await model.writeDoc("تعديل الإعدادات") { doc in
            doc["maisName"] = maisName
            doc["wa"] = whatsapp
            doc["fee"] = (feeValue * 100).rounded() / 100
            doc["cash0"] = (cashValue * 100).rounded() / 100
            doc["backupDays"] = parseNumber(backupDays)
            // where the incidental line sits in the drawer's book. A gas figure left over in an
            // older document is not read and not rewritten: it is left exactly as it is
            doc["miscD"] = miscDate
        }
    }
}

/// النسخة الاحتياطية: show the document, hand it over as a file, or bring one back.
struct BackupView: View {
    @EnvironmentObject var model: AppModel

    @State private var pasted = ""
    @State private var confirmRestore = false

    private var json: String {
        guard let data = try? JSONSerialization.data(withJSONObject: model.rawDoc,
                                                     options: [.prettyPrinted, .sortedKeys]) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    var body: some View {
        ScreenList("backup.root") {
            Section {
                Text(json.isEmpty ? "مفيش نسخة." : "\(json.count) حرف")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                ShareLink(item: json) {
                    Text("مشاركة النسخة").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
            } header: {
                Text("النسخة الحالية")
            }

            Section {
                TextEditor(text: $pasted)
                    .frame(minHeight: 140)
                    .font(.system(size: 11))
                    .environment(\.layoutDirection, .leftToRight)
                    .listRowBackground(Theme.card)
                Button(role: .destructive) {
                    confirmRestore = true
                } label: {
                    Text("استرجاع من النص").font(.system(size: 14, weight: .semibold))
                }
                .listRowBackground(Theme.card)
                .confirmationDialog("الاسترجاع بيستبدل بيانات الشهر الحالية",
                                    isPresented: $confirmRestore, titleVisibility: .visible) {
                    Button("استرجع", role: .destructive) { Task { await restore() } }
                    Button("إلغاء", role: .cancel) { }
                }
            } header: {
                Text("استرجاع")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("النسخة الاحتياطية")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func restore() async {
        guard let data = pasted.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            model.error = "النص مش نسخة صالحة"
            return
        }
        _ = await model.writeDoc("استرجاع نسخة احتياطية") { doc in
            doc = object
        }
    }
}
