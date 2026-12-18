import UIKit

/// The statement on paper, laid out the way the web app lays it out: the same blocks in the same
/// order, real bordered tables, and pagination of its own.
///
/// The web renders the same HTML through html2canvas, which rasters it: the text is a picture, the
/// tops of the letters get sliced, and a scrollbar is drawn into the sheet. Nothing here copies
/// that. Every character on this page is drawn as text, and the page breaks are ours: a row is
/// never cut in half, a continuation page repeats its column headers, and a section title travels
/// with the first row it names.
enum StatementPaper {

    // MARK: - the sheet

    static let pageSize = CGSize(width: 595.2, height: 841.9)   // A4 at 72 dpi
    static let margin: CGFloat = 18                             // 6.35mm
    static var contentWidth: CGFloat { pageSize.width - margin * 2 }
    static var contentBottom: CGFloat { pageSize.height - margin }

    // the web's CSS, at 1px = 0.75pt
    static let h1Size: CGFloat = 13.5       // 18px
    static let h2Size: CGFloat = 10.5       // 14px
    static let baseSize: CGFloat = 9.75     // 13px
    static let tableSize: CGFloat = 8.6     // 11.5px
    static let smallSize: CGFloat = 8.25    // 11px
    static let padV: CGFloat = 3            // 4px
    static let padH: CGFloat = 4.5          // 6px
    static let border: CGFloat = 0.75       // 1px
    static let lineHeight: CGFloat = 1.5

    static let ink = UIColor.black
    static let grey = UIColor(white: 0.45, alpha: 1)
    static let owed = UIColor(red: 0.66, green: 0.22, blue: 0.16, alpha: 1)     // #a8382a
    static let credit = UIColor(red: 0.17, green: 0.42, blue: 0.25, alpha: 1)   // #2b6b3f
    static let rule = UIColor(white: 0.725, alpha: 1)                           // #b9b9b9
    static let stripRule = UIColor(white: 0.54, alpha: 1)                       // #8a8a8a
    static let band = UIColor(white: 0.933, alpha: 1)                           // #eee
    static let stripFill = UIColor(white: 0.965, alpha: 1)                      // #f6f6f6

    // MARK: - text

    /// One line of a cell. A cell holds several: the date over its time, the meal over its kind.
    struct Run {
        let text: String
        var size: CGFloat = tableSize
        var bold: Bool = false
        var grey: Bool = false
        var color: UIColor? = nil

        init(_ text: String, size: CGFloat = StatementPaper.tableSize, bold: Bool = false,
             grey: Bool = false, color: UIColor? = nil) {
            self.text = text
            self.size = size
            self.bold = bold
            self.grey = grey
            self.color = color
        }
    }

    struct Cell {
        var runs: [Run]
        /// how many columns this cell covers, the way the web's colspan does
        var span: Int = 1

        init(_ runs: [Run], span: Int = 1) {
            self.runs = runs
            self.span = span
        }
        init(_ text: String, bold: Bool = false, span: Int = 1) {
            self.runs = [Run(text, bold: bold)]
            self.span = span
        }
    }

    struct Row {
        var cells: [Cell]
        var total: Bool = false

        init(_ cells: [Cell], total: Bool = false) {
            self.cells = cells
            self.total = total
        }
    }

    struct Table {
        /// column widths as fractions of the content width, right to left
        var fractions: [CGFloat]
        var header: [Cell]?
        var rows: [Row]
    }

    enum Block {
        case h1(String)
        case strip(String, String)
        case note(String)
        case greenNote(String)
        case h2(String)
        case table(Table)
        case closing(String)
    }

    // MARK: - measuring

    private static func attributes(_ run: Run, align: NSTextAlignment = .right) -> [NSAttributedString.Key: Any] {
        let font = run.bold ? UIFont.boldSystemFont(ofSize: run.size) : UIFont.systemFont(ofSize: run.size)
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.baseWritingDirection = .rightToLeft
        style.lineHeightMultiple = lineHeight
        style.lineBreakMode = .byWordWrapping
        return [.font: font,
                .paragraphStyle: style,
                .foregroundColor: run.color ?? (run.grey ? grey : ink)]
    }

    static func textHeight(_ runs: [Run], width: CGFloat) -> CGFloat {
        guard width > 1 else { return 0 }
        return runs.reduce(0) { total, run in
            let box = (run.text as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: attributes(run), context: nil)
            return total + ceil(box.height)
        }
    }

    static func cellHeight(_ cell: Cell, width: CGFloat) -> CGFloat {
        textHeight(cell.runs, width: width - padH * 2) + padV * 2
    }

