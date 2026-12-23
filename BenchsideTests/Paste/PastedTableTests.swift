import Foundation
import Testing

@testable import Benchside

/// Every name and number here is made up.
struct PastedTableTests {
    private func table(_ text: String, _ kind: PasteKind = .stocks) -> PastedTable { PastedTable(text) { kind.areTitles($0) } }
    private func cells(_ text: String, _ kind: PasteKind = .stocks) -> [[String]] { table(text, kind).rows.map(\.cells) }

    private let wanted = [["Example A", "50 mg/mL", "Box 1"], ["Example B", "", "Box 2"]]

    @Test(arguments: [
        "Name\tConcentration\tLocation\nExample A\t50 mg/mL\tBox 1\nExample B\t\tBox 2",
        "Name\tConcentration\tLocation\r\nExample A\t50 mg/mL\tBox 1\r\nExample B\t\tBox 2\r\n",
        "| Name | Concentration | Location |\n| --- | :---: | ---: |\n| Example A | 50 mg/mL | Box 1 |\n| Example B |  | Box 2 |",
        "Name | Concentration | Location\n---|---|---\n**Example A** | 50 mg/mL | Box 1\nExample B | n/a | Box 2",
        "Name,Concentration,Location\nExample A,50 mg/mL,Box 1\n\"Example B\",,\"Box 2\"",
        "Name; Concentration; Location\nExample A; 50 mg/mL; Box 1\nExample B; -; Box 2",
    ])
    func tablesOfEveryKind(text: String) {
        let table = table(text)
        #expect(table.titles?.cells == ["Name", "Concentration", "Location"])
        #expect(table.rows.map(\.cells) == wanted)
        #expect(table.leftOut.isEmpty && table.cut == nil)
    }

    @Test func quotesHoldSeparatorsAndLines() {
        #expect(cells("Name,Notes\nExample A,\"say \"\"hi\"\", twice\"") == [["Example A", "say \"hi\", twice"]])
        #expect(cells("Name\tNotes\nExample A\t\"one\ntwo\"") == [["Example A", "one\ntwo"]])
        #expect(cells("Name\tNotes\nPlates\t5\" wide") == [["Plates", "5\" wide"]])
        #expect(cells("| Name | Notes |\n|---|---|\n| A\\|B | one<br>two |") == [["A|B", "one\ntwo"]])
    }

    @Test(arguments: [
        "- Tips\n- Gloves", "* Tips\n* Gloves", "\u{2022} Tips\n\u{2022}\tGloves", "1. Tips\n2. Gloves", "1)\tTips\n2)\tGloves",
        "- [ ] Tips\n- [ ] Gloves", "[ ] Tips\n[] Gloves", "Tips\nGloves", "Tips\n\n\nGloves\n",
    ])
    func listsLoseTheirMarks(text: String) {
        #expect(cells(text, .low) == [["Tips"], ["Gloves"]])
        #expect(table(text, .low).rows.allSatisfy { !$0.isTicked && $0.depth == 0 })
    }

    @Test func commasInAListStayWhereTheyAre() {
        #expect(cells("Tips, 200 µL\nGloves, size M", .low) == [["Tips, 200 µL"], ["Gloves, size M"]])
        #expect(cells("Example 1,5\nExample 2,5", .low).count == 2 && !table("Example 1,5\nExample 2,5", .low).isTable)
        #expect(cells("a,b,c\nd,e,f") == [["a", "b", "c"], ["d", "e", "f"]])
    }

    @Test func aListKnowsWhatIsTickedAndWhatIsUnderWhat() {
        let rows = table("- [x] One\n  - Two\n    - Three\n  - Four\n- Five\n# Six\nSeven").rows
        #expect(rows.map(\.depth) == [0, 1, 2, 1, 0, 0, 0])
        #expect(rows.map(\.isTicked) == [true, false, false, false, false, false, false])
        #expect(rows.map(\.isHeading) == [false, false, false, false, false, true, false])
    }

