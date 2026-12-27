import SwiftUI
import UIKit

/// The pieces the thirty-eight "بعد" panels are built from.
///
/// Each panel is the same handful of shapes rearranged: a maroon card that leads the screen, a
/// white card holding rows, a row of a name and a figure, a section header with a bar, a dashed
/// empty state, the two buttons, an amount row, a chip, and a field with its label above it.
/// They live here once, so a change to the shape is a change in one file and no screen carries
/// its own copy.
///
/// Colours come only from `Theme`. Nothing here computes a figure, decides a rule, or formats a
/// number on its own: a caller passes the figure already worked out by the engine, as text.
/// `ScreenKit` keeps the older helpers (CardBox, MoneyLine, FieldRow, PrimaryButton); these are
/// the shapes the new designs need and that the old helpers do not draw.

// MARK: - Hero card

/// The maroon card at the top of a screen: the gold ornament, an optional title with a gold rule,
/// then figures.
///
/// The ornament is the design's own and it was missing from the whole build: every maroon card was
/// a flat block with a gold hairline, which is what made even the screens that had been rebuilt read
/// as unchanged. It is drawn once, here, so every screen that shows a maroon card carries it and no
/// screen draws its own copy.
struct HeroCard<Content: View>: View {
    private let title: String?
    private let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(spacing: 8) {
                    GoldRule(width: 3, height: 13)
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.gold)
                    Spacer(minLength: 0)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Theme.panel)
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(colors: [Color.white.opacity(0.07), Color.black.opacity(0.10)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading)
                    )
                HeroOrnament()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.gold.opacity(0.22), lineWidth: 1)
        )
    }
}

/// The design's gold ornament: a corner flourish, and nothing more.
///
/// Three pieces, all of them the panel's: a soft shape behind, offset down and to the right so the
/// corner has depth; the wash, which is light at the corner and fades as it moves in, so the arc
/// reads as the boundary of a soft light rather than a line on a flat colour; and the arc itself,
/// a thin gold line with a fainter one parallel to it on the side toward the middle of the card.
///
/// The arc passes through the top edge 0.38 of the way along and the side edge 0.62 of the way down,
/// which is where the panel draws it. Two points alone leave a family of circles, so the centre is
/// the point on that family nearest the card's corner: the corner projected onto the perpendicular
/// bisector of the two crossings. That keeps the panel's tight bend, and a wider or shorter card
/// bends the same way instead of drawing a bigger, flatter circle.
struct HeroOrnament: View {
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = max(geo.size.height, 1)
            // the two points the panel's arc passes through
            let topX = 0.38 * width
            let sideY = 0.62 * height
            // the perpendicular bisector of those two points, as a direction
            let midX = topX / 2
            let midY = sideY / 2
            let spanX = sideY
            let spanY = topX
            let length = max(hypot(spanX, spanY), 1)
            // how far along that bisector the corner point sits: the centre nearest the corner
            let cornerX = 0.08 * width
            let cornerY = 0.10 * height
            let alongX = (cornerX - midX) * spanX
            let alongY = (cornerY - midY) * spanY
            let along = (alongX + alongY) / length
            let centreX = midX + along * spanX / length
            let centreY = midY + along * spanY / length
            let centre = CGPoint(x: centreX, y: centreY)
            let radius = hypot(topX - centreX, centreY)
            ZStack {
                // the soft shape behind, down and to the right of the arc
                Circle()
                    .fill(Theme.gold.opacity(0.035))
                    .frame(width: radius * 2.14, height: radius * 2.14)
                    .position(x: centre.x + width * 0.03, y: centre.y + height * 0.06)
                // the wash: light at the corner, fading in, cut to the circle
                Rectangle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [Theme.gold.opacity(0.20),
                                                        Theme.gold.opacity(0.07),
                                                        Theme.gold.opacity(0.0)]),
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: max(radius * 1.35, 1)
                        )
                    )
                    .mask(
                        Circle()
                            .frame(width: radius * 2, height: radius * 2)
                            .position(centre)
                    )
                Circle()
                    .stroke(Theme.gold.opacity(0.34), lineWidth: 1)
                    .frame(width: radius * 2, height: radius * 2)
                    .position(centre)
                Circle()
                    .stroke(Theme.gold.opacity(0.13), lineWidth: 1)
                    .frame(width: (radius + 9) * 2, height: (radius + 9) * 2)
                    .position(centre)
            }
        }
        // The ornament is a shape in a corner, not a run of text, so it is laid out left to right
        // whatever the page's direction is. Without this the card's RTL mirroring moved the whole
        // flourish to the other corner: every panel draws the arc in the TOP-LEFT, and every card
        // in the app was drawing it in the top-right. Fixing it here keeps the text inside the card
        // reading right to left, which flipping the card's direction would have broken.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
    }
}

