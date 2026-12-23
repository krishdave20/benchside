import Testing

@testable import Benchside

/// What gets said, as words. Letters that are named one by one are in capitals and run together.
@Suite struct LabReaderTests {
    private func read(_ text: String, _ accent: SpokenAccent = .american, decimalMark: Character = ".") -> String {
        let known: Set = ["well", "plate", "cherry", "top", "wells", "sample", "buffer", "rep"]
        let hand = "HEK\thˈɛk\thˈɛk\nDpnI\t= D P N one\ne.g.\t= for example\npET\tpˈɛt\tpˈɛt\nHCl\t= H C L"
        var reader = LabReader(
            text, accent: accent, hand: HandWords(text: hand, accent: accent), decimalMark: decimalMark,
            isKnown: { known.contains($0.lowercased()) })
        return reader.read().reduce(into: "") { result, item in
            switch item.kind {
            case .mark(let mark): result += String(mark)
            case .word(let word): result += (result.isEmpty ? "" : " ") + word
            case .letters(let letters, let isPlural): result += (result.isEmpty ? "" : " ") + letters + (isPlural ? "s" : "")
            }
        }
    }

    @Test(arguments: [
        ("0", "zero"), ("12", "twelve"), ("250", "two hundred fifty"), ("1,500", "one thousand five hundred"),
        ("1000000", "one million"), ("0.05", "zero point zero five"), (".5", "point five"), ("-20", "minus twenty"),
        ("1st 2nd 23rd 40th", "first second twenty third fortieth"), ("007", "zero zero seven"),
        ("1/2 and 3/4", "one half and three quarters"), ("7/13", "seven over thirteen"),
        ("5-10", "five to ten"), ("5–10", "five to ten"), ("10-5", "ten dash five"),
        ("0.5-1.5", "zero point five to one point five"),
        ("8 × 10⁸", "eight times ten to the eight"), ("10^-5", "ten to the minus five"),
        ("1.5e6", "one point five times ten to the six"),
        ("1,2,3", "one, two, three"), ("1.2.3", "one point two point three"), ("wells 1, 2", "wells one, two"),
        ("99999999999999999999", Array(repeating: "nine", count: 20).joined(separator: " ")),
    ])
    func numbers(text: String, words: String) { #expect(read(text) == words) }

    @Test func britishNumbersSayAnd() {
        #expect(read("250", .british) == "two hundred and fifty")
        #expect(read("1005", .british) == "one thousand and five")
        #expect(read("12,345", .british) == "twelve thousand three hundred and forty five")
    }

    /// The app writes numbers the way the phone is set. "1,234" is a small number in German.
    @Test func numbersFollowThePhone() {
        #expect(read("1,234", decimalMark: ",") == "one point two three four")
        #expect(read("1.234", decimalMark: ",") == "one thousand two hundred thirty four")
        #expect(read("0,5", decimalMark: ",") == "zero point five")
        #expect(read("8.4", decimalMark: ",") == "eight point four")
        #expect(read("1,234") == "one thousand two hundred thirty four")
    }

    @Test(arguments: [
        ("at 9:30", "at nine thirty"), ("9:05 AM", "nine oh five AM"), ("9:00", "nine o'clock"),
        ("5 p.m. today", "five PM today"),
        ("split 1:10", "split one to ten"), ("1:1000 dilution", "one to one thousand dilution"), ("for 1:30", "for one thirty"),
        ("1:30:00", "one hour thirty minutes"), ("2026-12-23", "December twenty third, twenty twenty six"),
        ("December 23, 2026", "December twenty three, twenty twenty six"), ("in 1995", "in nineteen ninety five"),
        ("2000 cells", "two thousand cells"),
    ])
    func timesRatiosAndDates(text: String, words: String) { #expect(read(text) == words) }

    @Test(arguments: [
        ("4 °C", "four degrees Celsius"), ("4\u{A0}°C", "four degrees Celsius"), ("37°C.", "thirty seven degrees Celsius."),
        ("5 µL", "five microliters"), ("1 uL", "one microliter"), ("5min", "five minutes"), ("10mM", "ten millimolar"),
        ("50 µg/mL", "fifty micrograms per milliliter"), ("5 mg/kg", "five milligrams per kilogram"),
        ("300 × g", "three hundred times gravity"), ("300 x g", "three hundred times gravity"), ("10X buffer", "ten X buffer"),
        ("5-10 min", "five to ten minutes"), ("4°C-8°C", "four degrees Celsius to eight degrees Celsius"),
        ("Volume in µL", "Volume in microliters"), ("ng per µL", "nanograms per microliter"), ("10%", "ten percent"),
        ("1% w/v", "one percent weight per volume"), ("1e6 CFU/mL", "one times ten to the six CFU per milliliter"),
        ("96 U-bottom", "ninety six U bottom"),
    ])
    func units(text: String, words: String) { #expect(read(text) == words) }

    @Test(arguments: [
        ("HEK293", "HEK two ninety three"), ("BL21(DE3)", "BL twenty one( DE three)"), ("MG1655", "MG sixteen fifty five"),
        ("DH5α", "DH five alpha"), ("OD600", "OD six hundred"), ("DpnI", "DPN one"), ("pUC19", "P UC nineteen"),
        ("pET28a", "pET twenty eight A"), ("mCherry", "M Cherry"), ("PCRs", "PCRs"), ("MgCl2", "MGCL two"),
        ("260/280", "two sixty over two eighty"), ("KD-0142-b", "KD zero one four two B"), ("Top10", "Top ten"),
        ("5'-3'", "five prime to three prime"), ("A1-A12", "A one to A twelve"), ("rows A-H", "rows A to H"),
        ("3T3", "three T three"), ("96-well plate", "ninety six well plate"), ("C F U", "CFU"), ("a t c", "ATC"),
        ("E. coli", "E coli"), ("e.g. this", "for example this"), ("A plate", "a plate"), ("pH 7", "PH seven"),
    ])
    func codes(text: String, words: String) { #expect(read(text) == words) }

    @Test(arguments: [
        ("Holding... anything!", "Holding… anything!"), ("What?!", "What?"), ("Yes!!!", "Yes!"), ("one\ntwo", "one. two"),
        ("this - that", "this— that"), ("(wells)", "( wells)"), ("\"Yes\"", "“ Yes”"),
    ])
    func punctuationShapesTheMelody(text: String, words: String) { #expect(read(text) == words) }
}