    @Test func whatIsAroundATableIsListed() {
        let markdown = table("# Example lab\n\n| Name | Notes |\n|---|---|\n| A | b |\n\nLast line")
        #expect(markdown.leftOut == ["# Example lab", "Last line"] && markdown.rows.count == 1)
        let tabs = table("Example lab\nName\tNotes\nA\tb")
        #expect(tabs.leftOut == ["Example lab"] && tabs.titles?.cells == ["Name", "Notes"])
    }

    @Test func theAddressOfALinkIsListedAndItsWordsAreKept() {
        let table = table("Name\tLocation\n[Example A](https://example.com/a)\tBox 1 (https://example.com/b)")
        #expect(table.rows[0].cells == ["Example A", "Box 1"])
        #expect(table.leftOut == ["https://example.com/a", "https://example.com/b"])
    }

    @Test func longTextIsCutAndSaysSo() {
        let long = (0..<(PastedTable.mostRows + 6)).map { "Line \($0)" }.joined(separator: "\n")
        #expect(table(long).rows.count == PastedTable.mostRows + 1 && table(long).cut == .rows(5))
        let huge = String(repeating: "Example line\n", count: 20_000)
        #expect(PastedTable(huge).cut != nil)
        let wide = table((0..<30).map { "c\($0)" }.joined(separator: "\t"))
        #expect(wide.width == PastedTable.mostColumns && wide.rows[0].cells.last?.hasSuffix("c28; c29") == true)
    }

    @Test(arguments: ["", " \n\t\n", "---", "-"]) func nothingGivesNothing(text: String) { #expect(table(text).rows.isEmpty) }

    // MARK: Columns

    @Test(arguments: [
        (PasteKind.stocks, "Expiry Date|CONC. (mg/mL)|Stored in|Reagent|Made by|Position|Date made",
            [PasteField.expires, .amount, .location, .name, .initials, .spot, .made]),
        (.stocks, "Freezer|Box|Name", [nil, .location, .name]),
        (.kits, "Kit|Item|Exp.", [.name, .contents, .expires]),
        (.kits, "Item|Supplier", [.name, nil]),
        (.locations, "Box|Location|Type|Size", [.name, .inside, .kind, .size]),
        (.locations, "Freezer|Box name", [.inside, .name]),
        (.ingredients, "Component|Stock conc.|Final conc.", [.name, nil, .amount]),
        (.mix, "Reagent|1X (µL)|Total", [.name, .amount, nil]),
        (.samples, "Well|Sample", [.spot, .name]),
    ] as [(PasteKind, String, [PasteField?])])
    func titlesAreMatchedInAnyOrder(kind: PasteKind, titles: String, fields: [PasteField?]) {
        let titles = titles.components(separatedBy: "|")
        #expect(kind.match(titles) == fields)
        #expect(kind.areTitles(titles))
    }

    @Test func aRowOfDataIsNotTitles() {
        #expect(!PasteKind.stocks.areTitles(["Kan", "50 mg/mL", "Box 1"]))
        #expect(!PasteKind.stocks.areTitles(["Buffer", "10X"]))
        #expect(!PasteKind.locations.areTitles(["Freezer"]))
    }

    @Test func columnsWithoutTitlesAreKnownByWhatIsInThem() {
        var sheet = PasteSheet("1\tExample A\t50 mg/mL\tC4\told\n2\tExample B\t10X\tC5\t", kind: .stocks)
        #expect(sheet.columns.map(\.field) == [.leftOut, .name, .amount, .spot, .note])
        sheet.set(.name, for: 4)
        #expect(sheet.columns.map(\.field) == [.leftOut, .note, .amount, .spot, .name])
    }

    @Test func theFirstRowCanBeARowAgain() {
        var sheet = PasteSheet("Name\tNotes\nA\tb", kind: .low)
        sheet.setTitles(false)
        #expect(sheet.table.rows.map(\.id) == [0, 1] && !sheet.hasTitles)
        sheet.setTitles(true)
        #expect(sheet.table.rows.map(\.id) == [1])
    }
}
