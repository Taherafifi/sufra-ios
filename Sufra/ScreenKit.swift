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
struct FieldRow: View {
    let label: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var latin: Bool = false
    var placeholder: String = ""

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            TextField(placeholder, text: $text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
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

/// A number the reader can type, kept as text so an empty box stays empty.
func parseNumber(_ text: String) -> Double {
    Double(text.replacingOccurrences(of: ",", with: "")
        .replacingOccurrences(of: "٫", with: ".")
        .trimmingCharacters(in: .whitespaces)) ?? 0
}

/// Arabic-first date helper: today as yyyy-MM-dd in the device's own calendar.
enum DayText {
    static func today() -> String { day(Date()) }

    /// A date as the document stores it: yyyy-MM-dd in the device's own calendar.
    static func day(_ date: Date) -> String {
        formatter.string(from: date)
    }

    /// A stored day as a date, so a picker opens on what is in the document.
    static func date(_ day: String) -> Date? {
        formatter.date(from: day)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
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