    /// The width of each column, in points, right to left.
    static func columns(_ table: Table) -> [CGFloat] {
        let total = table.fractions.reduce(0, +)
        guard total > 0 else { return [] }
        return table.fractions.map { contentWidth * $0 / total }
    }

    static func rowHeight(_ row: Row, table: Table) -> CGFloat {
        let widths = columns(table)
        var height: CGFloat = 0
        var index = 0
        for cell in row.cells {
            var span = 0
            for _ in 0..<max(1, cell.span) where index + span < widths.count {
                span += 1
            }
            let width = widths[index..<min(widths.count, index + span)].reduce(0, +)
            height = max(height, cellHeight(cell, width: width))
            index += max(1, span)
        }
        return height
    }

    // MARK: - the page

    /// One thing to draw, with the height it takes.
    enum Piece {
        case h1(String)
        case strip(String, String)
        case note(String, green: Bool)
        case h2(String)
        case header([Cell], Table)
        case row(Row, Table)
        case closing(String)

        /// الارتفاع المقيس للنص، مش سطر واحد ثابت: عنوان طويل كان بياخد ارتفاع سطر ويركب على
        /// اللي تحته، وملاحظة بتلف سطرين كانت بتتكتب فوق السطر اللي بعدها.
        var height: CGFloat {
            switch self {
            case .h1(let text):
                return StatementPaper.textHeight([Run(text, size: StatementPaper.h1Size, bold: true)],
                                                 width: StatementPaper.contentWidth) + 10
            case .strip(let left, let right):
                let half = (StatementPaper.contentWidth - StatementPaper.padH * 2) / 2
                let tall = max(StatementPaper.textHeight([Run(left, size: StatementPaper.baseSize)], width: half),
                               StatementPaper.textHeight([Run(right, size: StatementPaper.baseSize)], width: half))
                return tall + StatementPaper.padV * 2 + 8
            case .note(let text, _):
                return StatementPaper.textHeight([Run(text, size: StatementPaper.baseSize)],
                                                 width: StatementPaper.contentWidth) + 5
            case .h2(let text):
                return StatementPaper.textHeight([Run(text, size: StatementPaper.h2Size, bold: true)],
                                                 width: StatementPaper.contentWidth) + 10
            case .header(_, let table): return rowHeight(Row(headerCells(table)), table: table)
            case .row(let row, let table): return rowHeight(row, table: table)
            case .closing(let text):
                return StatementPaper.textHeight([Run(text, size: StatementPaper.baseSize)],
                                                 width: StatementPaper.contentWidth) + 10
            }
        }
    }

    private static func headerCells(_ table: Table) -> [Cell] {
        table.header ?? []
    }

    private static func flatten(_ blocks: [Block]) -> [Piece] {
        var out: [Piece] = []
        for block in blocks {
            switch block {
            case .h1(let text): out.append(.h1(text))
            case .strip(let left, let right): out.append(.strip(left, right))
            case .note(let text): out.append(.note(text, green: false))
            case .greenNote(let text): out.append(.note(text, green: true))
            case .h2(let text): out.append(.h2(text))
            case .closing(let text): out.append(.closing(text))
            case .table(let table):
                if let header = table.header, !header.isEmpty {
                    out.append(.header(header, table))
                }
                for row in table.rows { out.append(.row(row, table)) }
            }
        }
        return out
    }

    /// Pack the pieces into pages. A row is never split; a table that continues repeats its column
    /// headers; a title never ends a page with nothing under it.
    ///
    /// الهيدر اللي بيتكرر هو هيدر **الجدول اللي الصف بتاعه**، مش آخر هيدر اتشاف في الورقة.
    /// «آخر هيدر» كانت بتخلي صف في جدول مالوش هيدر (جدول الحساب) ياخد هيدر الجدول اللي قبله —
    /// يعني صف حساب بيتطبع تحته «النثريات».
    static func paginate(_ blocks: [Block]) -> [[Piece]] {
        let pieces = flatten(blocks)
        var pages: [[Piece]] = []
        var current: [Piece] = []
        var used: CGFloat = 0

        func startPage(repeating header: Piece?) {
            pages.append(current)
            current = []
            used = 0
            if let header, case .header = header {
                current.append(header)
                used += header.height
            }
        }

        for (index, piece) in pieces.enumerated() {
            var needed = piece.height
            if index + 1 < pieces.count {
                switch piece {
                case .h2, .header:
                    needed += pieces[index + 1].height
                default:
                    break
                }
            }
            if used + needed > contentBottom - margin && !current.isEmpty {
                var repeatHeader: Piece? = nil
                if case .row(_, let table) = piece, let header = table.header, !header.isEmpty {
                    repeatHeader = .header(header, table)
                }
                startPage(repeating: repeatHeader)
            }
            current.append(piece)
            used += piece.height
        }
        if !current.isEmpty { pages.append(current) }
        return pages.isEmpty ? [[]] : pages
    }

