import Foundation
import PDFKit
import UniformTypeIdentifiers

/// Reads the text out of a file: plain text, Markdown, RTF, or a PDF that contains real text.
enum ProtocolTextFile {
    enum Problem: Error, Hashable {
        case tooLarge, notText, unreadable, wordFile
        case pdfTooLarge, tooManyPages, locked
        /// Every page is a picture, as in a scan.
        case noTextInPDF
        /// Made by this app, or by hand in the same format, with something wrong in it.
        case protocolFile(ProtocolFile.ReadError)
    }

    struct Opened: Hashable, Sendable {
        var text: String
        /// Pages with nothing to read, counted from 1. They may be pictures, so the person is told.
        var emptyPages: [Int] = []
        /// Set for a protocol file, which has its steps already and no text to read.
        var shared: ProtocolContent?
    }

    /// Far more than any protocol, and small enough to never stall the app. Also the limit for
    /// the text that comes out of a PDF.
    static let mostBytes = 1_000_000
    /// A PDF is mostly fonts and pictures, so the file itself can be larger.
    static let mostPDFBytes = 25_000_000
    static let mostPages = 100

    /// What the file picker offers. Word files are in it so that picking one gets an answer.
    /// Markdown has no constant of its own, so it is looked up by its file ending.
    static let types = [.plainText, .pdf, .rtf] + ["md", "docx", "doc", ProtocolFile.ending].compactMap { UTType(filenameExtension: $0) }

    static func open(_ url: URL) throws(Problem) -> Opened {
        // A file from outside the app opens only between these two calls.
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let file = try? FileHandle(forReadingFrom: url) else { throw .unreadable }
        defer { try? file.close() }
        var data = try bytes(file, upTo: mostBytes + 1)
        // The first bytes say what a file is. Its name may be wrong.
        guard data.starts(with: Data("%PDF-".utf8)) else {
            if isWord(data, name: url.pathExtension) { throw .wordFile }
            guard data.count <= mostBytes else { throw .tooLarge }
            if isProtocolFile(data, name: url.pathExtension) { return Opened(text: "", shared: try shared(data)) }
            return Opened(text: data.starts(with: Data("{\\rtf".utf8)) ? try richText(data) : try text(data))
        }
        data += try bytes(file, upTo: mostPDFBytes + 1 - data.count)
        guard data.count <= mostPDFBytes else { throw .pdfTooLarge }
        return try pdf(data)
    }

    /// Only encodings that can be told for sure. A wrong one turns µ into something else.
    static func text(_ data: Data) throws(Problem) -> String {
        let isUTF16 = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        guard let text = String(data: data, encoding: isUTF16 ? .utf16 : .utf8), !text.contains("\0") else {
            throw .notText
        }
        return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    }

    static func pdf(_ data: Data) throws(Problem) -> Opened {
        guard let document = PDFDocument(data: data) else { throw .unreadable }
        guard !document.isLocked else { throw .locked }
        guard document.pageCount <= mostPages else { throw .tooManyPages }
        let pages = (0..<document.pageCount).map { document.page(at: $0)?.string ?? "" }
        guard pages.contains(where: { !$0.isBlank }) else { throw .noTextInPDF }
        let text = pages.joined(separator: "\n")
        guard text.utf8.count <= mostBytes else { throw .pdfTooLarge }
        return Opened(
            text: WrappedLines.joinPage(text),
            emptyPages: pages.indices.filter { pages[$0].isBlank }.map { $0 + 1 })
    }

    // MARK: Parts

    /// Reading may stop at one byte too many, which is enough to know without the rest.
    private static func bytes(_ file: FileHandle, upTo count: Int) throws(Problem) -> Data {
        do {
            // Nil means there is nothing left.
            return try file.read(upToCount: count) ?? Data()
        } catch {
            throw .unreadable
        }
    }

    /// Some apps change the ending on the way, so the format's own name counts as well.
    private static func isProtocolFile(_ data: Data, name: String) -> Bool {
        if name.lowercased() == ProtocolFile.ending { return true }
        guard let first = data.first(where: { ![0x20, 0x09, 0x0A, 0x0D].contains($0) }), first == UInt8(ascii: "{") else { return false }
        return data.range(of: Data("\"\(ProtocolFile.format)\"".utf8)) != nil
    }

    private static func shared(_ data: Data) throws(Problem) -> ProtocolContent {
        do {
            return try ProtocolFile.read(data).content
        } catch let error as ProtocolFile.ReadError {
            throw .protocolFile(error)
        } catch {
            throw .unreadable
        }
    }

    private static func richText(_ data: Data) throws(Problem) -> String {
        guard let text = try? NSAttributedString(
            data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
        else { throw .unreadable }
        // A picture in the text leaves this mark behind.
        return text.string.replacingOccurrences(of: "\u{FFFC}", with: "")
    }

    /// iOS has nothing that reads Word files. The new kind is a zip file, so its name decides.
    private static func isWord(_ data: Data, name: String) -> Bool {
        let isZip = data.starts(with: [0x50, 0x4B, 3, 4]) && ["docx", "docm", "dotx"].contains(name.lowercased())
        return isZip || data.starts(with: [0xD0, 0xCF, 0x11, 0xE0])
    }
}
