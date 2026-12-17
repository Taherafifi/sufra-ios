import Foundation
import UIKit

/// كشف الحساب: what one officer owes, line by line, in the order the screen shows it.
/// The figures are the ones BalanceEngine already settles; this only names them and adds
/// them up for the paper he takes away.
enum StatementEngine {

    struct Line {
        let label: String
        let value: Double
        /// a running total rather than one of the parts
        let isTotal: Bool
    }

    struct MealLine {
        let date: String
        let name: String
        let amount: Double
    }

    /// المتبقي على الضباط and المستحق للضباط: only the positive balances are owed to the
    /// Mays, and only the negative ones are owed by it.
    static func totals(_ accounts: Accounts) -> (due: Double, credit: Double) {
        var due = 0.0
        var credit = 0.0
        for row in accounts.rows {
            if row.standing > 0 { due += row.standing }
            if row.standing < 0 { credit += -row.standing }
        }
        return (due, credit)
    }

    static func lines(_ row: AccountRow) -> [Line] {
        [
            Line(label: "أكله", value: row.own, isTotal: false),
            // two lines, not one: the incidentals never included his gas, and a statement that
            // says «نثرياته وغازُه» over a single figure invites the reader to check it against
            // the incidentals screen and find a different number
            Line(label: "نثرياته", value: row.incidentals, isTotal: false),
            Line(label: "غازُه", value: row.gas, isTotal: false),
            Line(label: "نصيب المدعوم", value: row.share - row.nc, isTotal: false),
            Line(label: "رصيد مرحّل ومبالغ افتتاحية", value: row.opening, isTotal: false),
            Line(label: "الإجمالي", value: row.total, isTotal: true),
            // المدفوع is a summary line, not one of the parts: the parts above add up to
            // الإجمالي, and the balance is what is left after this is taken off it
            Line(label: "المدفوع", value: row.paid, isTotal: true),
            // the fee is a prepayment against what he consumed, so it is a line of its own: without
            // it the statement's parts could not reach the figure at the bottom, and the paper he
            // takes away is the one that has to agree with the manager's screen
            Line(label: "أساسي الميس اللي دفعه", value: row.feePaid, isTotal: true),
            // what he took back when his settle was paid, on the same account: without it the parts
            // and the payments stop short of the figure at the bottom by the payout
            Line(label: "اللي أخده وقت التصفية", value: row.takenBack, isTotal: true),
            Line(label: row.standing >= 0 ? "المتبقي عليه" : "المتبقي له", value: abs(row.standing), isTotal: true)
        ]
    }

    /// Every meal he carries a share of, oldest first, with his own amount on it — and the guests he
    /// hosted as a line of their own, the same row صفحة الضابط adds. Without it «وجباته» stops short of
    /// «أكله» by exactly the guest he hosted, on the one document that leaves the building.
    static func meals(_ doc: BattalionData, officerID: String) -> [MealLine] {
        var out: [MealLine] = []
        let his = doc.meals.filter { $0.eaters.contains(officerID) }.sorted { $0.date < $1.date }
        for meal in his {
            let share = meal.sub ? 0 : MealEngine.share(meal, for: officerID)
            out.append(MealLine(date: meal.date, name: meal.name, amount: share))
            if let g = meal.guest, g.mode == "o", g.host == officerID, !meal.sub {
                let extra = ((MealEngine.guestCost(meal)) * 100).rounded() / 100
                if extra > 0 {
                    out.append(MealLine(date: meal.date,
                                        name: "ضيوف على حسابك (" + NumberText.plain(g.n) + ")",
                                        amount: extra))
                }
            }
        }
        return out
    }

    // MARK: - the paper

    /// A4 at 72 dpi, and the bands the page is drawn inside. Row heights are fixed, so the page
    /// count is known before the first stroke: «صفحة ١ من ٢» has to be printed on the page it
    /// belongs to, and a footer that says «1» on every page is worse than no footer.
    static let pageSize = CGSize(width: 595, height: 842)
    static let margin: CGFloat = 44
    static let topMargin: CGFloat = 44
    static let bottomBand: CGFloat = 84
    static let headerHeight: CGFloat = 100
    static let sectionHeight: CGFloat = 26
    static let tableHeaderHeight: CGFloat = 22
    static let rowHeight: CGFloat = 18
    static let gapHeight: CGFloat = 14

