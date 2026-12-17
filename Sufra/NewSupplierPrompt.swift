import SwiftUI

/// «مورد جديد»: the one place a supplier's name is entered.
///
/// Two screens need it — مصروف, where a payment is recorded against a registered supplier, and
/// الموردين والعهد, where the suppliers themselves are listed — and both must write the name the
/// same way, so the alert and its write live here once. A screen only supplies the binding that
/// opens it and what to do with the name afterwards: مصروف picks it as the payee, الموردين والعهد
/// just wants the row to appear.
///
/// The write itself is `AppModel.addSupplier`, which puts the name in `odebt` with nothing owed on
/// it. The figure is never invented here: a debt is written where it belongs, by a purchase on
/// credit or by an opening debt.
struct NewSupplierPrompt: ViewModifier {
    @EnvironmentObject var model: AppModel

    @Binding var isPresented: Bool
    var onAdded: (String) -> Void

    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .alert("مورد جديد", isPresented: $isPresented) {
                TextField("اسم المورد", text: $name)
                Button("ضيف") { Task { await add() } }
                Button("إلغاء", role: .cancel) { name = "" }
            } message: {
                Text("المورد بيتسجل بالاسم، ومستحقاته بتتكتب من المشتريات أو من دين افتتاحي.")
            }
            // the box opens empty every time: a name typed and then cancelled must not be waiting
            // in it the next time he asks for the alert
            .onChange(of: isPresented) { open in
                if open { name = "" }
            }
    }

    private func add() async {
        let clean = name.trimmingCharacters(in: .whitespaces)
        name = ""
        guard !clean.isEmpty else { return }
        if await model.addSupplier(clean) { onAdded(clean) }
    }
}

extension View {
    /// Opens «مورد جديد» and hands the written name back.
    func newSupplierPrompt(isPresented: Binding<Bool>,
                           onAdded: @escaping (String) -> Void = { _ in }) -> some View {
        modifier(NewSupplierPrompt(isPresented: isPresented, onAdded: onAdded))
    }
}
