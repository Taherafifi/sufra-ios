import SwiftUI

/// المهمات: the Mays's equipment — fridge, stove, pots — with its count and state, the
/// counted figure written at stocktake time, and the difference between them. It feeds the
/// handover report.
struct TasksView: View {
    @EnvironmentObject var model: AppModel

    @State private var item = ""
    @State private var count = ""
    @State private var state = "سليم"
    @State private var note = ""
    @State private var actual: [String: String] = [:]

    private let states = ["سليم", "محتاج صيانة", "تالف", "مش موجود"]

    private struct Equipment: Identifiable {
        let id: String
        let item: String
        let count: Double
        let state: String
        let note: String
        let actual: Double
        var diff: Double { count - actual }
    }

    private var tasks: [Equipment] {
        let raw = model.rows("eq")
        return raw.enumerated().map { index, row in
            Equipment(id: (row["id"] as? String) ?? "eq\(index)",
                 item: (row["item"] as? String) ?? "",
                 count: (row["count"] as? Double) ?? 0,
                 state: (row["state"] as? String) ?? "",
                 note: (row["note"] as? String) ?? "",
                 actual: (row["actual"] as? Double) ?? ((row["count"] as? Double) ?? 0))
        }
    }

    var body: some View {
        ScreenList("tasks.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: Equipment
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection("القايمة (\(tasks.count))") {
                if tasks.isEmpty {
                    Text("لسه مفيش مهمات.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(tasks) { task in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(task.item).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text("\(Theme.number(task.count))")
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            Text(task.state + (task.note.isEmpty ? "" : " · " + task.note))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            HStack(spacing: 8) {
                                Text("الفعلي").font(.system(size: 11)).foregroundColor(Theme.muted)
                                TextField("الفعلي", text: Binding(
                                    get: { actual[task.id] ?? Theme.number(task.actual) },
                                    set: { actual[task.id] = $0 }))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 70)
                                    .environment(\.layoutDirection, .leftToRight)
                                Button("اعتمد الفعلي") { Task { await approve(task) } }
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Spacer()
                                if abs(task.diff) > 0.005 {
                                    Text(task.diff > 0 ? "ناقص \(Theme.number(task.diff))" : "زيادة \(Theme.number(-task.diff))")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(task.diff > 0 ? Theme.red : Theme.green)
                                }
                            }
                        }
                        .listRowBackground(Theme.card)
                        .swipeActions {
                            Button(role: .destructive) {
                                Task { await delete(task) }
                            } label: { Label("حذف", systemImage: "trash") }
                        }
                    }
                }
            }


            KitSection("إضافة مهمة") {
                FieldRow(label: "الصنف", text: $item, placeholder: "تلاجة، بوتجاز، حلة...")
                    .listRowBackground(Theme.card)
                FieldRow(label: "العدد", text: $count, keyboard: .numberPad, latin: true, digitsOnly: true)
                    .listRowBackground(Theme.card)
                Picker("الحالة", selection: $state) {
                    ForEach(states, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)
                FieldRow(label: "ملاحظة", text: $note)
                    .listRowBackground(Theme.card)
                PrimaryButton(title: "إضافة", enabled: !item.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Task { await add() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


        }
        .navigationTitle("المهمات")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func add() async {
        let name = item.trimmingCharacters(in: .whitespaces)
        // the planned count (item 44): an equipment task of nothing is not a task
        let taken = NumberField.read(count).take("العدد", .count)
        guard let value = taken.figure else { model.error = taken.sentence; return }
        guard !name.isEmpty else { model.error = "اكتب اسم الصنف الأول."; return }
        let row: [String: Any] = [
            "id": "eq" + String(UUID().uuidString.prefix(8)),
            "item": name, "count": value, "state": state, "note": note, "actual": value
        ]
        let ok = await model.appendRow("eq", row: row, log: "إضافة مهمة \(name) (\(Theme.number(value)))")
        if ok { item = ""; count = ""; note = "" }
    }

    private func approve(_ task: Equipment) async {
        // the counted figure (item 44): the box falls back to the planned count while it is empty,
        // and text that is not a figure stops the approval instead of becoming zero
        let taken = NumberField.read(actual[task.id] ?? Theme.number(task.actual)).take("الفعلي", .figure)
        guard let value = taken.figure else { model.error = taken.sentence; return }
        guard var rows = model.writableRows("eq") else { model.refuseRowsWrite(); return }
        guard let index = rows.firstIndex(where: { ($0["id"] as? String) == task.id }) else { return }
        rows[index]["actual"] = (value * 100).rounded() / 100
        let ok = await model.writeDoc("اعتماد جرد \(task.item): الفعلي \(Theme.number(value))") { doc in
            doc["eq"] = rows
        }
        if ok { actual[task.id] = nil }
    }

    private func delete(_ task: Equipment) async {
        _ = await model.removeRow("eq", where: { ($0["id"] as? String) == task.id },
                                  log: "حذف مهمة \(task.item)")
    }
}
