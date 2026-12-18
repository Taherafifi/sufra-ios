import SwiftUI

/// حركة جديدة: one movement, two sides. The fourteen types are the web app's own, and each one
/// is shown with both of its sides before it is saved, so an entry is never a surprise.
///
/// This screen writes the double-entry journal (دفتر الحساب). The drawer figure and the
/// officers' accounts are computed from the records themselves — purchases, payments, custody,
/// meals — so a journal entry here records the movement in two-sided form; it does not move the
/// drawer on its own. That is the web app's arrangement too, and the note at the foot of the
/// screen says so.
struct NewMovementView: View {
    @EnvironmentObject var model: AppModel

    @State private var type = "bas"
    @State private var officer = ""
    @State private var who = ""
    @State private var item = ""
    @State private var amount = ""
    @State private var guests = ""
    @State private var eaters: Set<String> = []
    @State private var date = ""
    @State private var showOpen = false

    private var kind: BooksEngine.Kind { BooksEngine.kind(type) }
    private var snapshot: BooksEngine.Snapshot { BooksEngine.snapshot(model.rawDoc) }
    private var entries: [BooksEngine.Entry] { BooksEngine.entries(model.rawDoc) }
    private var opened: Bool { BooksEngine.isOpen(model.rawDoc) }

    private var chosenEaters: [String] {
        model.doc.officers.map { $0.name }.filter { eaters.contains($0) }
    }

    // The two boxes this movement writes, read once (item 44). The guests box is optional: a
    // movement with no guests is a movement.
    private var amountTaken: NumberField.Taken { NumberField.read(amount).take(kind.amountLabel, .figure) }
    private var guestsTaken: NumberField.Taken { NumberField.read(guests).take("عدد الضيوف على الميس", .optional) }

    private var built: BooksEngine.Built {
        BooksEngine.build(type, BooksEngine.Input(officer: officer,
                                                  who: who,
                                                  item: item,
                                                  amount: amountTaken.figure ?? 0,
                                                  eaters: chosenEaters,
                                                  guests: guestsTaken.figure ?? 0,
                                                  countedCash: snapshot.cash))
    }

    /// The press is closed while either box holds something that is not a figure: the figure here is
    /// written into the books, so it is never the zero the old reader invented.
    private var canSave: Bool {
        built.ok && built.balanced && built.debitTotal > 0
            && amountTaken.figure != nil && guestsTaken.sentence == nil
    }

