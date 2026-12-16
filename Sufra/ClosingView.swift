import SwiftUI

/// التقفيل: every pound that entered the Mays went to one of three places — still here, in
/// someone's hands, or spent and gone — and the other side of the book has to equal it.
/// A counted drawer that disagrees is written down as a shortage entry, not explained away.
struct ClosingView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted = ""

    private var stockValue: Double { StockEngine.compute(model.doc).totalValue }
    private var recon: Recon { BalanceEngine.recon(model.doc, stockValue: stockValue) }
    private var sides: BalanceSides { BalanceEngine.sides(model.doc, stockValue: stockValue, counted: countValue) }
    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }

    private var countValue: Double? {
        let text = counted.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : parseNumber(text)
    }

    private var here: [(String, Double)] {
        [("كاش في الخزنة", sides.assets.first?.value ?? 0),
         ("عهد بره الخزنة", recon.custodyHeld),
         ("بضاعة في المخزن", stockValue),
         ("غاز في الأنبوبة", recon.gasRemaining)]
    }
    private var onSomeone: [(String, Double)] {
        [("على الضباط", accounts.rows.reduce(0.0) { $0 + max(0, $1.balance) }),
         ("على العساكر", recon.shortagesOwed),
         ("على الموردين", recon.supplierDebt)]
    }
    private var spent: [(String, Double)] {
        [("أكل وضيوف", accounts.rows.reduce(0.0) { $0 + $1.own }),
         ("هالك وتالف", recon.wasteLoss),
         ("ضيوف على الميس", recon.freeGuests)]
    }
    private var counterpart: [(String, Double)] {
        [("أساسي الميس (أمانة)", recon.depositsInDrawer),
         ("اللي للضباط", accounts.rows.reduce(0.0) { $0 + max(0, -$1.balance) }),
         ("حق الميس", recon.systemDiff)]
    }

    private func total(_ pairs: [(String, Double)]) -> Double { pairs.reduce(0.0) { $0 + $1.1 } }

    var body: some View {
        ScreenList("closing.root") {
            Section {
                CardBox("عدّ الخزنة") {
                    FieldRow(label: "الفلوس الفعلية في الخزنة (بعد العدّ)", text: $counted,
                             keyboard: .decimalPad, latin: true)
                    if let countValue {
                        MoneyLine(label: "المتوقع", value: sides.assets.first?.value ?? 0)
                        let diff = countValue - (sides.assets.first?.value ?? 0)
                        MoneyLine(label: diff >= 0 ? "زيادة" : "عجز", value: abs(diff),
                                  tint: diff >= 0 ? Theme.green : Theme.red, bold: true)
                    }
                }
                .listRowBackground(Theme.card)
            }

            bucket("١ لسه موجود", here)
            bucket("٢ على حد", onSomeone)
            bucket("٣ اتصرف وضاع", spent)

            Section {
                ForEach(counterpart, id: \.0) { pair in
                    MoneyLine(label: pair.0, value: pair.1)
                        .listRowBackground(Theme.card)
                }
                MoneyLine(label: "الطرف التاني", value: total(counterpart), bold: true)
                    .listRowBackground(Theme.card)
                let gap = total(here) + total(onSomeone) + total(spent) - total(counterpart)
                MoneyLine(label: abs(gap) < 0.5 ? "الطرفين متساويين" : "فرق",
                          value: abs(gap),
                          tint: abs(gap) < 0.5 ? Theme.green : Theme.red, bold: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الطرف التاني")
            }

            Section {
                PrimaryButton(title: "سجّل عجز الجرد لو في فرق", enabled: countValue != nil) {
                    Task { await recordShortage() }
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
                Text("لو العدّ مختلف، الفرق بيتسجل قيد باسمه (عجز جرد) — يتسجل مش يتفسر.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("التقفيل")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bucket(_ title: String, _ pairs: [(String, Double)]) -> some View {
        Section {
            ForEach(pairs, id: \.0) { pair in
                MoneyLine(label: pair.0, value: pair.1)
                    .listRowBackground(Theme.card)
            }
            MoneyLine(label: "المجموع", value: total(pairs), bold: true)
                .listRowBackground(Theme.card)
        } header: {
            Text(title)
        }
    }

    private func recordShortage() async {
        guard let countValue else { return }
        let expected = sides.assets.first?.value ?? 0
        let diff = countValue - expected
        guard abs(diff) > 0.005 else { return }
        let today = model.today
        _ = await model.writeDoc("عجز جرد \(Theme.number(abs(diff))) جنيه — العدّ \(Theme.number(countValue)) والمتوقع \(Theme.number(expected))") { doc in
            var cl = doc["cl"] as? [[String: Any]] ?? []
            if diff < 0 {
                cl.append(["k": "adv", "who": "الميس", "a": ((-diff) * 100).rounded() / 100,
                           "d": today, "p": doc["per"] ?? 0, "sg": today, "note": "عجز جرد"])
            } else {
                cl.append(["k": "ret", "who": "الميس", "a": (diff * 100).rounded() / 100,
                           "d": today, "p": doc["per"] ?? 0, "note": "زيادة عدّ"])
            }
            doc["cl"] = cl
        }
    }
}
