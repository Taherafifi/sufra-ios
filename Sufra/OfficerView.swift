import SwiftUI

/// صفحة الضابط: the officer's own page. He sees his balance, what it is made of,
/// the meals he ate and what he paid — his own account only.
struct OfficerView: View {
    @State private var showChat = false
    @State private var unread = 0

    @EnvironmentObject var model: AppModel

    @State private var tab = 0

    private var page: OfficerPage? {
        guard let id = OfficerEngine.officerID(model.doc, member: model.member) else { return nil }
        return OfficerEngine.page(model.doc, officerID: id)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if let page {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        hero(page)
                        picker
                        if tab == 0 { accountTab(page) }
                        if tab == 1 { statementTab(page) }
                        if tab == 2 { paymentsTab(page) }
                        if let err = model.error {
                            Text(err)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                        }
                        Button {
                            Task { model.signOut() }
                        } label: {
                            Text("خروج")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.red)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .padding(.horizontal, 12)
                        .accessibilityIdentifier("officer.signout")
                    }
                    .padding(.bottom, 24)
                }
                .refreshable { await model.loadInventory() }
                .tabBarClearance()
            } else {
                VStack(spacing: 10) {
                    Text("حسابك مش مربوط بضابط في الكتيبة.")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.muted)
                    Button("تحديث") { Task { await model.loadInventory() } }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.terra)
                    Button {
                        Task { model.signOut() }
                    } label: {
                        Text("خروج").font(.system(size: 13)).foregroundColor(Theme.red)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showChat = true } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 16))
                            .foregroundColor(Theme.terra)
                        if unread > 0 {
                            Text("\(min(unread, 99))")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Theme.red)
                                .clipShape(Capsule())
                                .offset(x: 8, y: -8)
                        }
                    }
                }
                .accessibilityIdentifier("officer.chat")
            }
        }
        .sheet(isPresented: $showChat) { ChatView() }
        .task { unread = await model.chatUnreadCount() }
        .navigationTitle("حسابي")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("officer.root")
    }

    private func hero(_ page: OfficerPage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let bat = model.member?.battalionName, !bat.isEmpty {
                    Text(bat)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Text("أهلاً \(page.name)")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
            }
            .foregroundColor(Color(hex: 0xFFF6EE))

            Text(OfficerEngine.balanceLabel(page.balance))
                .font(.system(size: 12.5))
                .foregroundColor(Color(hex: 0xFFF6EE).opacity(0.85))
                .accessibilityIdentifier("officer.label")

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(Theme.number(abs(page.balance)))
                    .font(.system(size: 44, weight: .heavy))
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("officer.balance")
                Text("جنيه").font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(Color(hex: 0xFFF6EE))

            Text("أكلك \(Theme.number(page.own)) + نثرياتك \(Theme.number(page.indirect))"
                 + (abs(page.gas) > 0.004 ? " + غازك \(Theme.number(page.gas))" : "")
                 + (abs(page.opening) > 0.004 ? " + مرحّل \(Theme.number(page.opening))" : "")
                 + " − اللي دفعته \(Theme.number(page.paid))")
                .font(.system(size: 12.5))
                .foregroundColor(Color(hex: 0xFFF6EE).opacity(0.92))
                .environment(\.layoutDirection, .leftToRight)

            if abs(page.subsidy) > 0.004 {
                Text("منها \(Theme.number(page.subsidy)) نصيبك من الوجبات المدعومة")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: 0xFFF6EE).opacity(0.75))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.terra)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private var picker: some View {
        Picker("", selection: $tab) {
            Text("الحساب").tag(0)
            Text("كشفي").tag(1)
            Text("سداد").tag(2)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.tabs")
    }

    private func accountTab(_ page: OfficerPage) -> some View {
        VStack(spacing: 0) {
            line("أكلك", page.own)
            line("نثرياتك", page.indirect)
            if abs(page.gas) > 0.004 { line("غازك", page.gas) }
            if abs(page.subsidy) > 0.004 { line("نصيبك من المدعوم", page.subsidy) }
            if abs(page.opening) > 0.004 { line("مرحّل عليك", page.opening) }
            line("اللي دفعته", -page.paid)
            Divider().padding(.vertical, 6)
            line(OfficerEngine.balanceLabel(page.balance), page.balance, bold: true)
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 12)
    }

    private func line(_ label: String, _ value: Double, bold: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.system(size: bold ? 14 : 13, weight: bold ? .bold : .regular))
                .foregroundColor(Theme.label)
            Spacer()
            Text(Theme.number(value))
                .font(.system(size: bold ? 15 : 13, weight: bold ? .bold : .medium))
                .foregroundColor(value < 0 ? Theme.green : Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 5)
    }

    private func statementTab(_ page: OfficerPage) -> some View {
        VStack(spacing: 0) {
            if page.meals.isEmpty {
                Text("مفيش وجبات مسجلة عليك.")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
            } else {
                ForEach(Array(page.meals.enumerated().reversed()), id: \.offset) { _, m in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.name)
                                .font(.system(size: 14, weight: m.isGuest ? .regular : .medium))
                                .foregroundColor(Theme.label)
                            Text("\(HomeEngine.dayLabel(m.d)) · \(m.typeLabel)")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer(minLength: 6)
                        Text(m.amount == 0 ? "مدعومة" : Theme.number(m.amount))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(m.amount == 0 ? Theme.gold : Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 7)
                    Divider()
                }
            }
            if !page.custodies.isEmpty {
                Text("عجز/زيادة عدّ الخزنة")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)
                ForEach(Array(page.custodies.enumerated()), id: \.offset) { _, c in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.isShort ? "عجز عليك" : "زيادة ليك")
                                .font(.system(size: 13))
                            Text(c.d + (c.note.isEmpty ? "" : " · \(c.note)"))
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer()
                        Text(Theme.number(c.amount))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(c.isShort ? Theme.red : Theme.green)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.statement")
    }

    private func paymentsTab(_ page: OfficerPage) -> some View {
        VStack(spacing: 12) {
            if let id = OfficerEngine.officerID(model.doc, member: model.member) {
                OfficerPayView(officerID: id, officerName: page.name)
            }
            paymentsCard(page)
        }
    }

    private func paymentsCard(_ page: OfficerPage) -> some View {
        VStack(spacing: 0) {
            if page.payments.isEmpty {
                Text("مفيش دفعات مسجلة.")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
            } else {
                ForEach(Array(page.payments.enumerated().reversed()), id: \.offset) { _, p in
                    HStack {
                        Text(p.d).font(.system(size: 13)).foregroundColor(Theme.label)
                        Spacer()
                        Text(Theme.number(p.amount))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.green)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 7)
                    Divider()
                }
            }
            if let last = page.lastPayment {
                Text("آخر دفعة \(Theme.number(last.amount)) جنيه بتاريخ \(HomeEngine.dayLabel(last.d))")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)
            }
            Text("الدفع بيتسجل من مسؤول الميس. لو في حاجة غلط في كشفك كلّمه.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 12)
        .accessibilityIdentifier("officer.payments")
    }
}
