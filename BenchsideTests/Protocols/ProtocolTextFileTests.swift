import CoreText
import Foundation
import Testing

@testable import Benchside

@Suite struct ProtocolTextFileTests {
    private func file(_ data: Data, _ ending: String = "md") throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).\(ending)")
        try data.write(to: url)
        return url
    }

    @Test func readsTextWithAndWithoutAMark() throws {
        #expect(try ProtocolTextFile.text(Data("Add 5 µL".utf8)) == "Add 5 µL")
        #expect(try ProtocolTextFile.text(Data([0xEF, 0xBB, 0xBF] + "Add 5 µL".utf8)) == "Add 5 µL")
        #expect(try ProtocolTextFile.text(#require("Add 5 µL".data(using: .utf16))) == "Add 5 µL")
    }

    /// In an old Windows file µ is one byte that is not valid UTF-8. Guessing could change it.
    @Test func anUnknownEncodingIsRefused() throws {
        let old = try #require("Add 5 µL".data(using: .windowsCP1252))
        #expect(throws: ProtocolTextFile.Problem.notText) { try ProtocolTextFile.text(old) }
        #expect(throws: ProtocolTextFile.Problem.notText) { try ProtocolTextFile.text(Data([0x50, 0x4B, 0, 0])) }
    }

    @Test func readsAFile() throws {
        #expect(try ProtocolTextFile.open(file(Data("Step A".utf8))).text == "Step A")
        #expect(try ProtocolTextFile.open(file(Data())).text == "")
        let large = try file(Data(count: ProtocolTextFile.mostBytes + 1))
        #expect(throws: ProtocolTextFile.Problem.tooLarge) { try ProtocolTextFile.open(large) }
        let missing = FileManager.default.temporaryDirectory.appending(path: "not-here.md")
        #expect(throws: ProtocolTextFile.Problem.unreadable) { try ProtocolTextFile.open(missing) }
    }

    @Test func readsRichText() throws {
        let rtf = #"{\rtf1\ansi Mix\par Wait 5 min}"#
        #expect(try ProtocolTextFile.open(file(Data(rtf.utf8), "rtf")).text.trimmed == "Mix\nWait 5 min")
    }

    /// Nothing on iOS reads these, so the person is told what to do instead.
    @Test func aWordFileIsNamed() throws {
        let zip = Data([0x50, 0x4B, 3, 4, 0, 0])
        #expect(throws: ProtocolTextFile.Problem.wordFile) { try ProtocolTextFile.open(file(zip, "docx")) }
        #expect(throws: ProtocolTextFile.Problem.notText) { try ProtocolTextFile.open(file(zip, "txt")) }
        let old = Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1])
        #expect(throws: ProtocolTextFile.Problem.wordFile) { try ProtocolTextFile.open(file(old, "doc")) }
    }

    // MARK: PDF

    /// Draws each text on a page of its own, wrapped at the margin as any printed page is.
    private func pdf(_ pages: [String]) throws -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 612, height: 792)
        let consumer = try #require(CGDataConsumer(data: data))
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
        for page in pages {
            context.beginPDFPage(nil)
            let text = NSAttributedString(string: page, attributes: [.init(kCTFontAttributeName as String): font])
            let setter = CTFramesetterCreateWithAttributedString(text)
            let area = CGPath(rect: box.insetBy(dx: 72, dy: 72), transform: nil)
            CTFrameDraw(CTFramesetterCreateFrame(setter, CFRange(), area, nil), context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    @Test func aWrappedPageReadsAsItWasWritten() throws {
        let text = """
            1. Label the tubes and put them in the rack by the window, then find a pen that still writes and wait 5 min for the ink to dry.
            2. Mix.
            3. Tap the tube on the bench until the drops at the top have all come down, which takes a while.
            Wait 5 min.
            """
        #expect(try ProtocolTextFile.open(file(pdf([text]), "pdf")).text.trimmed == text)
    }

    @Test func pagesWithoutTextAreCounted() throws {
        #expect(try ProtocolTextFile.pdf(pdf(["Mix", "", "Wait 5 min"])).emptyPages == [2])
        #expect(throws: ProtocolTextFile.Problem.noTextInPDF) { try ProtocolTextFile.pdf(pdf(["", ""])) }
    }

    @Test func aPDFThatIsTooMuchOrBrokenIsRefused() throws {
        let long = Array(repeating: "Mix", count: ProtocolTextFile.mostPages + 1)
        #expect(throws: ProtocolTextFile.Problem.tooManyPages) { try ProtocolTextFile.pdf(pdf(long)) }
        #expect(throws: ProtocolTextFile.Problem.unreadable) { try ProtocolTextFile.open(file(Data("%PDF-junk".utf8), "pdf")) }
        let large = Data("%PDF-".utf8) + Data(count: ProtocolTextFile.mostPDFBytes)
        #expect(throws: ProtocolTextFile.Problem.pdfTooLarge) { try ProtocolTextFile.open(file(large, "pdf")) }
    }
}