    var body: some View {
        ScreenList("movement.root") {
            if !opened {
                // اللوحة: الحالة المقفولة ليها تصميمها — أيقونة وجملة واضحة، وزرار حقيقي.
                KitSection {
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14).fill(Theme.card2)
                                .frame(width: 64, height: 64)
                            Image(systemName: "book.closed")
                                .font(.system(size: 26))
                                .foregroundColor(Theme.terra)
                        }
                        Text("الكتب لسه مفتحتش.")
                            .font(.system(size: 15, weight: .bold)).foregroundColor(Theme.label)
                        Text("افتح الحساب الأول بأرصدة أول المدة، وبعدها سجّل الحركات.")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                        Button("بداية الحساب") { showOpen = true }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.onAction)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Theme.action))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .listRowBackground(Color.clear)
                }

            } else {
                KitSection("الحركة") {
                    Picker("نوع الحركة", selection: $type) {
                        ForEach(BooksEngine.kinds, id: \.key) { k in
                            Text(k.label).tag(k.key)
                        }
                    }
                    .pickerStyle(.menu)
                    .listRowBackground(Theme.card)

                    if kind.needsOfficer {
                        Picker("الضابط", selection: $officer) {
                            Text("اختار").tag("")
                            ForEach(model.doc.officers, id: \.id) { o in
                                Text(o.name).tag(o.name)
                            }
                        }
                        .pickerStyle(.menu)
                        .listRowBackground(Theme.card)
                    }

                    if kind.needsWho {
                        FieldRow(label: kind.whoLabel, text: $who)
                            .listRowBackground(Theme.card)
                    }

                    if kind.needsItem {
                        FieldRow(label: kind.itemLabel, text: $item)
                            .listRowBackground(Theme.card)
                    }

                    if kind.needsEaters {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("مين أكل").font(.system(size: 12)).foregroundColor(Theme.muted)
                            if model.doc.officers.isEmpty {
                                Text("ضيف الضباط الأول.").font(.system(size: 11)).foregroundColor(Theme.muted)
                            } else {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(model.doc.officers, id: \.id) { o in
                                            let on = eaters.contains(o.name)
                                            Button {
                                                if on { eaters.remove(o.name) } else { eaters.insert(o.name) }
                                            } label: {
                                                Text(o.name)
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundColor(on ? .white : Theme.terra)
                                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                                    .background(on ? Theme.terra : Theme.gold.opacity(0.16))
                                                    .clipShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                        .listRowBackground(Theme.card)
                    }

                    if type == "meal" {
                        FieldRow(label: "عدد الضيوف على الميس", text: $guests,
                             hint: NumberField.read(guests).typedRefusal("عدد الضيوف على الميس", need: .optional),
                                 keyboard: .decimalPad, latin: true, placeholder: "0")
                            .listRowBackground(Theme.card)
                    }

                    FieldRow(label: kind.amountLabel, text: $amount, keyboard: .decimalPad, latin: true,
                             hint: NumberField.read(amount).typedRefusal(kind.amountLabel))
                        .listRowBackground(Theme.card)

                    FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                        .listRowBackground(Theme.card)
                }


                KitSection("طرفي القيد") {
                    if built.ok {
                        let flow = BooksEngine.flow(BooksEngine.Entry(id: "", d: "", t: built.title,
                                                                     tag: "", dr: built.dr, cr: built.cr))
                        Text(built.title)
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            .listRowBackground(Theme.card)
                        HStack(spacing: 6) {
                            Text(flow.from).font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                            Text("←").font(.system(size: 12)).foregroundColor(Theme.muted)
                            Text(flow.to).font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.green)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        .listRowBackground(Theme.card)

                        ForEach(Array(built.dr.enumerated()), id: \.offset) { _, line in
                            TextLine(label: "مدين: " + BooksEngine.name(line.account),
                                     value: Theme.number(line.amount))
                                .listRowBackground(Theme.card)
                        }
                        ForEach(Array(built.cr.enumerated()), id: \.offset) { _, line in
                            TextLine(label: "دائن: " + BooksEngine.name(line.account),
                                     value: Theme.number(line.amount))
                                .listRowBackground(Theme.card)
                        }
                        Text(built.balanced
                             ? "القيد متوازن: \(Theme.number(built.debitTotal)) = \(Theme.number(built.creditTotal))"
                             : "القيد مش متوازن: \(Theme.number(built.debitTotal)) مقابل \(Theme.number(built.creditTotal))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(built.balanced ? Theme.green : Theme.red)
                            .listRowBackground(Theme.card)
                    } else {
                        Text(built.error)
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                }


                KitSection {
                    PrimaryButton(title: "سجّل الحركة", enabled: canSave) {
                        Task { await save() }
                    }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }


                if let err = model.error {
                    KitSection {
                        Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                            .listRowBackground(Color.clear)
                    }

                }

                if !entries.isEmpty {
                    KitSection("آخر الحركات (\(entries.count))") {
                        ForEach(Array(entries.suffix(8).reversed().enumerated()), id: \.offset) { _, e in
                            let flow = BooksEngine.flow(e)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.t).font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(flow.from + " ← " + flow.to)
                                    .font(.system(size: 10)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .listRowBackground(Theme.card)
                        }
                    }

                }

                KitSection {
                    Text("القيود هنا بتتسجل بطرفين في دفتر الحساب. أرقام الخزنة وحساب الضباط بتتحسب من السجلات نفسها — المشتريات والدفعات والعهد والوجبات — فالقيد لوحده مش بيغيّرها.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }

            }
        }
        .navigationTitle("حركة جديدة")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showOpen) {
            NavigationStack { OpenBooksView().environmentObject(model) }
        }
    }

    private func save() async {
        if let why = amountTaken.sentence ?? guestsTaken.sentence { model.error = why; return }
        let day = date.isEmpty ? model.today : date
        let made = built
        guard made.ok, made.balanced else {
            model.error = "الحركة مش متوازنة أو ناقصة: راجع الحساب والطرفين قبل التسجيل."
            return
        }
        let entry: [String: Any] = [
            "id": "e" + String(UUID().uuidString.prefix(8)),
            "d": day,
            "t": made.title,
            "tag": "ui",
            "dr": made.dr.map { [$0.account, $0.amount] },
            "cr": made.cr.map { [$0.account, $0.amount] }
        ]
        let flow = BooksEngine.flow(BooksEngine.Entry(id: "", d: day, t: made.title, tag: "",
                                                      dr: made.dr, cr: made.cr))
        // the books carry every entry the battalion has: an entry nobody can read is not written over
        var books = (model.rawDoc["books"] as? [String: Any]) ?? ["open": false, "entries": []]
        guard var list = DocRows.writable(books["entries"]) else { model.refuseRowsWrite(); return }
        list.append(entry)
        books["entries"] = list
        let ok = await model.writeDoc("حركة جديدة: \(made.title) — \(flow.from) ← \(flow.to)") { doc in
            doc["books"] = books
        }
        if ok {
            amount = ""
            item = ""
            who = ""
            officer = ""
            guests = ""
            eaters = []
            date = ""
        }
    }
}
