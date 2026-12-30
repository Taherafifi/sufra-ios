import Foundation

/// أنواع الورق من غير UIKit: النص والخلايا والصفوف والجداول والبلوكات، وأرقام التنسيق النقطية.
///
/// الملف ده هو اللي البوابة بتجمّعه وتختبره (`tools/gate/files.txt`): مافيهوش UIColor ولا UIFont ولا
/// رسم. الرسم نفسه في `StatementPaper.swift`، واللون بقى نغمة (`Tone`) بيحوّلها الرسم لـUIColor —
/// عشان الجزء اللي بيقرر الكلام والأرقام يتجرّب على أي جهاز فيه Swift، مش على المحاكي بس.
///
/// السبب: تست في `SufraTests/StatementPaperTests.swift` كان بيقرا خلية «المتبقي» كرقم، والخلية
/// بتتطبع بالكلام («عليه 300»)، فالقراءة رجعت صفر والران #581 وقع. الجزء اللي بيولّد الكلام ده
/// لازم يبقى جوّه البوابة، وإلا نفس الغلطة تفوت تاني.
enum StatementPaper {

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

    /// لون السطر بمعنى الورق، من غير UIKit: الرسم بيحوّله لـUIColor، والبوابة بتقراه زي ما هو.
    enum Tone {
        case ink
        case grey
        case owed
        case credit
    }

    // MARK: - text

    /// One line of a cell. A cell holds several: the date over its time, the meal over its kind.
    struct Run {
        let text: String
        var size: CGFloat = tableSize
        var bold: Bool = false
        var grey: Bool = false
        var tone: Tone? = nil

        init(_ text: String, size: CGFloat = StatementPaper.tableSize, bold: Bool = false,
             grey: Bool = false, tone: Tone? = nil) {
            self.text = text
            self.size = size
            self.bold = bold
            self.grey = grey
            self.tone = tone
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
}

/// جدول حساب الضابط كما يُطبع: الكلام والأرقام والنغمة، من غير UIKit.
///
/// ده الجزء اللي الران #581 وقع فيه: سطر «المتبقي» بيتطبع بالكلام («عليه 300» / «له 70» / «خالص»)
/// مش برقم مجرّد. العبارات دي بتتولّد هنا، والبوابة بتقراها في `SufraTests/StatementTableTests.swift`.
enum StatementTableBuilder {

    /// The account table of one officer's statement, in the paper's order and its words.
    static func accountTable(_ row: AccountRow) -> StatementPaper.Table {
        var rows: [StatementPaper.Row] = [
            StatementPaper.Row([StatementPaper.Cell("أكله"),
                                StatementPaper.Cell(NumberText.plain(row.own))]),
            StatementPaper.Row([StatementPaper.Cell("نثرياته"),
                                StatementPaper.Cell(NumberText.plain(row.nc))])
        ]
        let subsidised = row.share - row.nc
        if subsidised > 0.005 || subsidised < -0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("أكل مدعوم موزع"),
                                            StatementPaper.Cell(NumberText.plain(subsidised))]))
        }
        rows.append(StatementPaper.Row([StatementPaper.Cell("مرحّل من قبل"),
                                        StatementPaper.Cell(NumberText.plain(row.opening))]))
        rows.append(StatementPaper.Row([StatementPaper.Cell("الإجمالي", bold: true),
                                        StatementPaper.Cell(NumberText.plain(row.total), bold: true)],
                                       total: true))
        rows.append(StatementPaper.Row([StatementPaper.Cell("المدفوع"),
                                        StatementPaper.Cell(NumberText.plain(row.paid))]))
        // what he paid of his أساسي comes off the same account: «المتبقي» is his total less what
        // he paid and less that fee, and without the line the table stopped short of its own last
        // row by exactly that figure
        if row.feePaid > 0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("أساسي الميس المدفوع (يخصم)"),
                                            StatementPaper.Cell(NumberText.plain(row.feePaid))]))
        }
        // اللي رجع له وقت ما تصفيته اتدفعت: نصيب من نفس الحساب، وبدون سطره الورق بيقف عن
        // «المتبقي» بفرق المبلغ ده — والضابط بيوازن صفوفه مع آخر سطر. نفس اسم الشاشة بالحرف.
        if row.takenBack > 0.005 {
            rows.append(StatementPaper.Row([StatementPaper.Cell("اللي أخده وقت التصفية"),
                                            StatementPaper.Cell(NumberText.plain(row.takenBack))]))
        }
        rows.append(StatementPaper.Row([StatementPaper.Cell("المتبقي", bold: true),
                                        standingCell(row)], total: true))
        return StatementPaper.Table(fractions: [0.5, 0.5], header: nil, rows: rows)
    }

    /// «عليه 633.75» in red, «له 70» in green, or «خالص».
    static func standingCell(_ row: AccountRow) -> StatementPaper.Cell {
        if row.standing > 0.005 {
            return StatementPaper.Cell([StatementPaper.Run("عليه " + NumberText.plain(row.standing),
                                                           bold: true, tone: .owed)])
        }
        if row.standing < -0.005 {
            return StatementPaper.Cell([StatementPaper.Run("له " + NumberText.plain(-row.standing),
                                                           bold: true, tone: .credit)])
        }
        return StatementPaper.Cell([StatementPaper.Run("خالص", bold: true)])
    }
}

/// قراءة نص الخلية كرقم — نفس القارئ اللي التستات بتستخدمه، في ملف البوابة.
///
/// «المتبقي» بيتطبع بالكلام («عليه 300» / «له 70» / «خالص») مش برقم مجرّد، وأي قارئ بيعامله
/// كرقم بياخد صفر. الصفر المخفي ده هو اللي وقّع الران #581: ٣٠٠ اتقرت ٠. فأي نص مش مفهوم هنا
/// بيرجع `nan` مش صفر — الفشل يبان بدل ما يتخفي.
enum StatementCellText {

    static func number(_ text: String) -> Double {
        var value = text.replacingOccurrences(of: ",", with: "")
        for prefix in ["عليه ", "له "] where value.hasPrefix(prefix) {
            value.removeFirst(prefix.count)
        }
        if value == "خالص" { return 0 }
        return Double(value) ?? .nan
    }
}