    // MARK: - ink

    static func pdf(_ blocks: [Block]) -> Data {
        let pages = paginate(blocks)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        return renderer.pdfData { context in
            for page in pages {
                context.beginPage()
                var y = margin
                for piece in page {
                    draw(piece, at: y)
                    y += piece.height
                }
            }
        }
    }

    private static func drawText(_ runs: [Run], in rect: CGRect, align: NSTextAlignment = .right) {
        var y = rect.minY
        for run in runs {
            let box = (run.text as NSString).boundingRect(
                with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: attributes(run, align: align), context: nil)
            let height = ceil(box.height)
            (run.text as NSString).draw(
                with: CGRect(x: rect.minX, y: y, width: rect.width, height: height),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: attributes(run, align: align), context: nil)
            y += height
        }
    }

    private static func fill(_ rect: CGRect, _ color: UIColor) {
        color.setFill()
        UIRectFill(rect)
    }

    private static func stroke(_ rect: CGRect, weight: CGFloat = border, color: UIColor = rule) {
        color.setStroke()
        let path = UIBezierPath(rect: rect)
        path.lineWidth = weight
        path.stroke()
    }

    private static func line(from x: CGFloat, to x2: CGFloat, at y: CGFloat,
                             weight: CGFloat = border, color: UIColor = rule) {
        color.setStroke()
        let path = UIBezierPath()
        path.move(to: CGPoint(x: x, y: y))
        path.addLine(to: CGPoint(x: x2, y: y))
        path.lineWidth = weight
        path.stroke()
    }

    private static func draw(_ piece: Piece, at y: CGFloat) {
        switch piece {
        case .h1(let text):
            drawText([Run(text, size: h1Size, bold: true)],
                     in: CGRect(x: margin, y: y, width: contentWidth, height: piece.height))
        case .strip(let left, let right):
            let box = CGRect(x: margin, y: y, width: contentWidth, height: piece.height - 8)
            fill(box, stripFill)
            stroke(box, color: stripRule)
            let inner = box.insetBy(dx: padH, dy: padV)
            let half = inner.width / 2
            // space-between, read right to left: the first span sits at the right edge, the second
            // at the left, which is where the web's flex row puts them
            drawText([Run(left, size: baseSize)],
                     in: CGRect(x: inner.minX + half, y: inner.minY, width: half, height: inner.height))
            drawText([Run(right, size: baseSize)],
                     in: CGRect(x: inner.minX, y: inner.minY, width: half, height: inner.height),
                     align: .left)
        case .note(let text, let green):
            drawText([Run(text, size: baseSize, color: green ? credit : ink)],
                     in: CGRect(x: margin, y: y, width: contentWidth, height: piece.height))
        case .h2(let text):
            drawText([Run(text, size: h2Size, bold: true)],
                     in: CGRect(x: margin, y: y + 6, width: contentWidth, height: piece.height))
        case .header(let cells, let table):
            drawRow(Row(cells, total: false), table: table, at: y, shade: true, topEdge: true)
        case .row(let row, let table):
            drawRow(row, table: table, at: y, shade: row.total)
        case .closing(let text):
            drawText([Run(text, size: baseSize)],
                     in: CGRect(x: margin, y: y + 6, width: contentWidth, height: piece.height))
        }
    }

    private static func drawRow(_ row: Row, table: Table, at y: CGFloat, shade: Bool,
                                topEdge: Bool = false) {
        let widths = columns(table)
        let height = rowHeight(row, table: table)
        if shade { fill(CGRect(x: margin, y: y, width: contentWidth, height: height), band) }
        if topEdge {
            line(from: margin, to: margin + contentWidth, at: y, weight: border, color: rule)
        }
        // one line per edge: a rectangle per cell would double every shared border and the inside
        // of the table would read heavier than its outside
        var x = margin + contentWidth          // the sheet reads right to left
        var index = 0
        for cell in row.cells {
            var span = 0
            for _ in 0..<max(1, cell.span) where index + span < widths.count { span += 1 }
            let width = widths[index..<min(widths.count, index + span)].reduce(0, +)
            let box = CGRect(x: x - width, y: y, width: width, height: height)
            line(from: x, to: x, at: y, weight: border, color: rule)          // right edge
            line(from: x - width, to: x - width, at: y, weight: border, color: rule)
            drawText(cell.runs, in: box.insetBy(dx: padH, dy: padV))
            x -= width
            index += max(1, span)
        }
        line(from: margin, to: margin + contentWidth, at: y + height, weight: border, color: rule)
    }
}
