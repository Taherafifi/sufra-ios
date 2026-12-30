import SwiftUI

/// الشريط السفلي: the floating capsule the design draws, not the system tab bar. Opaque, so the
/// screen never shows through it; outlined maroon symbols; a sand capsule behind the icon and the
/// label of the tab that is open, and only that one.
struct DesignedTabBar: View {
    @Binding var selection: RootTab
    /// the simple layout drops المخزون, the same way the tabs do
    let simple: Bool
    /// الدوسة على التاب اللي هو مفتوح: الشاشة اللي جواه ترجع لأولها، مش تفضل زي ما هي
    var onRetap: (RootTab) -> Void = { _ in }

    private struct Item: Identifiable {
        let tab: RootTab
        let title: String
        let icon: String
        var id: RootTab { tab }
    }

    private var items: [Item] {
        var out: [Item] = [
            Item(tab: .home, title: "الرئيسية", icon: "house"),
            Item(tab: .purchases, title: "المشتريات", icon: "cart"),
            Item(tab: .meals, title: "الوجبات", icon: "fork.knife")
        ]
        if !simple {
            out.append(Item(tab: .stock, title: "المخزون", icon: "shippingbox"))
        }
        // three dots on their own: no circle behind them
        out.append(Item(tab: .more, title: "المزيد", icon: "ellipsis"))
        return out
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                tab(item)
            }
        }
        .padding(5)
        // **معرّف للشريط نفسه، مش لزر جواه.** التست كان بيقيس على `day.footer` وهو حاوية زرار
        // التقفيل في `DailyCloseView` وقاعدها في نص الشاشة (~٣٩٦ من ٨٤٤)، فالحكم على «الصف تحت
        // الفوتر» كان بيتقارن بعنصر غلط (#567 و#568). `children: .contain` بيسيب الأزرار في شجرة
        // الوصول زي ما هي، فـ`tab.<الاسم>` فضلت شغالة.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tab.bar")
        .background(
            Capsule()
                .fill(Theme.card2)
                .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 5)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private func tab(_ item: Item) -> some View {
        let open = selection == item.tab
        return Button {
            if selection == item.tab {
                onRetap(item.tab)
            } else {
                selection = item.tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.icon)
                    .font(.system(size: 20, weight: .medium))
                Text(item.title)
                    .font(.system(size: 10, weight: open ? .bold : .regular))
            }
            // terra is the dark maroon in the light theme and the light maroon in the dark one, so
            // the selected ink stays readable on the sand capsule in both
            .foregroundColor(open ? Theme.terra : Theme.taupe)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(Capsule().fill(open ? Theme.sand : Color.clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab." + item.title)
        // the label is declared rather than derived from the Text beside the icon, so it cannot
        // change shape with the drawing, and the open tab says so: a bar the app draws itself has
        // to carry the state the system bar used to announce
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(open ? .isSelected : [])
    }
}

/// الشريط العايم بيتشال والكيبورد مفتوح: بيقف فوق الكيبورد ويغطي نص الكارت اللي بيتكتب فيه
/// (ران #442: «عجز ٢١٤ جنيه» و«وزّع بالتساوي» ورا الشريط والكيبورد مفتوح). الشاشة اللي فيها
/// كيبورد بتقول للجذر من هنا، والقيمة الافتراضية «ظاهر» فشاشة برّه الجذر مابتقعش ومابيتغيّرش فيها.
private struct TabBarHiddenKey: EnvironmentKey {
    static let defaultValue: Binding<Bool> = .constant(false)
}

extension EnvironmentValues {
    var tabBarHidden: Binding<Bool> {
        get { self[TabBarHiddenKey.self] }
        set { self[TabBarHiddenKey.self] = newValue }
    }
}
