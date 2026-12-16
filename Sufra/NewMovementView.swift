import SwiftUI

/// حركة جديدة: one movement, two sides. Pick the type, write the amount, and the two sides
/// are shown before saving so the entry is never a surprise.
struct NewMovementView: View {
    @EnvironmentObject var model: AppModel

    @State private var type = "custody"
    @State private var amount = ""
    @State private var officer = ""
    @State private var who = ""
    @State private var note = ""
    @State private var date = ""

    private struct Kind {
        let key: String
        let label: String
        let debit: String
        let credit: String
        let needsOfficer: Bool
        let needsName: Bool
    }

    private let kinds: [Kind] = [
        Kind(key: "custody", label: "عهدة لضابط", debit: "عهدة (أصل)", credit: "الخزنة", needsOfficer: true, needsName: false),
        Kind(key: "supplier", label: "سداد مورد", debit: "ديون الموردين", credit: "الخزنة", needsOfficer: false, needsName: true),
        Kind(key: "mais", label: "دفع أساسي الميس", debit: "الخزنة", credit: "أساسي الميس (أمانة)", needsOfficer: true, needsName: false),
        Kind(key: "meal", label: "مصروف على وجبة", debit: "أكل الضباط", credit: "الخزنة", needsOfficer: false, needsName: false),
        Kind(key: "gas", label: "غاز مستهلك", debit: "نثريات الغاز", credit: "غاز الأنبوبة", needsOfficer: false, needsName: false),
        Kind(key: "shortage", label: "عجز على عسكري", debit: "عجز مستحق على العساكر", credit: "هالك وعجز", needsOfficer: false, needsName: true),
        Kind(key: "in", label: "دخل يدوي للخزنة", debit: "الخزنة", credit: "دخل متنوع", needsOfficer: false, needsName: false),
        Kind(key: "out", label: "خرج يدوي من الخزنة", debit: "مصروف متنوع", credit: "الخزنة", needsOfficer: false, needsName: false)
    ]

    private var kind: Kind { kinds.first { $0.key == type } ?? kinds[0] }
    private var value: Double { parseNumber(amount) }

    var body: some View {
        ScreenList("movement.root") {
            Section {
                Picker("النوع", selection: $type) {
                    ForEach(kinds, id: \.key) { Text($0.label).tag($0.key) }
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)

                if kind.needsOfficer {
                    Picker("الضابط", selection: $officer) {
                        Text("اختار").tag("")
                        ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.name) }
                    }
                    .pickerStyle(.menu)
                    .listRowBackground(Theme.card)
                }
                if kind.needsName {
                    FieldRow(label: "الاسم", text: $who)
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                FieldRow(label: "ملاحظة", text: $note)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الحركة")
            }

            Section {
                MoneyLine(label: "مدين: \(kind.debit)", value: value)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "دائن: \(kind.credit)", value: value)
                    .listRowBackground(Theme.card)
                Text("اتسجلت: \(kind.debit) = \(kind.credit) = \(Theme.number(value)) جنيه")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(value > 0.005 ? Theme.green : Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("طرفي القيد")
            }

            Section {
                PrimaryButton(title: "سجّل الحركة", enabled: value > 0.005 && ready) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("الدخل والخرج اليدوي بيتحركوا في دفتر الخزنة فورًا. الأنواع التانية بتتسجل في دفتر القيود بطرفيها، وأثرها في الحساب بيجي من الشاشة اللي بتخصها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("حركة جديدة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var ready: Bool {
        if kind.needsOfficer && officer.isEmpty { return false }
        if kind.needsName && who.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        return true
    }

    private func save() async {
        let day = date.isEmpty ? model.today : date
        let entry: [String: Any] = [
            "id": "e" + String(UUID().uuidString.prefix(8)),
            "kind": kind.key,
            "debit": kind.debit,
            "credit": kind.credit,
            "amount": (value * 100).rounded() / 100,
            "officer": officer,
            "who": who,
            "note": note,
            "d": day,
            "p": model.doc.per,
            "at": Date().timeIntervalSince1970 * 1000
        ]
        let ok = await model.writeDoc("حركة: \(kind.debit) = \(kind.credit) = \(Theme.number(value)) جنيه") { doc in
            var entries = doc["entries"] as? [[String: Any]] ?? []
            entries.append(entry)
            doc["entries"] = entries
            // the two manual directions are drawer movements, so they move the book too
            if kind.key == "in" || kind.key == "out" {
                var moves = doc["mv"] as? [[String: Any]] ?? []
                moves.append(["dir": kind.key, "a": (value * 100).rounded() / 100,
                              "why": note.isEmpty ? kind.label : note, "d": day,
                              "p": doc["per"] ?? 0])
                doc["mv"] = moves
            }
        }
        if ok { amount = ""; note = ""; who = ""; officer = ""; date = "" }
    }
}
