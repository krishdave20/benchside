import CoreText
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// A page to share, as text or as a PDF. It holds only what the person chose and could edit.
struct Paper: Hashable, Sendable {
    struct Part: Hashable, Sendable {
        var heading: String?
        var lines: [String]
        var isList = false
    }

    var title: String
    var subtitle: String
    var parts: [Part]

    /// Plain text, for an email or a message.
    var text: String {
        let body = parts.map { part in
            ([part.heading].compactMap(\.self) + part.lines.map { part.isList ? "- \($0)" : $0 }).joined(separator: "\n")
        }
        return ([[title, subtitle].filter { !$0.isEmpty }.joined(separator: "\n")] + body).joined(separator: "\n\n") + "\n"
    }

    // MARK: PDF

    /// A4, with room for a hole punch. The numbers are in points.
    private static let page = CGRect(x: 0, y: 0, width: 595, height: 842)
    private static let margin: CGFloat = 56
    /// Tried from large to small until everything fits on one page. If nothing does, there are more pages.
    private static let sizes: [CGFloat] = [13, 12, 11, 10]

    /// Nil if the system could not make one.
    func pdf() -> Data? {
        let frame = Self.page.insetBy(dx: Self.margin, dy: Self.margin)
        let settled = Self.sizes.map(styled).first { text in
            let setter = CTFramesetterCreateWithAttributedString(text)
            let size = CTFramesetterSuggestFrameSizeWithConstraints(
                setter, CFRange(), nil, CGSize(width: frame.width, height: .greatestFiniteMagnitude), nil)
            return size.height <= frame.height
        } ?? styled(11)
        let data = NSMutableData()
        var box = Self.page
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        let setter = CTFramesetterCreateWithAttributedString(settled)
        var start = 0
        var pages: [CTFrame] = []
        repeat {
            let page = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), CGPath(rect: frame, transform: nil), nil)
            pages.append(page)
            let shown = CTFrameGetVisibleStringRange(page).length
            // A page that takes nothing would go on forever.
            guard shown > 0 else { break }
            start += shown
        } while start < settled.length
        for (index, page) in pages.enumerated() {
            context.beginPDFPage(nil)
            CTFrameDraw(page, context)
            // Printed pages get mixed up.
            if pages.count > 1 {
                let number = NSAttributedString(
                    string: Copy.text("paper.page", String(index + 1), String(pages.count)),
                    attributes: [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.black])
                context.textPosition = CGPoint(x: frame.minX, y: Self.margin / 2)
                CTLineDraw(CTLineCreateWithAttributedString(number), context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    /// Black on white whatever the phone shows, because it may be printed.
    private func styled(_ size: CGFloat) -> NSAttributedString {
        let result = NSMutableAttributedString()
        func add(_ words: String, _ font: UIFont, before: CGFloat = 0, indent: CGFloat = 0) {
            let style = NSMutableParagraphStyle()
            style.paragraphSpacingBefore = before
            style.paragraphSpacing = size * 0.35
            style.headIndent = indent
            style.tabStops = [NSTextTab(textAlignment: .natural, location: indent)]
            result.append(NSAttributedString(
                string: words + "\n", attributes: [.font: font, .paragraphStyle: style, .foregroundColor: UIColor.black]))
        }
        let serif = UIFont.systemFont(ofSize: size * 1.7, weight: .bold)
        add(title, serif.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: 0) } ?? serif)
        if !subtitle.isEmpty { add(subtitle, .systemFont(ofSize: size)) }
        for part in parts {
            if let heading = part.heading { add(heading, .systemFont(ofSize: size * 1.15, weight: .semibold), before: size) }
            for line in part.lines {
                add(part.isList ? "•\t\(line)" : line, .systemFont(ofSize: size), indent: part.isList ? size * 1.2 : 0)
            }
        }
        return result
    }
}

/// The PDF is made when somebody picks where to send it, and is never kept in the app.
struct PaperPDF: Transferable {
    let paper: Paper

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { item in
            guard let data = item.paper.pdf() else { throw CocoaError(.fileWriteUnknown) }
            return data
        }
        .suggestedFileName { "\($0.paper.title).pdf" }
    }
}

/// Opens the share sheet, or copies the page. Nothing goes anywhere until the person picks where.
struct SharePaperMenu: View {
    let paper: Paper
    /// The numbers on it, if it has any.
    var table: PaperTable?
    @State private var copies = 0

    var body: some View {
        Menu {
            Button {
                paper.copy()
                copies += 1
            } label: { Label(Copy.text("week.share.copy"), systemImage: "doc.on.doc") }
            ShareLink(item: PaperPDF(paper: paper), preview: SharePreview(paper.title)) {
                Label(Copy.text("week.share.pdf"), systemImage: "doc.richtext")
            }
            if let table {
                ShareLink(item: table, preview: SharePreview(paper.title)) {
                    Label(Copy.text("week.share.table"), systemImage: "tablecells")
                }
            }
            ShareLink(item: paper.text, preview: SharePreview(paper.title)) {
                Label(Copy.text("week.share.text"), systemImage: "text.alignleft")
            }
        } label: {
            Label(Copy.text("week.share"), systemImage: copies > 0 ? "checkmark" : "square.and.arrow.up")
                .contentTransition(.symbolEffect(.replace))
        }
        .sensoryFeedback(.success, trigger: copies)
        .task(id: copies) {
            // The check mark is there long enough to be seen, then the button is itself again.
            guard copies > 0, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            copies = 0
        }
    }
}
