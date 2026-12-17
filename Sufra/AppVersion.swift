import Foundation

/// Which build is on the phone. Read from the bundle every time and never typed anywhere: the
/// project sets the version and the build number at build time, so a screen that shows them is
/// showing the truth about the binary that is running, not a line someone forgot to change.
enum AppVersion {
    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
    }

    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
    }

    /// The commit the binary was built from, stamped by the build phase. It is what tells two
    /// builds of the same number apart, and what lets a screen recording be traced to a tree.
    static var commit: String {
        (Bundle.main.infoDictionary?["SufraBuildCommit"] as? String) ?? ""
    }

    /// «0.1.0 (1)» — or the half that exists, or «؟» when the bundle says nothing at all.
    static var line: String {
        let v = version.trimmingCharacters(in: .whitespaces)
        let b = build.trimmingCharacters(in: .whitespaces)
        let c = commit.trimmingCharacters(in: .whitespaces)
        if v.isEmpty && b.isEmpty { return "؟" }
        var text = v
        if !b.isEmpty { text += (text.isEmpty ? "" : " ") + "(" + b + ")" }
        if !c.isEmpty { text += (text.isEmpty ? "" : " · ") + c }
        return text
    }
}