/// The gold ornament: a short bar beside a hero title, or a hairline across a hero card.
struct GoldRule: View {
    var width: CGFloat? = 3
    var height: CGFloat = 13

    var body: some View {
        Group {
            if let width {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(Theme.gold)
                    .frame(width: width, height: height)
            } else {
                Rectangle()
                    .fill(Theme.gold.opacity(0.35))
                    .frame(height: height)
            }
        }
    }
}

/// One figure on a maroon card: a quiet caption, the figure, and its unit in gold.
struct HeroFigure: View {
    let caption: String
    let value: String
    var unit: String? = nil
    var tint: Color = Theme.onPanel
    var big: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption)
                .font(.system(size: 12))
                .foregroundColor(Theme.onPanel.opacity(0.78))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(.system(size: big ? 38 : 22, weight: .heavy))
                    .foregroundColor(tint)
                    .environment(\.layoutDirection, .leftToRight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.gold)
                }
            }
        }
    }
}

/// Two figures side by side on one maroon card, split by a gold hairline.
struct HeroPair: View {
    let firstCaption: String
    let firstValue: String
    let secondCaption: String
    let secondValue: String
    var firstTint: Color = Theme.onPanel
    var secondTint: Color = Theme.onPanel

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            HeroFigure(caption: firstCaption, value: firstValue, tint: firstTint, big: false)
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle()
                .fill(Theme.gold.opacity(0.25))
                .frame(width: 1, height: 36)
                .padding(.horizontal, 12)
            HeroFigure(caption: secondCaption, value: secondValue, tint: secondTint, big: false)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A grid of small figures on one maroon card, two to a line.
struct HeroGrid: View {
    struct Cell: Identifiable {
        let caption: String
        let value: String
        var tint: Color = Theme.onPanel

        /// الهوية من المحتوى: `UUID()` كانت بتتعمل كل رسمة، فالشبكة بتشوف كل خلية كأنها جديدة
        /// وبتعيد بناءها كل مرة (ومعاها الأنيميشن والتمرير). العنوان والقيمة هما اللي بيميزوا
        /// الخلية، ونفس الخلية بتحافظ على هويتها طول ما محتواها زي ما هو.
        var id: String { caption + "\u{1}" + value }
    }

    let cells: [Cell]

    private var rows: [[Cell]] {
        stride(from: 0, to: cells.count, by: 2).map {
            Array(cells[$0..<min($0 + 2, cells.count)])
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                HStack(alignment: .top, spacing: 12) {
                    ForEach(row) { cell in
                        HeroFigure(caption: cell.caption, value: cell.value, tint: cell.tint, big: false)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if row.count == 1 {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

// MARK: - White card

/// A white card on the page: an optional small title above, an optional quiet trailing word.
struct WhiteCard<Content: View>: View {
    private let title: String?
    private let trailing: String?
    private let content: Content

    init(_ title: String? = nil, trailing: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if title != nil || trailing != nil {
                HStack(spacing: 6) {
                    if let title {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                    }
                    Spacer(minLength: 0)
                    if let trailing {
                        Text(trailing)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }
}

// MARK: - List row

/// One row of a list: a name (and a quiet note under it) on the right, a chip and a figure on
/// the left. A hairline closes the row unless the caller says it is the last one.
struct KitRow: View {
    let name: String
    var note: String? = nil
    var figure: String? = nil
    var unit: String? = nil
    var chip: String? = nil
    var chipTint: Color = Theme.terra
    var figureTint: Color = Theme.label
    /// A single letter or two drawn in a dark circle, as حسابي and حساب الأشخاص do.
    var initial: String? = nil
    var divider: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let initial {
                    Text(initial)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.onPanel)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.panel))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.label)
                    if let note {
                        Text(note)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }
                Spacer(minLength: 8)
                if let chip {
                    Chip(chip, tint: chipTint)
                }
                if let figure {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(figure)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(figureTint)
                            .environment(\.layoutDirection, .leftToRight)
                        if let unit {
                            Text(unit)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                    }
                }
            }
            .padding(.vertical, 10)
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
            }
        }
    }
}

// MARK: - Section header

/// A section header: a short bar and a small title.
struct SectionHead: View {
    let title: String
    var tint: Color = Theme.terra
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(tint)
                .frame(width: 3, height: 12)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(tint)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
        }
    }
}

// MARK: - Empty state

/// The dashed card that says a list is empty, with an optional green tick for a good empty.
struct EmptyState: View {
    let line: String
    var tick: Bool = false

