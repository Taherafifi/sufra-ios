import SwiftUI

/// الإعدادات: the numbers and names the whole app reads — who holds the Mays and his
/// WhatsApp, the default mais deposit, the manual gas and extra incidentals, the opening
/// drawer figure — plus the backup and the way into the month close.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    @State private var maisName = ""
    @State private var whatsapp = ""
    @State private var fee = ""
    @State private var gas = ""
    @State private var misc = ""
    @State private var cash0 = ""
    @State private var backupDays = ""
    @State private var gasDate = ""
    @State private var miscDate = ""

    private var gasSource: GasSource.Resolved { GasSource.resolve(model.doc) }

    var body: some View {
        ScreenList("settings.root") {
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
                FieldRow(label: "مصاريف الغاز اليدوية", text: $gas, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                if gasSource.isBlocked {
                    Text(gasSource.blockedReason)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                } else if BalanceEngine.cylinderCoversPeriod(model.doc) && abs(gasSource.manualEntry) > 0.005 {
                    Text("فيه أنبوبة شغالة في الفترة دي، فالغاز بيتحسب على الوجبات اللي استخدمته، والخانة اليدوية مش بتتحسب على الضباط.")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "تاريخ الغاز في دفتر الخزنة", text: $gasDate, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                FieldRow(label: "نثريات إضافية يدوي", text: $misc, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "تاريخ النثريات في دفتر الخزنة", text: $miscDate, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                Text("لو سيبت تاريخ الغاز أو النثريات فاضي، دفتر الخزنة بيحسب الحركة على أول يوم في الفترة.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الغاز والنثريات")
            }

            Section {
                PrimaryButton(title: "حفظ") { Task { await save() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            Section {
                FieldRow(label: "فكّرني بالنسخة كل (أيام)", text: $backupDays, keyboard: .numberPad, latin: true)
                    .listRowBackground(Theme.card)
                NavigationLink { BackupView() } label: {
                    Text("النسخة الاحتياطية").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                NavigationLink { TrashView() } label: {
                    Text("سلة المحذوفات").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                NavigationLink { MonthCloseView() } label: {
                    Text("ابدأ معالج القفل").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                NavigationLink { LogView() } label: {
                    Text("افتح سجل التعديلات").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                NavigationLink { GuideView() } label: {
                    Text("دليل الاستخدام").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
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
        gas = Theme.number(model.doc.gas)
        misc = Theme.number(model.doc.misc)
        cash0 = Theme.number(model.doc.cash0)
        backupDays = Theme.number((model.rawDoc["backupDays"] as? Double) ?? 7)
        gasDate = (model.rawDoc["gasD"] as? String) ?? ""
        miscDate = (model.rawDoc["miscD"] as? String) ?? ""
    }

    private func save() async {
        let feeValue = parseNumber(fee)
        let gasValue = parseNumber(gas)
        let miscValue = parseNumber(misc)
        let cashValue = parseNumber(cash0)
        _ = await model.writeDoc("تعديل الإعدادات") { doc in
            doc["maisName"] = maisName
            doc["wa"] = whatsapp
            doc["fee"] = (feeValue * 100).rounded() / 100
            doc["gas"] = (gasValue * 100).rounded() / 100
            doc["misc"] = (miscValue * 100).rounded() / 100
            doc["cash0"] = (cashValue * 100).rounded() / 100
            doc["backupDays"] = parseNumber(backupDays)
            // where the gas and incidental lines sit in the drawer's book
            doc["gasD"] = gasDate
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