    static var contentWidth: CGFloat { pageSize.width - margin * 2 }
    static var contentBottom: CGFloat { pageSize.height - bottomBand }
    static var contentHeight: CGFloat { contentBottom - topMargin }

    /// One cell of a table row: what it says, the width it owns, and the edge it is pinned to.
    struct Cell {
        let text: String
        let width: CGFloat
        let align: NSTextAlignment
        let ltr: Bool
        let bold: Bool

        init(_ text: String, width: CGFloat, align: NSTextAlignment,
             ltr: Bool = false, bold: Bool = false) {
            self.text = text
            self.width = width
            self.align = align
            self.ltr = ltr
            self.bold = bold
        }
    }

    /// One thing on the page, with the height it takes. The sheet is built as a list of these and
    /// then packed into pages, so nothing is measured twice and nothing is drawn twice.
    enum Piece {
        case header
        case gap
        case section(String)
        case tableHeader([Cell])
        case row([Cell], total: Bool)
    }

    static func height(_ piece: Piece) -> CGFloat {
        switch piece {
        case .header: return headerHeight
        case .gap: return gapHeight
        case .section: return sectionHeight
        case .tableHeader: return tableHeaderHeight
        case .row: return rowHeight
        }
    }

    /// The weekday as the statement prints it, or empty when the stored date cannot be read.
    static func weekDay(_ day: String) -> String {
        let names = ["الأحد", "الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: day) else { return "" }
        let index = Calendar(identifier: .gregorian).component(.weekday, from: date) - 1
        guard index >= 0 && index < names.count else { return "" }
        return names[index]
    }

    /// What the meal table prints, total included. The figure at its foot is the sum of the rows
    /// above it, not a second copy of a number from the other table: a column that does not add up
    /// to its own total is worse than no column.
    static func mealTable(_ rows: [MealLine]) -> (rows: [MealLine], total: Double) {
        (rows, rows.reduce(0.0) { $0 + $1.amount })
    }

    /// The sheet, packed into pages. A section title or a table header is never left alone at the
    /// foot of a page: it travels with the first row it names.
    static func paginate(_ pieces: [Piece]) -> [[Piece]] {
        var pages: [[Piece]] = []
        var current: [Piece] = []
        var used: CGFloat = 0
        var columns: [Cell]? = nil

        func startPage(repeating header: [Cell]?) {
            pages.append(current)
            current = []
            used = 0
            // a table that runs onto another page keeps its column headers: rows without them are
            // figures nobody can name
            if let header {
                current.append(.tableHeader(header))
                used += tableHeaderHeight
            }
        }

        for (index, piece) in pieces.enumerated() {
            if case .tableHeader(let cells) = piece { columns = cells }
            var needed = height(piece)
            if index + 1 < pieces.count {
                switch piece {
                case .section, .tableHeader:
                    needed += height(pieces[index + 1])
                default:
                    break
                }
            }
            if used + needed > contentHeight && !current.isEmpty {
                var repeatHeader: [Cell]? = nil
                if case .row = piece { repeatHeader = columns }
                startPage(repeating: repeatHeader)
            }
            current.append(piece)
            used += height(piece)
        }
        if !current.isEmpty { pages.append(current) }
        return pages.isEmpty ? [[]] : pages
    }

    /// Everything the paper carries, in the order it is read.
    static func sheet(name: String, phone: String, row: AccountRow,
                      meals: [MealLine], periodFrom: String) -> [Piece] {
        let labelWidth = ((contentWidth * 0.62) * 100).rounded() / 100
        let figureWidth = contentWidth - labelWidth
        let dateWidth: CGFloat = 84
        let dayWidth: CGFloat = 64
        let shareWidth: CGFloat = 80
        let mealWidth = contentWidth - dateWidth - dayWidth - shareWidth

        var pieces: [Piece] = [.header]
        pieces.append(.tableHeader([
            Cell("البيان", width: labelWidth, align: .right),
            Cell("المبلغ بالجنيه", width: figureWidth, align: .left, ltr: true)
        ]))
        for line in lines(row) {
            pieces.append(.row([
                Cell(line.label, width: labelWidth, align: .right, bold: line.isTotal),
                Cell(NumberText.plain(line.value), width: figureWidth,
                     align: .left, ltr: true, bold: line.isTotal)
            ], total: line.isTotal))
        }
        if !meals.isEmpty {
            let table = mealTable(meals)
            pieces.append(.gap)
            pieces.append(.section("وجباته"))
            pieces.append(.tableHeader([
                Cell("التاريخ", width: dateWidth, align: .right, ltr: true),
                Cell("اليوم", width: dayWidth, align: .right),
                Cell("الوجبة", width: mealWidth, align: .right),
                Cell("نصيبه", width: shareWidth, align: .left, ltr: true)
            ]))
            for meal in table.rows {
                pieces.append(.row([
                    Cell(meal.date, width: dateWidth, align: .right, ltr: true),
                    Cell(weekDay(meal.date), width: dayWidth, align: .right),
                    Cell(meal.name, width: mealWidth, align: .right),
                    Cell(NumberText.plain(meal.amount), width: shareWidth, align: .left, ltr: true)
                ], total: false))
            }
            pieces.append(.row([
                Cell("الإجمالي", width: dateWidth + dayWidth + mealWidth, align: .right, bold: true),
                Cell(NumberText.plain(table.total), width: shareWidth,
                     align: .left, ltr: true, bold: true)
            ], total: true))
        }
        return pieces
    }

    /// The statement as a document a man can hand to a clerk: a header that says whose statement
    /// this is and for what period, the figures as a ruled two-column table, the meals as a ruled
    /// four-column table that adds up, and a footer with the page number and the two signatures.
    static func pdf(name: String, battalion: String, phone: String, row: AccountRow,
                    meals: [MealLine], today: String, periodFrom: String) -> Data {
        let pieces = sheet(name: name, phone: phone, row: row, meals: meals, periodFrom: periodFrom)
        let pages = paginate(pieces)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        return renderer.pdfData { context in
            for (index, page) in pages.enumerated() {
                context.beginPage()
                // a continuation sheet says what it is in the margin above the table: a loose
                // second page with no header reads as somebody else's paper
                if index > 0 {
                    text("كشف حساب " + name + " — تابع",
                         in: CGRect(x: margin, y: 18, width: contentWidth, height: 14),
                         size: 9, grey: true)
                    rule(from: margin, to: margin + contentWidth, at: 36, weight: 0.6)
                }
                var y = topMargin
                for piece in page {
                    draw(piece, at: y, name: name, phone: phone, battalion: battalion,
                         today: today, periodFrom: periodFrom)
                    y += height(piece)
                }
                drawFooter(page: index + 1, total: pages.count, name: name,
                           battalion: battalion, last: index == pages.count - 1)
            }
        }
    }

    // MARK: - ink

    private static func ink(size: CGFloat, bold: Bool, align: NSTextAlignment,
                            ltr: Bool, grey: Bool) -> [NSAttributedString.Key: Any] {
        let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.baseWritingDirection = ltr ? .leftToRight : .rightToLeft
        style.lineBreakMode = .byTruncatingTail
        return [
            .font: font,
            .paragraphStyle: style,
            .foregroundColor: grey ? UIColor(white: 0.35, alpha: 1) : UIColor.black
        ]
    }

    private static func text(_ value: String, in rect: CGRect, size: CGFloat, bold: Bool = false,
                             align: NSTextAlignment = .right, ltr: Bool = false, grey: Bool = false) {
        let attributes = ink(size: size, bold: bold, align: align, ltr: ltr, grey: grey)
        (value as NSString).draw(in: rect, withAttributes: attributes)
    }

    private static func rule(from x: CGFloat, to x2: CGFloat, at y: CGFloat, weight: CGFloat) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: x2, y: y))
        path.lineWidth = weight
        UIColor.black.setStroke()
        path.stroke()
    }

    private static func band(_ shade: CGFloat, at y: CGFloat, height: CGFloat) {
        UIColor(white: shade, alpha: 1).setFill()
        UIBezierPath(rect: CGRect(x: margin, y: y, width: contentWidth, height: height)).fill()
    }

    private static func draw(_ piece: Piece, at y: CGFloat, name: String, phone: String,
                             battalion: String, today: String, periodFrom: String) {
        switch piece {
        case .header:
            drawHeader(at: y, name: name, phone: phone, battalion: battalion,
                       today: today, periodFrom: periodFrom)
        case .gap:
            break
        case .section(let title):
            text(title, in: CGRect(x: margin, y: y + 4, width: contentWidth, height: 18),
                 size: 12, bold: true)
            rule(from: margin, to: margin + contentWidth, at: y + 23, weight: 0.6)
        case .tableHeader(let cells):
            band(0.92, at: y, height: tableHeaderHeight)
            drawCells(cells, at: y, size: 10, bold: true)
            rule(from: margin, to: margin + contentWidth, at: y + tableHeaderHeight, weight: 0.8)
        case .row(let cells, let total):
            if total {
                // the heavier rule is what makes the total read as a total
                rule(from: margin, to: margin + contentWidth, at: y + 0.5, weight: 1.1)
            }
            drawCells(cells, at: y, size: 11, bold: total)
            if !total {
                rule(from: margin, to: margin + contentWidth, at: y + rowHeight, weight: 0.35)
            }
        }
    }

    private static func drawCells(_ cells: [Cell], at y: CGFloat, size: CGFloat, bold: Bool) {
        var x = margin + contentWidth      // the sheet reads right to left
        for cell in cells {
            x -= cell.width
            let rect: CGRect
            if cell.align == .left {
                rect = CGRect(x: x + 6, y: y + 4, width: cell.width - 6, height: rowHeight - 2)
            } else {
                rect = CGRect(x: x, y: y + 4, width: cell.width - 6, height: rowHeight - 2)
            }
            text(cell.text, in: rect, size: size, bold: bold || cell.bold,
                 align: cell.align, ltr: cell.ltr)
        }
    }

    private static func drawHeader(at y: CGFloat, name: String, phone: String, battalion: String,
                                   today: String, periodFrom: String) {
        text(battalion, in: CGRect(x: margin, y: y, width: contentWidth, height: 20),
             size: 15, bold: true)
        text("كشف حساب", in: CGRect(x: margin, y: y + 20, width: contentWidth, height: 30),
             size: 22, bold: true)
        let who = phone.isEmpty ? name : name + " - " + phone
        text("الضابط: " + who, in: CGRect(x: margin, y: y + 54, width: contentWidth, height: 16),
             size: 11.5)
        let from = periodFrom.isEmpty ? "أول الشهر" : periodFrom
        text("الفترة: من " + from + " إلى " + today,
             in: CGRect(x: margin, y: y + 70, width: contentWidth, height: 16), size: 11)
        text("صدر في " + today, in: CGRect(x: margin, y: y + 86, width: contentWidth, height: 12),
             size: 9, grey: true)
        rule(from: margin, to: margin + contentWidth, at: y + 97, weight: 1.0)
    }

    private static func drawFooter(page: Int, total: Int, name: String,
                                   battalion: String, last: Bool) {
        let top = pageSize.height - bottomBand
        rule(from: margin, to: margin + contentWidth, at: top, weight: 0.8)
        text(battalion + " - كشف حساب " + name,
             in: CGRect(x: margin, y: top + 4, width: contentWidth, height: 13),
             size: 8.5, grey: true)
        if last {
            // the two lines a clerk asks for, on the page that carries the figures
            // read right to left, the officer signs first and the manager countersigns
            let lineY = top + 38
            let x = margin + contentWidth - 150
            rule(from: x, to: x + 150, at: lineY, weight: 0.6)
            text("توقيع الضابط", in: CGRect(x: x, y: lineY + 2, width: 150, height: 12),
                 size: 8.5, align: .center, grey: true)
            rule(from: margin, to: margin + 150, at: lineY, weight: 0.6)
            text("توقيع مسؤول الميس", in: CGRect(x: margin, y: lineY + 2, width: 150, height: 12),
                 size: 8.5, align: .center, grey: true)
        }
        let number = "صفحة " + NumberText.plain(Double(page)) + " من " + NumberText.plain(Double(total))
        text(number, in: CGRect(x: margin, y: pageSize.height - 24, width: contentWidth, height: 13),
             size: 9, align: .center, grey: true)
    }
}
