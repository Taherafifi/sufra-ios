import SwiftUI
import UIKit
import Combine

/// Small shared pieces so thirty screens read the same way: one card style, one field
/// style, one button style, one number style.
struct CardBox<Content: View>: View {
    let title: String?
    @ViewBuilder var content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
            }
            content
        }
        .padding(.vertical, 4)
    }
}

/// A labelled line: name on the right, figure on the left, in Latin digits.
struct MoneyLine: View {
    let label: String
    let value: Double
    var tint: Color = Theme.label
    var bold: Bool = false

    private var size: CGFloat { bold ? 14 : 13 }
    private var weight: Font.Weight { bold ? .semibold : .regular }
    private var labelColor: Color { bold ? Theme.label : Theme.muted }

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: size, weight: weight))
                .foregroundColor(labelColor)
            Spacer()
            Text(Theme.number(value))
                .font(.system(size: size, weight: weight))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}

struct TextLine: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// A labelled text field for the many small forms.
///
/// `latin` كان معامل ميت: ١٩ موضع بتبعت `latin: true` ومفيش حاجة بتقراها، فأرقام زي المبلغ
/// والعدّ كانت بتتكتب في حقل بياخد اتجاه الصفحة. بقى بيقلب اتجاه الحقل نفسه (والنص محاذي
/// لليمين زي ما هو)، والحقل اللي بيتحط عليه `digitsOnly` بيفلتر أي حاجة مش رقم أول ما تتكتب
/// أو تتلصق. الاتنين opt-in: أي حقل مش طالبهم بيتصرف زي ما كان.
struct FieldRow: View {
    let label: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var latin: Bool = false
    var placeholder: String = ""
    /// The sentence that stops the write, shown under the box (item 44).
    var hint: String? = nil
    /// حقل رقمي: أي حاجة مش رقم أو فاصل بتتشال أول ما تتكتب
    var digitsOnly: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                field
            }
            if let hint, !hint.isEmpty {
                NumberHint(sentence: hint, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var field: some View {
        if digitsOnly {
            base
                .onChange(of: text) { value in
                    let clean = NumberInput.filtered(value)
                    if clean != value { text = clean }
                }
        } else {
            base
        }
    }

    private var base: some View {
        TextField(placeholder, text: $text)
            .keyboardType(keyboard)
            .multilineTextAlignment(.trailing)
            .modifier(LatinDirection(latin: latin))
    }
}

/// بيقلب اتجاه الحقل نفسه للاتيني لما الحقل يطلبه، وبيسيبه على اتجاه الصفحة غير كده —
/// فمفيش حقل اتغيّر سلوكه من غير ما يطلبه.
private struct LatinDirection: ViewModifier {
    let latin: Bool

    func body(content: Content) -> some View {
        if latin {
            content.environment(\.layoutDirection, .leftToRight)
        } else {
            content
        }
    }
}

/// The sentence under a figure box, the same one the write refuses with (item 44): it names the
/// box, shows the shape, and says why. It is one view so the two places a box appears — a `FieldRow`
/// and a plain `TextField` in a hand-built row — say it the same way.
struct NumberHint: View {
    let sentence: String?
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        if let sentence, !sentence.isEmpty {
            Text(sentence)
                .font(.system(size: 11))
                .foregroundColor(Theme.red)
                .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: alignment == .trailing ? .trailing : .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("field.hint")
        }
    }
}

extension View {
    /// The same sentence for a box that is a plain `TextField` rather than a `FieldRow` (item 44).
    func numberHint(_ sentence: String?, alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            self
            NumberHint(sentence: sentence, alignment: alignment)
        }
    }
}

/// The one button every writing screen ends with.
struct PrimaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.onAction)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(enabled ? Theme.action : Theme.action.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// The shell every pushed screen sits in: the app background, a plain list, no stray
/// scroll indicators, and clearance so the tab bar never covers the last row.
struct ScreenList<Content: View>: View {
    let id: String
    @ViewBuilder var content: Content

    init(_ id: String, @ViewBuilder content: () -> Content) {
        self.id = id
        self.content = content()
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List { content }
                .listStyle(.plain)
                .scrollIndicators(.hidden)
                .tabBarClearance()
                .scrollContentBackground(.hidden)
                .background(Theme.bg)
                .keyboardDone()
                .accessibilityIdentifier(id)
        }
    }
}

/// One reader for every figure the manager types (item 115). A number the reader can type is kept
/// as text so an empty box stays empty, and this is the only place that text becomes a number.
///
/// The screens used to read numbers two ways: some stripped only the ASCII comma, others also
/// handled the Arabic decimal separator, and none of them folded Arabic-Indic digits — so the same
/// amount typed in Arabic was zero on one screen and a number on another. Everything goes through
/// here now: the digits are folded to ASCII, the Arabic decimal separator becomes a point, and both
/// thousands marks and the spaces around the figure are dropped.
func parseNumber(_ text: String) -> Double {
    Double(NumberField.folded(text)) ?? 0
}

/// Arabic-first date helper: today as yyyy-MM-dd in the device's own calendar.
///
/// المنسّق كان ثابت ومكتوب مرة واحدة، ومنطقته الزمنية بتتقرا أول مرة بس. جهاز سافر أو غيّر
/// منطقته كان بيفضل يكتب «النهاردة» بمنطقة تانية حوالين نص الليل. بقى المنسّق بيتعمل وقت
/// النداء بمنطقة النداء نفسها، وبيتقبل منطقة صريحة عشان يتختبر.
enum DayText {
    /// «النهاردة» في دفتر الكتيبة (القاهرة)، مش بتوقيت الجهاز: `BooksTime`.
    static func today(zone: TimeZone = BooksTime.zone) -> String { day(Date(), zone: zone) }

    /// A date as the document stores it: yyyy-MM-dd in the zone in force at the call.
    static func day(_ date: Date, zone: TimeZone = .current) -> String {
        formatter(zone).string(from: date)
    }

    /// A stored day as a date, so a picker opens on what is in the document.
    static func date(_ day: String, zone: TimeZone = .current) -> Date? {
        formatter(zone).date(from: day)
    }

    /// منسّق جديد كل نداء، بمنطقة اللي بيتنادي وقتها.
    private static func formatter(_ zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
}

enum ScreenKit {
    /// Closing the keyboard from anywhere: no first responder, no field to hunt for.
    static func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
}

/// A way out of the keyboard that is not «إلغاء»: the form dismisses it as soon as it scrolls, and
/// the keyboard carries its own «تم». Typing stays the same; leaving a field no longer means
/// closing the sheet.
///
/// The tap that closes the keyboard is armed only while there is a keyboard to close. That is the
/// whole fix for a row that would not press: a gesture attached to the shell all the time enters
/// the gesture arena against the row, and the row's link press is cancelled before it resolves —
/// a tap did nothing, a long press got through. `.onTapGesture` claimed the touch outright;
/// `.simultaneousGesture` merely joined the same arena and lost the same way. A gesture masked
/// `.none` is not in the arena at all, so with the keyboard down there is nothing above the row
/// to swallow its tap.
private struct KeyboardDone: ViewModifier {
    @State private var keyboardUp = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(TapGesture().onEnded { ScreenKit.hideKeyboard() },
                                 including: keyboardUp ? .all : .none)
            .scrollDismissesKeyboard(.interactively)
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardUp = true
            }
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardUp = false
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("تم") { ScreenKit.hideKeyboard() }
                }
            }
    }
}

extension View {
    func keyboardDone() -> some View {
        modifier(KeyboardDone())
    }
}
