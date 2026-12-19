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

    var body: some View {
        ScreenList("settings.root") {
            KitSection("طريقة العرض") {
                Toggle(isOn: $simple) {
                    Text("الوضع المبسّط").font(.system(size: 13))
                }
                .tint(Theme.terra)
                .accessibilityIdentifier("settings.simpleMode")
                .listRowBackground(Theme.card)
                Text(AppMode.summary(simple: simple))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("البيانات الأساسية") {
                FieldRow(label: "اسم اللي ماسك الميس", text: $maisName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "رقم واتساب المسؤول", text: $whatsapp, keyboard: .phonePad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "أساسي الميس الافتراضي", text: $fee, keyboard: .decimalPad, latin: true, digitsOnly: true,
                         hint: NumberField.read(fee).typedRefusal("أساسي الميس الافتراضي"))
                    .listRowBackground(Theme.card)
                FieldRow(label: "رصيد الخزنة الافتتاحي", text: $cash0, keyboard: .decimalPad, latin: true, digitsOnly: true,
                         hint: NumberField.read(cash0).typedRefusal("رصيد الخزنة الافتتاحي"))
                    .listRowBackground(Theme.card)
            }


            KitSection("النثريات") {
                Text("مفيش خانة للغاز: الغاز بيتوزّع من الأنبوبة على الوجبات اللي استخدمته. ولو دفعت غاز من غير أنبوبة، سجّله من شاشة «مصروف» في المزيد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection {
                PrimaryButton(title: "حفظ") { Task { await save() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            KitSection("التنبيهات") {
                NavigationLink { RemindersView() } label: {
                    Text("التنبيهات").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("تنبيهات الموبايل: قفل الشهر، جرد المخزن، وتنبيه من عندك. بترن من الموبايل نفسه حتى لو التطبيق مقفول.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("النسخة والصيانة") {
                FieldRow(label: "فكّرني بالنسخة كل (أيام)", text: $backupDays, keyboard: .numberPad, latin: true, digitsOnly: true,
                         hint: NumberField.read(backupDays).typedRefusal("فكّرني بالنسخة كل (أيام)", need: .count))
                    .listRowBackground(Theme.card)
                NavigationLink { BackupView() } label: {
                    Text("النسخة الاحتياطية").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text("السلة والسجل ودليل الاستخدام ومعالج القفل في «المزيد»، عشان كل حاجة ليها باب واحد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }

            }

            KitSection {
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
    }

    // The three figures this screen writes, read once (item 44).
    private var feeTaken: NumberField.Taken { NumberField.read(fee).take("أساسي الميس الافتراضي", .figure) }
    private var cashTaken: NumberField.Taken { NumberField.read(cash0).take("رصيد الخزنة الافتتاحي", .figure) }
    private var daysTaken: NumberField.Taken { NumberField.read(backupDays).take("فكّرني بالنسخة كل (أيام)", .count) }

    private func save() async {
        guard let feeValue = feeTaken.figure else { model.error = feeTaken.sentence; return }
        guard let cashValue = cashTaken.figure else { model.error = cashTaken.sentence; return }
        guard let daysValue = daysTaken.figure else { model.error = daysTaken.sentence; return }
        _ = await model.writeDoc("تعديل الإعدادات") { doc in
            doc["maisName"] = maisName
            doc["wa"] = whatsapp
            doc["fee"] = (feeValue * 100).rounded() / 100
            doc["cash0"] = (cashValue * 100).rounded() / 100
            doc["backupDays"] = daysValue
        }
    }
}

/// النسخة الاحتياطية: show the document, hand it over as a file, or bring one back.
struct BackupView: View {
    @EnvironmentObject var model: AppModel

    @State private var pasted = ""
    @State private var confirmRestore = false
    @State private var sharing = false

    private var json: String {
        guard let data = try? JSONSerialization.data(withJSONObject: model.rawDoc,
                                                     options: [.prettyPrinted, .sortedKeys]) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// The line under the button: the close's step reads the same stamp, so the screen says when
    /// the last copy was taken instead of leaving him to guess why the step is red.
    private var backupLine: String {
        guard let at = MonthCloseEngine.backupAt(model.rawDoc) else {
            return "لسه مفيش نسخة اتاخدت من التطبيق. قفل الشهر بيستنى نسخة في آخر ٦ ساعات."
        }
        return "آخر نسخة اتاخدت من التطبيق: "
            + StatementDocument.stamp(Date(timeIntervalSince1970: at / 1000))
    }

    var body: some View {
        ScreenList("backup.root") {
            KitSection("النسخة الحالية") {
                Text(json.isEmpty ? "مفيش نسخة." : "\(json.count) حرف")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                Button {
                    sharing = true
                } label: {
                    Text("مشاركة النسخة").font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                Text(backupLine)
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("استرجاع") {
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
            }


            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }

            }
        }
        .navigationTitle("النسخة الاحتياطية")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $sharing) {
            ShareSheet(items: [json]) { completed in
                sharing = false
                // the step counts a copy that left the phone, not a button that was pressed
                if completed { Task { await stampBackup() } }
            }
        }
    }

    private func stampBackup() async {
        _ = await model.writeDoc("نسخة احتياطية") { doc in
            doc = MonthCloseEngine.withBackupStamp(doc, at: Date().timeIntervalSince1970 * 1000)
        }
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