    var body: some View {
        VStack(spacing: 8) {
            if tick {
                Text("✓")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.green)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.green.opacity(0.14)))
            }
            Text(line)
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundColor(Theme.hairline)
        )
    }
}

// MARK: - Buttons

/// The outlined button that sits beside a filled one.
struct SecondaryButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.terra.opacity(enabled ? 1 : 0.4))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Theme.terra.opacity(enabled ? 0.45 : 0.2), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// The soft red button for leaving or deleting, filled faintly so it reads as a warning.
struct DangerButton: View {
    let title: String
    var filled: Bool = false
    /// زرار الخطر كان مالوش حالة تعطيل، فشاشات الحذف ما كانتش تقدر تقفله أثناء الشغل
    var enabled: Bool = true
    let action: () -> Void

    /// The three colours worked out before the body, so the button's expression carries no
    /// ternaries at all (row_check).
    private var titleColour: Color { enabled ? Theme.red : Theme.red.opacity(0.45) }
    private var fillColour: Color { filled ? Theme.red.opacity(0.12) : Theme.card }
    private var strokeColour: Color {
        Theme.red.opacity(enabled ? (filled ? 0.35 : 0.45) : 0.2)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(titleColour)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(fillColour)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(strokeColour, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - Amount row

/// A labelled figure. `total` gives it the tan band the panels use for a sum.
struct AmountRow: View {
    let label: String
    let figure: String
    var unit: String? = nil
    var total: Bool = false
    var tint: Color = Theme.terra

    var body: some View {
        if total {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                labelView(weight: .semibold, size: 14, colour: Theme.label)
                Spacer(minLength: 8)
                figureView(size: 16, weight: .bold, colour: tint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
        } else {
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    labelView(weight: .regular, size: 14, colour: Theme.muted)
                    Spacer(minLength: 8)
                    figureView(size: 15, weight: .semibold, colour: tint)
                }
                .padding(.vertical, 9)
            }
        }
    }

    private func labelView(weight: Font.Weight, size: CGFloat, colour: Color) -> some View {
        Text(label)
            .font(.system(size: size, weight: weight))
            .foregroundColor(colour)
    }

    private func figureView(size: CGFloat, weight: Font.Weight, colour: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(figure)
                .font(.system(size: size, weight: weight))
                .foregroundColor(colour)
                .environment(\.layoutDirection, .leftToRight)
            if let unit {
                Text(unit)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
        }
    }
}

// MARK: - Chip

/// A small capsule badge: «معتمد», «مالك», «عليه ١٢٠».
struct Chip: View {
    let text: String
    var tint: Color = Theme.terra

    init(_ text: String, tint: Color = Theme.terra) {
        self.text = text
        self.tint = tint
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.12)))
    }
}

// MARK: - Field

/// A field with its label above it, the shape الإعدادات and رصيد البداية use.
struct LabeledField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var keyboard: UIKeyboardType = .default
    var multiline: Bool = false
    var note: String? = nil
    /// A name the UI tests can hold on to. The label alone is not enough: «المبلغ» sits on three
    /// different cards, and a field's order changes the moment a card is added.
    var id: String? = nil
    /// The sentence that stops the write, in red under the box (item 44): it names the box, shows
    /// the shape, and says why. Nil while what is typed is a figure or the box is empty.
    var hint: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.muted)
            Group {
                if multiline {
                    TextEditor(text: $text)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 64)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                        .accessibilityIdentifier(id ?? label)
                }
            }
            .font(.system(size: 14))
            .foregroundColor(Theme.label)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.card2))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            if let note {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            NumberHint(sentence: hint, alignment: .leading)
        }
    }
}

// MARK: - Supporting controls

/// The segmented control at the top of a list: «الكل / ملاحظات / المفتوح».
struct PillTabs: View {
    let tabs: [String]
    @Binding var selected: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    selected = index
                } label: {
                    Text(tabs[index])
                        .font(.system(size: 12, weight: index == selected ? .semibold : .regular))
                        .foregroundColor(index == selected ? Theme.onAction : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(index == selected ? Theme.action : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }
}

/// The search pill the lists use above their rows.
struct SearchField: View {
    @Binding var text: String
    var placeholder: String = "دوّر"

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            TextField(placeholder, text: $text)
                .font(.system(size: 14))
                .foregroundColor(Theme.label)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Capsule().fill(Theme.card2))
        .overlay(
            Capsule().stroke(Theme.hairline, lineWidth: 1)
        )
    }
}

/// A note card that carries one sentence and a tone: the gold reminder, the red warning,
/// the green all-clear.
struct StatusCard<Content: View>: View {
    enum Tone {
        case info, warn, bad, good

