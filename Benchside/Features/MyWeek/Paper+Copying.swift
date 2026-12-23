import CoreTransferable
import UIKit
import UniformTypeIdentifiers

/// A page for Notion, Google Docs or an electronic notebook. It is copied in two forms, and the app it is
/// pasted into takes the one it knows: a formatted page, or text with Markdown headings.
extension Paper {
    @MainActor func copy(to board: UIPasteboard = .general) {
        board.items = [[UTType.html.identifier: Data(html.utf8), UTType.utf8PlainText.identifier: markdown]]
    }

    var markdown: String {
        let body = parts.map { part in
            let lines = part.lines.map { part.isList ? "- \($0)" : $0 }
            // In Markdown two lines under each other become one, unless there is a blank one between them.
            return ([part.heading.map { "## \($0)" }].compactMap(\.self) + [lines.joined(separator: part.isList ? "\n" : "\n\n")])
                .joined(separator: "\n\n")
        }
        return (["# \(title)", subtitle].filter { !$0.isEmpty } + body).joined(separator: "\n\n") + "\n"
    }

    var html: String {
        func safe(_ text: String) -> String {
            text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;").replacing("\n", with: "<br>")
        }
        let body = parts.map { part in
            let heading = part.heading.map { "<h2>\(safe($0))</h2>" } ?? ""
            let lines = part.lines.map { part.isList ? "<li>\(safe($0))</li>" : "<p>\(safe($0))</p>" }.joined()
            return heading + (part.isList ? "<ul>\(lines)</ul>" : lines)
        }
        let about = subtitle.isEmpty ? "" : "<p>\(safe(subtitle))</p>"
        return "<meta charset=\"utf-8\"><h1>\(safe(title))</h1>\(about)\(body.joined())"
    }
}

/// Rows for a spreadsheet, as CSV.
struct PaperTable: Hashable, Sendable, Transferable {
    var title: String
    var rows: [[String]]

    var csv: String { rows.map { $0.map(Self.cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n" }

    /// A spreadsheet would work out a note that starts with = or +, so those get a space in front. A
    /// number may start with a minus.
    private static func cell(_ text: String) -> String {
        let isFormula = text.first.map { "=+-@\t".contains($0) } == true && Double(text) == nil
        let text = isFormula ? " " + text : text
        guard text.contains(where: { ",\"\n\r".contains($0) || $0 == "\r\n" }) || isFormula else { return text }
        return "\"\(text.replacing("\"", with: "\"\""))\""
    }

    static var transferRepresentation: some TransferRepresentation {
        // With a byte order mark, or Excel shows µ as two other characters.
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data("\u{FEFF}\($0.csv)".utf8) }
            .suggestedFileName { "\($0.title).csv" }
    }
}