        var colour: Color {
            switch self {
            case .info: return Theme.terra
            case .warn: return Theme.gold
            case .bad: return Theme.red
            case .good: return Theme.green
            }
        }

        var icon: String {
            switch self {
            case .info: return "info.circle.fill"
            case .warn: return "exclamationmark.triangle.fill"
            case .bad: return "xmark.octagon.fill"
            case .good: return "checkmark.seal.fill"
            }
        }
    }

    let tone: Tone
    var title: String? = nil
    private let content: Content

    init(_ tone: Tone, title: String? = nil, @ViewBuilder content: () -> Content) {
        self.tone = tone
        self.title = title
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: tone.icon)
                .font(.system(size: 14))
                .foregroundColor(tone.colour)
            VStack(alignment: .leading, spacing: 4) {
                if let title {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(tone.colour)
                }
                content
                    .font(.system(size: 12))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(tone.colour.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(tone.colour.opacity(0.28), lineWidth: 1)
        )
    }
}

// MARK: - Placing a card on the page

extension View {
    /// A card sitting on the page inside a `ScreenList`: no row background, no separator, and the
    /// gap the panels show between one card and the next.
    func kitRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14))
    }
}

/// A sentence inside a maroon card, on its own lighter band: the arithmetic the figure above it
/// came from, printed where the reader can check it.
struct HeroNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.onPanel.opacity(0.9))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.onPanel.opacity(0.10)))
    }
}

/// A sentence in a cream inset, inside a white card: the equation printed under a total.
struct InsetNote: View {
    let text: String
    var tint: Color = Theme.label

    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundColor(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
    }
}

/// A section in the new shape: the bar-and-title head, then one white card holding its rows.
/// The rows keep their own words and their own figures; only the container is new, so a screen
/// already built on `ScreenList` takes the new shape without its content being rewritten.
struct KitSection<Content: View>: View {
    private let title: String?
    private let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                SectionHead(title: title)
            }
            WhiteCard {
                content
            }
        }
        .kitRow()
    }
}

// MARK: - Quiet head, hairline, meal nudge

/// A group title with no bar and no tint: the panel writes «اختصارات», «أرقام الفترة», «الميزان»
/// and «التقفيل» this way, and a `SectionHead` with its bar reads as a heading for a screen
/// rather than for a group of cards. `trailing` carries a small figure on the left when the group
/// has one to show.
struct QuietHead: View {
    let title: String
    var trailing: String? = nil
    var trailingID: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier(trailingID ?? "")
            }
        }
    }
}

/// The hairline that closes a band inside a card.
struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}

/// The amber card that names a meal nobody has written down: the icon on the right, the sentence,
/// and the one small button that writes it on the left. الرئيسية and تقفيل اليوم both carry it, so
/// it is drawn once here.
struct MealNudge: View {
    let title: String
    let note: String
    let button: String
    var buttonID: String = "meal.nudge"
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 15))
                .foregroundColor(Theme.gold)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(note)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            Spacer(minLength: 6)
            Button(action: action) {
                Text(button)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Theme.action))
            }
            // **borderless مش plain.** زرار جوه صف في List بياخد الدوسة على الصف كله، والزرار
            // نفسه مابيتنفّذش (نفس اللي حصل مع «اقفل اليوم» في Items44Batch3:185). «سجّل فطار»
            // في شاشة التقفيل كان في نفس الوضع: بيبان ومابيدوسش.
            .buttonStyle(.borderless)
            .accessibilityIdentifier(buttonID)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gold.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.gold.opacity(0.30), lineWidth: 1)
        )
    }
}

/// A labelled field the way the design panels draw a form: the label above, the control inside its
/// own outlined box. الصرف uses it for every input, so a man filling the form sees one box per
/// question instead of a name on the right and a control on the left.
struct BoxedField<Content: View>: View {
    let label: String
    let content: Content

    /// Explicit, so the builder applies to the call site without relying on how the memberwise
    /// initialiser treats an attributed stored property.
    init(label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Theme.hairline, lineWidth: 1)
                )
        }
        .padding(.vertical, 2)
    }
}

/// ١٤٦ — سطر «بيحمّل». الشاشات كانت بتقول «مفيش …» وهي لسه بتجيب البيانات، فالشاشة بتبان فاضية
/// وهي شغالة. السطر ده بياخد مكان سطر الفراغ لحد ما التحميل يخلص.
struct LoadingRow: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView().tint(Theme.terra)
            Text("بيحمّل...")
                .font(.system(size: 13))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("loading.row")
    }
}
